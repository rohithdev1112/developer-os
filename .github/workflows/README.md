# GitHub Actions Workflows

Production-hardened, least-privilege CI/CD workflows for **Enterprise Developer OS** and downstream projects bootstrapped from it.

## Workflow Inventory

| Workflow | Trigger | Active Here | Purpose | Elevated Job Permissions |
|---|---|---|---|---|
| [validate-repo.yml](./validate-repo.yml) | `push`, `pull_request`, `workflow_dispatch` | Yes | Runs `node ./scripts/validate-repo.mjs` and optional lint/format checks | None (`contents: read`) |
| [link-check.yml](./link-check.yml) | `push`, `pull_request`, weekly `schedule`, `workflow_dispatch` | Yes | Verifies internal markdown links strictly and external links on schedule | None (`contents: read`) |
| [pr-checks.yml](./pr-checks.yml) | `pull_request`, `workflow_dispatch` | Yes | Validates Conventional Commit PR titles, blocks forbidden secret files, checks JSON/YAML syntax | None (`contents: read`) |
| [security-scan.yml](./security-scan.yml) | `push`, `pull_request`, weekly `schedule`, `workflow_dispatch` | Yes | Runs Gitleaks secret scanning, Trivy FS/config scanning, CodeQL, and actionlint | `security-events: write`, `actions: read` (scan jobs only) |
| [dependency-audit.yml](./dependency-audit.yml) | `push`, `pull_request`, weekly `schedule`, `workflow_dispatch` | Yes | Runs GitHub Dependency Review on PRs plus conditional npm/pnpm/Composer audits | None (`contents: read`) |
| [docker-build.yml](./docker-build.yml) | `push`, `pull_request`, `workflow_dispatch` | Yes (lint/config) | Lints Dockerfiles with Hadolint, validates Compose files, and builds images when context exists | `security-events: write` (Trivy), `packages: write` (optional push) |
| [release.yml](./release.yml) | `push` tags `v*.*.*`, `workflow_dispatch` | Yes | Validates repo, verifies semver tag, generates checksums, and creates GitHub Release | `contents: write`, `id-token: write`, `attestations: write` |
| [ci-node.yml](./ci-node.yml) | `workflow_call`, `workflow_dispatch` | Reusable | Node.js / Express / MERN API CI (typecheck, lint, test, build) | None (`contents: read`) |
| [ci-nextjs.yml](./ci-nextjs.yml) | `workflow_call`, `workflow_dispatch` | Reusable | Next.js App Router CI (lint, typecheck, test, build, optional E2E) | None (`contents: read`) |
| [ci-php.yml](./ci-php.yml) | `workflow_call`, `workflow_dispatch` | Reusable | PHP 8.3+ / Laravel CI (`php -l`, PHPStan, Pint/CS-Fixer, PHPUnit/Pest, audit) | None (`contents: read`) |
| [ci-react-native.yml](./ci-react-native.yml) | `workflow_call`, `workflow_dispatch` | Reusable | React Native (Expo & Bare CLI) CI (lint, typecheck, Jest, Expo config check) | None (`contents: read`) |

## Security Baseline Enforced Across All Workflows

1. **Least privilege:** Every workflow sets top-level `permissions: contents: read`. Write permissions are granted only on the exact job that requires them.
2. **Checkout hardening:** Every `actions/checkout` step sets `persist-credentials: false`.
3. **No script injection:** Untrusted event metadata (PR titles, branch names, inputs) is always passed through `env:` variables rather than interpolated directly into `run:` shell commands.
4. **No `curl | bash`:** Tools are executed from official GitHub Actions, package registries with lockfiles, or official container images.
5. **No `pull_request_target` pwn-request:** PR workflows use `pull_request` with read-only tokens.
6. **Timeouts & concurrency:** Every job defines `timeout-minutes`; CI workflows cancel superseded runs via `concurrency`.
7. **Supply-chain SHA pinning:** Workflow actions use major version tags with inline reminders to pin full 40-character commit SHAs in production organizations (automated cleanly via Dependabot, `pinact`, or StepSecurity Harden-Runner).

## Recommended Branch Protection Rules (`main`)

- Require pull requests before merging (minimum 1–2 approvals; require review from Code Owners).
- Dismiss stale approvals when new commits are pushed.
- Require status checks to pass before merging:
  - `validate-repo / Validate Repository`
  - `link-check / Internal Markdown Links`
  - `pr-checks / PR Title & Hygiene`
  - `security-scan / Gitleaks Secret Scan`
  - `security-scan / Trivy Config & FS Scan`
  - `security-scan / Actionlint`
  - `docker-build / Hadolint` & `docker-build / Validate Compose` (when Dockerfiles change)
- Require signed commits and linear history (squash or rebase merge).
- Block force pushes and branch deletions.

## Pinning Actions to Commit SHAs

Before deploying workflows into a high-trust production repository, resolve each tag to an immutable commit SHA (for example using `pinact run` or `ratchet pin`) and retain the version tag as a trailing comment:

```yaml
- uses: actions/checkout@<40-char-commit-sha> # v4.2.2
```

Dependabot (configured in [../dependabot.yml](../dependabot.yml)) automatically keeps SHA-pinned actions up to date.
