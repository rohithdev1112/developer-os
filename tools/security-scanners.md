# Security Scanners & Supply-Chain Tooling

Defense-in-depth static, secret, dependency, container, and dynamic security verification tools required before shipping production code. Aligns with [AGENTS.md](../AGENTS.md) and `.ai/security/`.

---

## 1. Secret Scanning (Mandatory Gate)

| Tool | Purpose | Local / CI Command |
|---|---|---|
| **Gitleaks** | Detect API keys, private keys, DB URIs, tokens in working tree & Git history | `gitleaks detect --source . --config .gitleaks.toml --redact --no-banner` |
| **TruffleHog** | Deep entropy + verified credential scanning | `trufflehog git file://. --only-verified` |

- Run Gitleaks on **every** PR and as a `pre-commit` hook (`gitleaks protect --staged --redact`).
- Repo baseline config: [.gitleaks.toml](../.gitleaks.toml).

---

## 2. SAST (Static Application Security Testing)

| Tool | Languages | Focus |
|---|---|---|
| **Semgrep** | TS/JS, PHP, Python, Go, YAML, Dockerfile | Injection, SSRF, XSS, BOLA patterns, insecure crypto, custom org rules |
| **CodeQL** | TS/JS, Python, Go, Java, C# | Deep taint-tracking & interprocedural data-flow analysis in GitHub Actions |
| **SonarLint / SonarQube** | Full-stack | Security hotspots, cognitive complexity, code smells |

```bash
# Fast local Semgrep audit
semgrep scan --config p/owasp-top-ten --config p/typescript --config p/php --error
```

---

## 3. SCA (Software Composition Analysis / Dependencies)

| Ecosystem | Tool | CI Gate |
|---|---|---|
| **Node.js / pnpm** | `pnpm audit --audit-level=high` | Fail on unpatched High/Critical CVEs |
| **PHP / Composer** | `composer audit` | Fail on known Packagist security advisories |
| **Multi-ecosystem / SBOM** | **OSV-Scanner** & **Syft** | Generate CycloneDX/SPDX SBOM + check OSV DB |
| **Automated upgrades** | **Dependabot** / **Renovate** | Weekly grouped security PRs with CI verification |

> **Supply-Chain Hygiene:** Use `--frozen-lockfile` (`pnpm`) and `composer install --no-dev --optimize-autoloader` in production builds. Review `postinstall` scripts on new dependencies.

---

## 4. Container, IaC & Header Scanning

| Tool | Target | Command |
|---|---|---|
| **Trivy** | Container images, filesystems, Terraform, K8s | `trivy image --severity HIGH,CRITICAL --exit-code 1 <image>` |
| **Hadolint** | Dockerfiles | `hadolint Dockerfile` |
| **Checkov** | Terraform / Compose / K8s manifests | `checkov -d .` |
| **testssl.sh / Mozilla Observatory** | TLS ciphers, HSTS, CSP, security headers | Run against staging URL pre-launch |

---

## 5. DAST & API Security Testing

| Tool | Use Case | Safety Rule |
|---|---|---|
| **OWASP ZAP** | Baseline & OpenAPI-driven active scans | Run **only** against isolated staging/local environments you own |
| **Playwright Security Checks** | Verify auth redirects, CSRF, cookie flags (`HttpOnly`, `Secure`, `SameSite`), tenant isolation | Run in CI against seeded multi-tenant test fixtures |
| **Burp Suite Community/Pro** | Manual penetration testing (BOLA, mass assignment, race conditions) | Staging only; document findings as reproducible regression tests |

---

## 6. Recommended Execution Cadence

| Stage | Mandatory Checks |
|---|---|
| **Pre-commit** | Gitleaks (staged), formatter/linter on changed files |
| **Pull Request CI** | Typecheck, unit/integration tests, Gitleaks, Semgrep, `pnpm audit`/`composer audit`, Hadolint |
| **Container Build / Release** | Trivy image scan (HIGH/CRITICAL gate), SBOM generation, staging ZAP baseline |
| **Weekly Scheduled** | Dependabot/Renovate, full repo CodeQL, staging TLS/header verification |
