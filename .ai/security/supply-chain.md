# Software Supply Chain Security Specification

> **Standards:** OWASP A06:2021 & A08:2021, OWASP ASVS v4.0.3 V10 & V14.2, SLSA Level 2+, CycloneDX SBOM.

---

## 1. Threat Vectors

- **Malicious packages / typosquatting:** Compromised npm/PyPI/Packagist packages execute arbitrary code during `postinstall` or runtime.
- **Dependency confusion:** Public registry package overrides an internal `@company/*` private package name.
- **Unpinned CI actions / base images:** Mutable tag (`@main`, `:latest`) silently pulls attacker-modified code.
- **Tampered lockfiles / unverified artifacts:** Drift between developer laptops, CI builds, and production containers.
- **Long-lived CI secrets:** Compromised PR workflow exfiltrates static AWS/npm publish tokens.
- **Known CVEs in transitive deps:** Vulnerable OpenSSL, sharp, axios, Laravel, or Next.js versions left unpatched.

---

## 2. Dependency Management Hard Rules

1. **Commit lockfiles** (`pnpm-lock.yaml`, `composer.lock`, `package-lock.json`, `uv.lock`) and install strictly frozen in CI/Docker:
   - Node/pnpm: `pnpm install --frozen-lockfile`
   - PHP/Composer: `composer install --no-dev --prefer-dist --no-interaction --optimize-autoloader`
2. **Disable untrusted lifecycle scripts by default:** In `.npmrc`: `ignore-scripts=true` (explicitly allowlist required native builds like `esbuild`/`sharp` in pnpm `onlyBuiltDependencies`).
3. **Require minimum release age / cooldown** (e.g., 3–7 days for non-emergency updates) in Renovate/Dependabot to dodge freshly compromised zero-day npm releases.
4. **Scoped private registry pinning:** Configure `.npmrc` with explicit scope registries (`@org:registry=https://npm.pkg.github.com`) to defeat dependency confusion.
5. **License & provenance review:** Before adding a new dependency, verify: active maintenance, download volume, minimal transitive tree, license compatibility (no surprise GPL/AGPL in proprietary code), and whether stdlib can solve it instead.

---

## 3. CI/CD Pipeline Hardening (GitHub Actions)

```yaml
permissions:
  contents: read # Least-privilege default — never write-all!

jobs:
  verify:
    runs-on: ubuntu-latest
    steps:
      # Pin third-party actions by FULL 40-char commit SHA (not mutable @v4 tags!)
      - uses: actions/checkout@<40_CHAR_COMMIT_SHA> # v4.x
        with:
          persist-credentials: false

      - name: Install dependencies (frozen)
        run: pnpm install --frozen-lockfile --ignore-scripts

      - name: Secret scan
        run: gitleaks detect --config .gitleaks.toml --redact

      - name: Dependency audit
        run: pnpm audit --audit-level=high
```

- **Never use `pull_request_target` with checkout of untrusted PR head code** (allows forks to exfiltrate repository secrets).
- **Use OIDC federation** (`id-token: write`) for cloud deploys instead of static access keys.
- **Protect `main` branch:** Required PR reviews (≥ 1–2 for security-sensitive paths via `CODEOWNERS`), signed commits, linear history, no force-push, required status checks.

---

## 4. Container & Artifact Integrity

- Pin container base images by **immutable SHA-256 digest** (`node:22-alpine@sha256:<DIGEST>`), not `:latest`.
- Multi-stage builds: copy only compiled runtime artifacts and prod deps — no compilers, git history, or `.env` files.
- Run as **non-root UID** (`USER 10001:10001`), `read_only: true` root filesystem, `no-new-privileges: true`, `cap_drop: [ALL]`.
- Generate **SBOM** (CycloneDX via Syft/cdxgen) and sign container images (Sigstore Cosign) on release builds; verify image signature at deploy admission controller.

---

## 5. Third-Party Browser Scripts (SRI)

- Prefer self-hosting fonts, analytics, and JS assets from `'self'`.
- For any third-party CDN `<script>` or `<link rel="stylesheet">`, require **`integrity="sha384-<HASH>"` and `crossorigin="anonymous"`** (Subresource Integrity).

---

## 6. Vulnerability Patching SLAs

| Severity (Reachable) | Remediation SLA |
|---|---|
| **Critical** (CVSS ≥ 9.0, active exploit / KEV) | **24–48 hours** (emergency patch + rotate if exposed) |
| **High** (CVSS 7.0–8.9) | **7 days** |
| **Medium** (CVSS 4.0–6.9) | **30 days** |
| **Low** (CVSS < 4.0) | **90 days / next scheduled upgrade** |

---

## 7. Negative Test Cases

- [ ] CI fails when `package.json` is edited without updating `pnpm-lock.yaml`.
- [ ] Introducing a package with a known `HIGH`/`CRITICAL` CVE fails `pnpm audit` / Trivy gate.
- [ ] Container runtime probe (`id`, `touch /etc/test`) confirms non-root user and read-only rootfs.
- [ ] Modifying 1 byte of a CDN script fails SRI check in browser.

---

## 8. Audit Verification Items

- [ ] Lockfiles committed and frozen installs enforced across CI and Dockerfiles.
- [ ] GitHub Actions / CI plugins pinned by full commit SHA with least-privilege `permissions`.
- [ ] Automated dependency update PRs (Dependabot/Renovate) active with security alerts enabled.
- [ ] SBOM archived for every production release artifact.
- [ ] Zero static cloud deploy credentials stored in CI secrets where OIDC is supported.
