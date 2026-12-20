# Release Gates

> **Type:** Mandatory Release Promotion & Rollback Gate Specification  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [release-standards.md](../../.ai/standards/release-standards.md) · [versioning-standards.md](../../.ai/standards/versioning-standards.md) · [deployment-standards.md](../../.ai/standards/deployment-standards.md)  
> **Companions:** [pre-release.md](../../checklists/pre-release.md) · [production-launch.md](../../checklists/production-launch.md) · [release-workflow.md](../../docs/release-workflow.md) · [rollback-strategy.md](../../.ai/devops/rollback-strategy.md) · [zero-downtime-deploy.md](../../.ai/devops/zero-downtime-deploy.md)  
> **Automation:** [cut-release.ps1](../../scripts/cut-release.ps1) · [changelog-release.yml](../../automation/github/workflows/changelog-release.yml) · [version-bump.yml](../../automation/github/workflows/version-bump.yml) · [bump-version.mjs](../../automation/scripts/bump-version.mjs)

---

## 1. Release Promotion Pipeline Gates

| Gate ID | Environment Transition | Prerequisites | Blocking Criteria | Approver |
|---|---|---|---|---|
| `REL-G1` | Branch -> `main` | `ENG-G1`–`ENG-G3`, `SEC-G1`–`SEC-G3`, `A11Y-G1`–`A11Y-G4`, Doc Gate | Any failing CI check or unresolved review thread | Code Owner |
| `REL-G2` | `main` -> Staging | Immutable artifact built (`@sha256:...`), SBOM attached, env parity checked | Mutable tag (`:latest`), failed image scan, missing secret key | CI / Platform |
| `REL-G3` | Staging -> Release Tag (`vX.Y.Z`) | Smoke + E2E + migration dry-run + perf sanity + backup verified | Any critical journey fail, unverified rollback, expired cert | QA + Tech Lead |
| `REL-G4` | Tag -> Production Canary (1–5%) | Active on-call, alerts armed, feature flags default OFF, previous digest pinned | No on-call owner, missing dashboard/alert, active Sev-1/Sev-2 | Release Manager |
| `REL-G5` | Canary -> 100% Rollout | Canary bake window clean (error/latency/saturation within SLO) | SLO burn breach, elevated 5xx, latency regression, DLQ spike | Release Manager + SRE |

---

## 2. Rollout & Auto-Rollback Thresholds

| Signal | Canary Bake Window | Hold / Investigate | Mandatory Immediate Rollback |
|---|---|---|---|
| **HTTP 5xx Error Rate** | `15 min` (1–5%), `30 min` (25%) | `> 2x` baseline or `> 0.2%` | `> 0.5%` sustained 2 min or `> 1%` spike |
| **API Latency p95** | Same | `> +25%` vs baseline | `> +50%` sustained 5 min |
| **Auth / Payment Success Rate** | Same | Drop `> 0.5%` | Drop `> 1.0%` or any double-charge / cross-tenant alert |
| **Worker Queue / DLQ** | Same | Backlog climbing `> 5 min` | DLQ growth `> 0` on critical billing/auth queue |
| **Core Web Vitals (RUM)** | `60 min` post-ramp | LCP/INP degrades `> 15%` | LCP `> 4.0s` or INP `> 500ms` on top routes |
| **Rollback Target Time** | Pre-verified | `< 10 min` degradation | **`< 5 min` artifact digest revert** |

---

## 3. Freeze Windows & Versioning Rules

| Rule | Specification |
|---|---|
| **Versioning Scheme** | Strict SemVer (`vMAJOR.MINOR.PATCH`) via [bump-version.mjs](../../automation/scripts/bump-version.mjs) and [versioning.config.json](../../automation/configs/versioning.config.json) |
| **Release Artifact Rule** | Single immutable digest promoted Staging -> Production; zero rebuilds per environment |
| **Schema Rule** | Expand phase before deploy; contract phase only in a subsequent release after old pods drain |
| **Emergency Hotfix** | Branches from release tag, runs full `ENG-G2`/`SEC-G2` + targeted smoke; cherry-picked back to `main` within `24h` |
| **Change Freeze Policy** | No non-critical releases during declared peak/audit freeze windows without VP Engineering + SRE sign-off |

---

## 4. Operational Release Gate Checklist

### Artifact, Version & Supply Chain `[BLOCKER]`

- [ ] CI green on exact target commit SHA on `main` (zero bypassed branch protections or hotfix drift).
- [ ] Single immutable build/container artifact tagged with commit SHA and `@sha256:...` digest; same digest promoted Staging -> Prod.
- [ ] Secret scan, SCA, SAST, and container scan report `0` unresolved Critical/High issues with fixes available.
- [ ] TLS certificates, mobile signing keys, JWT signing keys, and webhook secrets valid `>= 30 days`.
- [ ] SemVer tag bumped via [cut-release.ps1](../../scripts/cut-release.ps1) / [version-bump.yml](../../automation/github/workflows/version-bump.yml) with accurate `CHANGELOG.md`.

### Database, Config & Compatibility `[BLOCKER]`

- [ ] Migrations are backward-compatible (**expand** phase) with the currently running production version per [expand-contract.md](../../.ai/database/expand-contract.md).
- [ ] Migrations executed on production-sized staging clone with lock times measured and zero blocking table rewrites.
- [ ] Fresh backup / PITR snapshot verified available before migration execution per [backup-db.ps1](../../automation/scripts/backup-db.ps1).
- [ ] Environment variables provisioned across **all** API, worker, cron, and edge roles and validated via [validate-env.mjs](../../automation/scripts/validate-env.mjs).
- [ ] Breaking API changes versioned with `Deprecation`/`Sunset` headers and consumer notice issued.

### Staging Verification & Readiness `[HIGH]`

- [ ] Staging smoke and critical E2E journeys passed (auth/MFA, tenant switch, core CRUD, billing/webhook sandbox, logout).
- [ ] Mobile release gates verified if applicable per [react-native-release.md](../../checklists/react-native-release.md).
- [ ] PHP/FPM production gates verified if applicable per [php-production.md](../../checklists/php-production.md).
- [ ] Performance, accessibility, and documentation gates carry `PASS` disposition.
- [ ] Feature flags configured default OFF or scoped to approved canary tenants.

### Rollback, Observability & Communication `[BLOCKER]`

- [ ] Previous production image digest recorded and rollback verified executable in `< 5 min`.
- [ ] Rollback checklist covers app revert, feature flag kill-switch, cache purge, and worker restart/drain.
- [ ] Dashboards, SLO burn-rate alerts, DLQ alerts, and synthetic probes active.
- [ ] Designated Release Manager, On-Call SRE, and Incident Commander confirmed active during rollout window.
- [ ] Release notes published from [release-notes.md](../../docs/templates/release-notes.md); Support/CS notified of user-facing changes.

---

## 5. Pass / Conditional / Block Criteria

| Disposition | Criteria |
|---|---|
| **PASS** | `REL-G1`–`REL-G4` green; backup verified; rollback pinned `< 5 min`; zero active Sev-1/Sev-2; on-call acknowledged |
| **CONDITIONAL** | Non-critical known issue documented in release notes with workaround and non-impacted core journeys; VP/EM approval for freeze-window exceptions |
| **BLOCK** | Missing backup, non-expand migration, unverified rollback, mutable image tag, unresolved Critical/High CVE, failed staging E2E, or absent on-call |

---

## 6. Gate Evidence Record

| Field | Required Value |
|---|---|
| Release Version / Commit SHA | `vX.Y.Z` + 40-char SHA |
| Production Digest / Previous Digest | `@sha256:...` (new) / `@sha256:...` (rollback target) |
| Backup / PITR Snapshot ID | Timestamp + restore-verified ID |
| Canary Window & Outcome | Start/end UTC, error %, p95, disposition |
| Sign-Offs | Release Manager, QA Lead, On-Call SRE |
