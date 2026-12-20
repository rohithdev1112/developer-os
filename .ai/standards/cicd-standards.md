# CI/CD Standards

> **Base Contract:** [base-contract.md](./base-contract.md).  
> **Scope:** GitHub Actions workflows, reusable pipelines, branch protection checks, and automated release/security jobs.

---

## 1. Pipeline Security Rules

1. **`[CI-1]` Least-Privilege Permissions:** Every workflow `MUST` declare top-level `permissions: contents: read`. Grant write scopes only at individual job level where strictly required.
2. **`[CI-2]` Checkout Hardening:** Every `actions/checkout` `MUST` set `persist-credentials: false` unless the job explicitly pushes tags/releases.
3. **`[CI-3]` Supply-Chain Pinning:** Third-party Actions `SHOULD` be pinned to immutable 40-char commit SHAs (with version comment). `MUST NOT` execute remote unverified scripts (`curl | bash`).
4. **`[CI-4]` Script-Injection Prevention:** Untrusted event metadata (`github.event.pull_request.title`, issue body, branch names) `MUST` be passed via `env:` variables — never interpolated directly into `run:` shell strings.
5. **`[CI-5]` Fork Isolation:** `MUST NOT` use `pull_request_target` with checkout/execution of untrusted fork code. Use OIDC federation instead of long-lived cloud keys.

---

## 2. Reliability & Quality Gates

1. **`[CI-6]` Required Deterministic Stages:** Every application CI pipeline enforces: frozen lockfile install (`--ignore-scripts` where feasible) → format/lint → strict typecheck/static analysis → unit & integration tests (real DB/Redis parity) → build → secret scan + SCA/SAST → container scan/sign.
2. **`[CI-7]` Bounded Execution:** Every workflow `MUST` define `concurrency:` cancellation for superseded PR runs and explicit `timeout-minutes:` on every job.
3. **`[CI-8]` Fast Feedback & No Flake Masking:** `MUST NOT` add blind retries or `continue-on-error: true` to mask broken tests or security scans. Quarantine verified flakes with tracked ticket and SLA.
4. **`[CI-9]` Branch Protection:** Enforce green required status checks, secret scanning, and PR approvals on `main` with force-push and branch deletion disabled.

---

## 3. Verification Gate
- **Automated:** `actionlint` / YAML validation, `.github/workflows/validate-repo.yml`, `.github/workflows/security-scan.yml`, `.github/workflows/dependency-audit.yml`, `.github/workflows/pr-checks.yml`.
- **Deep Spec:** [../devops/cicd-pipelines.md](../devops/cicd-pipelines.md).

## Cross-References
- [../../.github/workflows/README.md](../../.github/workflows/README.md) · [./docker-standards.md](./docker-standards.md) · [./release-standards.md](./release-standards.md) · [./deployment-standards.md](./deployment-standards.md)
