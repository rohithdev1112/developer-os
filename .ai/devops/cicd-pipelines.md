# CI/CD Pipelines & Supply-Chain Gates

> **Scope:** Production CI/CD stage architecture, GitHub Actions / GitLab CI security hardening, container signing/scanning, OIDC auth, and immutable artifact promotion.

---

## 1. Canonical Pipeline Stage Graph

```text
PR Trigger
  ├── 1. Fast Lint & Format     (lint, format check, lockfile validate, secret scan)
  ├── 2. Static & SAST          (typecheck, PHPStan/TS/ESLint, Semgrep, Psalm taint)
  ├── 3. SCA & License          (composer/npm/pip audit, Trivy fs, license allow-list)
  └── 4. Unit & Integration     (real DB/Redis service containers, coverage gate)
            │
Merge Queue / Protected main
  ├── 5. Build Immutable Artifact / Image  (once! tag by git SHA + digest)
  ├── 6. Container Scan, SBOM & Sign     (Trivy/Grype HIGH/CRIT block, CycloneDX, Cosign)
  ├── 7. Deploy Staging                  (automated, OIDC auth, expand migrations)
  ├── 8. Smoke, Contract & E2E Tests     (Playwright/API smoke + perf threshold)
  ├── 9. Approval Gate (if regulated)    (branch/env protection rule, concurrency lock)
  ├── 10. Promote EXACT Artifact to Prod (canary/blue-green/atomic symlink by digest)
  └── 11. Post-Deploy Verification       (synthetic checks, 5–15 min SLO/error watch)
```

Never rebuild artifacts per environment—config is injected at runtime, ensuring the exact bytes tested in staging run in production.

---

## 2. GitHub Actions Hardening Checklist

1. **Least-privilege `permissions:`** declared at top level (`contents: read`), escalating only on the specific job that needs it (e.g., `id-token: write`, `packages: write`).
2. **Pin third-party Actions to full 40-char commit SHAs** with a trailing version comment for Dependabot/Renovate readability:
   ```yaml
   uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
   with:
     persist-credentials: false
   ```
3. **Zero long-lived cloud keys:** Authenticate to AWS/GCP/Azure via OIDC (`aws-actions/configure-aws-credentials` with `role-to-assume` scoped by `sub` claim to exact repo + environment).
4. **Script injection prevention:** Never interpolate `${{ github.event.pull_request.title }}`, branch names, or issue bodies directly inside `run:`. Pass untrusted values through `env:` and double-quote `"$VAR"`.
5. **Fork PR isolation:** Never use `pull_request_target` combined with checking out untrusted PR head code. Keep secrets completely unavailable to fork PR workflows.
6. **Concurrency guards:** Prevent overlapping deploys to the same environment without canceling in-flight production rollouts:
   ```yaml
   concurrency:
     group: deploy-production
     cancel-in-progress: false
   ```
7. **Cache poisoning hygiene:** Separate PR caches from `main`/release caches; include lockfile hashes in cache keys; never restore caches produced by untrusted forks into release builds.

---

## 3. Minimal Hardened Production Dockerfile Pattern

```dockerfile
# syntax=docker/dockerfile:1.7
FROM php:8.3.14-fpm-alpine@sha256:<pinned-digest> AS builder
WORKDIR /app
COPY --from=composer:2.8.3@sha256:<pinned-digest> /usr/bin/composer /usr/bin/composer
COPY composer.json composer.lock ./
RUN composer install --no-dev --prefer-dist --no-interaction --no-scripts \
      --optimize-autoloader --classmap-authoritative --apcu-autoloader
COPY . .
RUN chown -R 10001:10001 /app/storage /app/bootstrap/cache

FROM php:8.3.14-fpm-alpine@sha256:<pinned-digest> AS runtime
RUN addgroup -g 10001 -S app && adduser -u 10001 -S app -G app
WORKDIR /srv/app
COPY --from=builder --chown=root:app /app /srv/app
USER 10001:10001
EXPOSE 9000
HEALTHCHECK --interval=15s --timeout=3s --retries=3 CMD php-fpm -t || exit 1
```

Container hardening rules:
- Multi-stage builds exclude compilers, dev tools, `.git`, `.env`, tests, and build caches from final images.
- Pin base images by immutable `@sha256:` digest (updated via Renovate/Dependabot).
- Run as explicit non-root numeric UID/GID (`10001:10001`), compatible with Kubernetes `runAsNonRoot: true` and `readOnlyRootFilesystem: true` (mount `/tmp` and runtime dirs as `emptyDir`).
- Use `.dockerignore` strictly to block `.env*`, `.git`, `node_modules`, `vendor`, `*.pem`, `*.key`, and local dumps.
- Never pass secrets via `ARG` or `ENV` in Dockerfile (persisted in image history); use BuildKit `--mount=type=secret` during build if private package auth is needed.

---

## 4. Artifact Signing, Scanning & SBOM

1. **Vulnerability scan gate:** Run Trivy or Grype against the built image before pushing to production registry; fail on `CRITICAL`/`HIGH` with available fixes (allow temporary time-bounded ignore entries in `.trivyignore` with ticket ID and expiry date).
2. **SBOM attachment:** Generate CycloneDX JSON SBOM (`syft` / `trivy image --format cyclonedx`) and attach as an OCI attestation.
3. **Cryptographic signing:** Sign images/tarballs with Sigstore Cosign (keyless OIDC bound to CI workflow identity). Verify signatures at Kubernetes admission time (Kyverno / Sigstore Policy Controller) or deploy host verification step.
4. **Reproducible metadata:** Label artifacts with `org.opencontainers.image.revision=<sha>`, `source`, `created`, and pipeline run URL for instant incident traceability.

---

## 5. Branch Protection & Merge Hygiene

- Protect `main` and release branches: require PR review (CODEOWNERS for `.github/`, `infra/`, `migrations/`, auth/billing paths), all required status checks green, signed commits (recommended), linear history or merge queue, zero force pushes, zero deletions.
- Enforce `actionlint`, `hadolint`, and `yamllint` on pipeline/container changes themselves.
- Keep CI fast (< 8–10 minutes for PR checks) via parallel jobs and artifact/layer caching so engineers never bypass gates.
