# Project Audit Checklist

> **Type:** Comprehensive Engineering Audit Checklist (Greenfield, Takeover, Periodic & Pre-Acquisition)  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [base-contract.md](../../.ai/standards/base-contract.md) · [project-templates/README.md](../../project-templates/README.md) · [stack-standards/README.md](../../stack-standards/README.md)  
> **Companions:** [project-health-score.md](./project-health-score.md) · [security-audit.md](../../checklists/security-audit.md) · [technical-debt-checklist.md](./technical-debt-checklist.md) · [architecture-review-checklist.md](./architecture-review-checklist.md)

---

## 1. Audit Rating Scale

| Rating | Meaning | Action SLA |
|---|---|---|
| `0 — ABSENT / CRITICAL` | Control missing or actively broken; exposes outage, data loss, or breach | Immediate freeze / `< 24h` triage |
| `1 — AD HOC / HIGH RISK` | Partial, manual, inconsistent, or undocumented implementation | Remediate within current sprint / `<= 14 days` |
| `2 — DEFINED / PARTIAL` | Standard exists; gaps in automation, coverage, or enforcement | Track in roadmap / `<= 30–60 days` |
| `3 — ENFORCED / VERIFIED` | Automated, tested, monitored, and compliant with Developer OS baseline | Maintain quarterly review |

---

## 2. Repository, Tooling & Governance

- [ ] Canonical `AGENTS.md` / repo standards present and aligned with [AGENTS.md](../../AGENTS.md).
- [ ] Clean reproducible install/build/test commands documented and verified from fresh clone.
- [ ] Strict compiler, linter, and formatter configurations enforced identically locally and in CI.
- [ ] Branch protection active on default branch (required CI checks, PR review, no force push, signed tags).
- [ ] `CODEOWNERS` covers auth, billing, infra, migrations, and security paths per [CODEOWNERS](../../.github/CODEOWNERS).
- [ ] Dependency update automation active ([renovate.json](../../renovate.json) / [dependabot.yml](../../.github/dependabot.yml)).
- [ ] Zero committed build artifacts, secrets, `.env` files, or unapproved vendored binaries.
- [ ] Directory layout matches stack blueprint in [project-templates/README.md](../../project-templates/README.md).

## 3. Architecture & Code Quality

- [ ] Clear separation across domain, application, infrastructure, and presentation layers per [clean-architecture.md](../../.ai/architecture/clean-architecture.md).
- [ ] Zero circular dependencies, God modules, or duplicated business logic across controllers/UI.
- [ ] Explicit boundary schema validation for all HTTP, queue, webhook, CLI, and env inputs.
- [ ] Zero `any` escapes, silent `catch` blocks, floating promises, or raw SQL string concatenation.
- [ ] Consistent error contract (RFC 9457 / typed domain errors) without internal leakage.
- [ ] Critical architectural decisions recorded in immutable ADRs.
- [ ] Module coupling, dead code, and debt register reviewed against [technical-debt-checklist.md](./technical-debt-checklist.md).

## 4. Security & Privacy Posture

- [ ] Secret scan across full git history returns zero active credentials via [check-secrets.ps1](../../scripts/check-secrets.ps1).
- [ ] Dependency vulnerability audit clean or waived with compensating controls via [audit-deps.ps1](../../automation/scripts/audit-deps.ps1).
- [ ] Password hashing, session/JWT handling, MFA, and RBAC/ABAC verified against [owasp-asvs.md](../../checklists/owasp-asvs.md).
- [ ] Multi-tenant isolation enforced end-to-end (DB RLS, API scope, cache keys, storage paths, queues).
- [ ] OWASP Top 10 / API Top 10 controls verified (injection, XSS, CSRF, SSRF, uploads, rate limits, headers).
- [ ] Financial precision uses integer minor units or `DECIMAL`/`NUMERIC` with immutable double-entry ledger where applicable.
- [ ] Audit logs record sensitive actions without PII/secrets; GDPR retention & deletion paths exist.

## 5. Data Layer & Migrations

- [ ] Relational/document schema enforces integrity constraints (`NOT NULL`, `UNIQUE`, `FK`, `CHECK`) at DB layer.
- [ ] Migrations are versioned, reversible, deterministic, and zero-downtime (expand/contract).
- [ ] Indexes cover FKs, tenant predicates, and hot read queries; `EXPLAIN ANALYZE` checked on top queries.
- [ ] Connection pooling bounded; transactions properly scoped with retry logic on deadlocks/serialization conflicts.
- [ ] Backups automated, encrypted, off-site replicated, and restore-tested within last 90 days.

## 6. Testing, CI/CD & Release Engineering

- [ ] Automated test pyramid includes unit, real-DB integration, contract, and critical-path E2E tests per [testing-standards.md](../../.ai/standards/testing-standards.md).
- [ ] Coverage meets domain thresholds (`>= 90%` branch on billing/auth/tenant policies).
- [ ] Negative authorization and cross-tenant isolation tests run in CI on every PR.
- [ ] Flaky test rate `< 1%`; zero quarantined tests exceeding 48h without owner.
- [ ] CI builds single immutable artifact digest promoted Staging -> Production.
- [ ] Rollback procedure documented, automated, and verified `< 5 min`.
- [ ] Automated changelog and SemVer release tagging operational.

## 7. Performance, Reliability & Accessibility

- [ ] Core Web Vitals (LCP, INP, CLS, TTFB) and JS bundle sizes measured and within [performance-gates.md](./performance-gates.md).
- [ ] Zero unbounded list endpoints or N+1 query loops in critical flows.
- [ ] Load test performed for peak + headroom capacity with baseline archived.
- [ ] WCAG 2.2 AA automated (`@axe-core`) and manual keyboard/screen-reader checks pass per [accessibility-gates.md](./accessibility-gates.md).
- [ ] Timeouts, retries with backoff/jitter, circuit breakers, and idempotency keys guard external dependencies.

## 8. Observability, Operations & Documentation

- [ ] Structured JSON logs, OpenTelemetry traces, and RED/USE metrics flow to centralized backend.
- [ ] SLOs, burn-rate alerts, DLQ alerts, and synthetic uptime probes configured with active on-call routing.
- [ ] Runbooks exist for top failure modes, backup restore, secret rotation, and rollback.
- [ ] OpenAPI 3.1 / API docs match runtime behavior with zero drift.
- [ ] Onboarding guide enables new engineer to run full stack + tests within `< 60 min`.
- [ ] Cloud cost visibility, rightsizing, and budget alerts active.

---

## 9. Audit Disposition & Reporting Matrix

| Overall Average Score | Critical (`0`) Items | Disposition | Required Next Step |
|---|---|---|---|
| `>= 2.50 / 3.00` | `0` | **HEALTHY** | Normal delivery; quarterly re-audit |
| `2.00 – 2.49` | `0` | **WATCH** | Allocate 15–20% sprint capacity to `1`-rated items |
| `1.50 – 1.99` | `0` | **AT RISK** | Remediation plan approved; pause non-essential features |
| `< 1.50` or any `0` | `>= 1` | **NON-COMPLIANT** | Hard release/onboarding block until all `0` findings remediated |

## 10. Finding Summary Log

| ID | Area | Severity (`CRIT/HIGH/MED/LOW`) | Score (`0–3`) | Evidence / File Path | Remediation Owner | Target Date |
|---|---|---|---|---|---|---|
| `AUD-001` | — | — | — | — | — | — |
