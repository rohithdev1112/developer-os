# Technical Debt Checklist

> **Type:** Technical Debt Identification, Prioritization & Paydown Governance  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [refactoring-catalog.md](../../.ai/architecture/refactoring-catalog.md) · [anti-patterns.md](../../.ai/architecture/anti-patterns.md) · [dependency-standards.md](../../.ai/standards/dependency-standards.md)  
> **Companions:** [project-audit-checklist.md](./project-audit-checklist.md) · [project-health-score.md](./project-health-score.md) · [ai-refactoring-workflow.md](../../ai-ecosystem/agents/ai-refactoring-workflow.md) · [risk-assessment-matrix.md](./risk-assessment-matrix.md)

---

## 1. Debt Classification & Paydown SLA Matrix

| Debt Tier | Examples of Trigger Conditions | Priority Score | Paydown SLA | Sprint Budget Allocation |
|---|---|---|---|---|
| **P0 — Existential** | Unsupported EOL runtime with CVEs, data-corruption hazard, un-migratable schema lock, un-auditable ledger | `>= 20` | Immediate / current sprint | Up to 100% (feature freeze if active risk) |
| **P1 — Critical Velocity / Risk** | Missing tests on billing/auth, severe N+1 hotspot, flaky CI `> 5%`, broken rollback, high-churn monolith coupling | `12–19` | `<= 30 days` | Dedicated sprint allocation |
| **P2 — Structural / Maintenance** | Deprecated framework API, duplicated business logic, missing indexes on growing tables, stale runbooks | `6–11` | `<= 90 days` | Included in 15–20% debt quota |
| **P3 — Cosmetic / Low-Impact** | Naming inconsistency, minor dead CSS, non-critical helper duplication, outdated inline comments | `1–5` | Opportunistic | Boy-scout rule during related PRs |

**Priority Score Formula:** `Impact (1–5) × Frequency of Encounter (1–5)` (range `1–25`). Escalate by `+1` tier if security, compliance, or data integrity is affected.

---

## 2. Code & Architecture Debt Inventory

- [ ] High-churn files identified (top 10 files by commit frequency × defect count) and scheduled for modularization.
- [ ] Circular imports, God classes/components, and cross-layer leakage cataloged.
- [ ] Duplicated business rules across backend/frontend/mobile/workers consolidated behind single source of truth.
- [ ] Unsafe type escapes (`any`, `@ts-ignore`, `@phpstan-ignore`, unchecked casts) tracked with removal tickets.
- [ ] Dead code, unused feature flags (`> 30 days` post-100% rollout), orphaned endpoints, and stale env vars flagged for deletion.
- [ ] Unowned `TODO` / `FIXME` / `HACK` comments either linked to backlog issues or removed.
- [ ] Hardcoded config values, magic numbers, and copy-pasted validation schemas identified.

## 3. Database, Query & Performance Debt

- [ ] Legacy unindexed queries and sequential scans on high-cardinality tables flagged via `EXPLAIN ANALYZE`.
- [ ] Unused/redundant indexes, bloated tables, and missing FK/CHECK constraints documented.
- [ ] Deprecated columns/tables pending **contract** phase of expand/contract migrations scheduled for removal.
- [ ] Floating-point monetary columns flagged as P0/P1 migration to integer minor units or `DECIMAL`/`NUMERIC`.
- [ ] Unbounded list endpoints, synchronous slow jobs inside request handlers, and N+1 loops cataloged.
- [ ] Cache keys lacking tenant prefix or explicit invalidation strategy flagged.

## 4. Dependency, Runtime & Security Debt

- [ ] End-of-life or unmaintained runtimes, frameworks, and libraries mapped to upgrade roadmap.
- [ ] Major version lag `>= 2` majors behind upstream tracked with breaking-change assessment.
- [ ] Duplicate dependencies serving the same purpose consolidated.
- [ ] Transitive dependency advisories checked via [audit-deps.ps1](../../automation/scripts/audit-deps.ps1).
- [ ] Temporary security waivers approaching expiry (`<= 14 days`) escalated prior to breach.

## 5. Testing, CI/CD & Operational Debt

- [ ] Critical paths lacking unit/integration/E2E coverage (especially auth, billing, tenant isolation) prioritized.
- [ ] Flaky tests quarantined with owner and 48h fix SLA (never left muted indefinitely).
- [ ] Slow CI jobs (`> 10 min` PR pipeline) profiled for caching, sharding, and parallelism.
- [ ] Manual deployment steps, unversioned infra changes (drift), and missing IaC modules cataloged.
- [ ] Stale runbooks, outdated architecture diagrams, and broken doc links tracked.
- [ ] Redundant/noisy alerts causing alert fatigue tuned or retired.

## 6. Paydown Governance & Anti-Regression Controls

- [ ] Minimum **15–20% capacity** reserved per sprint for P1/P2 debt reduction.
- [ ] Every accepted deliberate shortcut logs an ADR or debt ticket **before merge** containing: reason, blast radius, owner, and expiry date.
- [ ] Refactoring PRs are isolated from feature logic, protected by characterization tests, and follow [refactoring-catalog.md](../../.ai/architecture/refactoring-catalog.md).
- [ ] Zero debt tickets closed without empirical verification (test pass, metric delta, or removed artifact).
- [ ] Trend metrics reviewed monthly: open P0/P1 count, MTTR, change failure rate, flaky rate, bundle/latency trend.

---

## 7. Technical Debt Register Template

| Debt ID | Tier | Domain / Path | Impact (1–5) | Freq (1–5) | Score | Blast Radius / Risk | Owner | Target Date | Status |
|---|---|---|---|---|---|---|---|---|---|
| `TD-001` | `P1` | — | — | — | — | — | — | — | `OPEN` |

## 8. Gate Criteria (Debt Intake & Closure)

| Gate | Pass Condition | Block Condition |
|---|---|---|
| **New Debt Acceptance** | Ticket created, owner assigned, expiry set, non-security/non-corruptive | Undocumented shortcut, missing owner, or any security/data-loss risk |
| **Debt Closure** | Automated test/metric proves defect class eliminated; dead code removed | Partial workaround that shifts complexity elsewhere without measurable reduction |
