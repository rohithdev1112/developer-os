# Container Security Hardening Guide

Production baseline aligned with the **CIS Docker Benchmark**, **OWASP Docker Security Cheat Sheet**, and **Enterprise Developer OS** rules in [AGENTS.md](../AGENTS.md) and [SECURITY.md](../SECURITY.md).

## 1. Build-Time Hardening

- **Multi-stage builds:** Keep compilers, build tools, devDependencies, package caches, and source files out of final runtime images.
- **Minimal base images:** Prefer Alpine, Distroless, or Chainguard images. Avoid `:latest`.
- **Immutable digest pinning:** In production CI/CD, pin every `FROM` image to a SHA256 digest (e.g., `node:22-alpine@sha256:<digest>`) and update via Dependabot or Renovate.
- **Strict `.dockerignore`:** Copy [dockerignore.node](./dockerignore.node) or [dockerignore.php](./dockerignore.php) to `.dockerignore` so `.env*`, private keys, `.git`, and local credentials never enter build contexts or image layers.
- **Locked dependencies:** Use `npm ci --ignore-scripts`, `pnpm install --frozen-lockfile --ignore-scripts`, or `composer install --no-dev --prefer-dist --no-scripts` inside builds.
- **No secrets in `ARG` or `ENV`:** Build args and env values remain recoverable via `docker history` and image inspection. Use BuildKit `--mount=type=secret` for private registry access during builds only.
- **No `curl | bash`:** Install verified OS packages via `apk add --no-cache` or copy binaries from official upstream images (e.g., `COPY --from=composer:2`).

## 2. Runtime Hardening

- **Non-root user:** Always run as an explicit unprivileged UID/GID (`USER node`, `USER nextjs`, `USER appuser`). Never run app processes as root.
- **Init process for signal forwarding:** Use `tini` (or `--init`) so `SIGTERM`/`SIGINT` reach your app and zombie processes are reaped cleanly.
- **Drop all Linux capabilities:** Set `cap_drop: ["ALL"]`; add back only the strict minimum required (official database entrypoints typically need `CHOWN`, `DAC_OVERRIDE`, `FOWNER`, `SETGID`, `SETUID` for initialization only).
- **Prevent privilege escalation:** Always set `security_opt: ["no-new-privileges:true"]`.
- **Read-only root filesystem:** Set `read_only: true` and mount bounded `tmpfs` (`noexec,nosuid,nodev`) for `/tmp` and runtime cache directories.
- **Resource limits:** Enforce CPU, memory, and (in production orchestrators) `pids_limit` to mitigate fork bombs and noisy-neighbor DoS.
- **Healthchecks:** Include deterministic `HEALTHCHECK` instructions (prefer built-in runtimes like `node -e` over adding `curl`/`wget` to runtime images).

## 3. Network & Secret Isolation

- **Localhost bindings:** Bind database, cache, and internal service ports to `127.0.0.1` in local/staging Compose stacks (`127.0.0.1:5432:5432`). Never publish database ports on `0.0.0.0`.
- **Segmented networks:** Separate ingress (`frontend`) and data (`backend` with `internal: true`) networks so data stores cannot reach the public internet.
- **Secret injection:** Inject runtime secrets via orchestrator secret managers (AWS Secrets Manager, GCP Secret Manager, Vault, Kubernetes Secrets with CSI, or Docker Secrets) — never bake them into images or commit `.env` files.
- **TLS in transit:** Terminate TLS 1.2/1.3 at your edge load balancer/ingress/Nginx. Enable database TLS (`sslmode=verify-full` in production PostgreSQL) and Redis TLS (`rediss://`) across non-local networks.

## 4. Supply-Chain Verification & Scanning

Run these checks in CI (configured in [../.github/workflows/docker-build.yml](../.github/workflows/docker-build.yml) and [../.github/workflows/security-scan.yml](../.github/workflows/security-scan.yml)):

```bash
# Lint Dockerfiles for best practices and security defects
hadolint docker/node-api.Dockerfile docker/nextjs.Dockerfile docker/php-fpm.Dockerfile

# Validate Compose interpolation & schema
docker compose -f docker/docker-compose.nextjs.yml config --quiet

# Scan filesystem, Dockerfiles, and Compose files for misconfigurations & secrets
trivy config --severity CRITICAL,HIGH docker/

# Scan built image before push/deploy
trivy image --severity CRITICAL,HIGH --ignore-unfixed --exit-code 1 <image:tag>
```

## 5. Production Readiness Checklist

- [ ] Base images pinned to verified `@sha256:` digests.
- [ ] All containers run as non-root UID/GID with `no-new-privileges:true` and `cap_drop: [ALL]`.
- [ ] `read_only: true` enabled with bounded `noexec,nosuid,nodev` `tmpfs` mounts.
- [ ] Zero secrets in Dockerfile `ARG`/`ENV`, Compose files, or image layers (`trivy`/`gitleaks` clean).
- [ ] Databases and Redis sit on `internal: true` networks with strong authentication and backups tested.
- [ ] Logs emitted as structured JSON to `stdout`/`stderr` with secrets and PII redacted.
- [ ] SBOM generated and container images signed (e.g., Sigstore `cosign`) prior to deployment.
