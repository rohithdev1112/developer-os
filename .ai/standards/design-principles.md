# Design Principles: KISS, DRY & YAGNI

> **Base Contract:** [base-contract.md](./base-contract.md).  
> **Scope:** Applies to all application code, database models, configs, scripts, and AI-generated modules across every stack.

---

## 1. KISS (Keep It Simple, Stupid)

- **`[DP-K1]`** Code `MUST` prefer the simplest design that satisfies verified functional, security, and scalability requirements.
- **`[DP-K2]`** Deep inheritance hierarchies (> 2 levels), clever metaprogramming, dynamic reflection, and unnecessary indirection layers `MUST NOT` be introduced when composition or plain functions suffice.
- **`[DP-K3]`** Control flow `SHOULD` use early returns and guard clauses (target nesting depth ≤ 3).
- **`[DP-K4]`** Do NOT trade **security, tenant isolation, validation, or financial correctness** for "simplicity" — essential complexity stays explicit.

---

## 2. DRY (Don't Repeat Yourself) — Knowledge, Not Mere Syntax

- **`[DP-D1]`** Every single source of truth for **business rules, authorization policies, validation schemas, pricing/tax formulas, error codes, and config contracts** `MUST` live in one authoritative location.
- **`[DP-D2]`** Apply the **Rule of Three** before extracting shared abstractions: tolerate two similar blocks when they may diverge independently; extract on the third occurrence with a proven stable contract.
- **`[DP-D3]`** `MUST NOT` couple unrelated bounded contexts (e.g., CRM Lead DTO vs Billing Customer Snapshot) simply because field names currently match — duplication across domain boundaries is safer than wrong coupling.
- **`[DP-D4]`** Prefer explicit duplication over boolean-flag mega-functions (`doThing(x, true, false, true)`).

---

## 3. YAGNI (You Aren't Gonna Need It)

- **`[DP-Y1]`** Modules `MUST NOT` implement speculative extension points, unused plugin registries, generic "future-proof" repositories, or unrequested feature flags.
- **`[DP-Y2]`** Microservices, message brokers, CQRS read models, and multi-region sharding `MUST NOT` be added until measured load, team ownership, or compliance constraints require them (see [../../architecture/modular-monolith.md](../../architecture/modular-monolith.md)).
- **`[DP-Y3]`** Design clean seams (interfaces at I/O boundaries) so evolution is cheap — **do not pre-build hypothetical implementations**.
- **`[DP-Y4]`** YAGNI `MUST NOT` defer foundational invariants that are costly to retrofit: tenant scoping, authz, audit logs, idempotency keys, integer/decimal money, and DB constraints.

---

## 4. Review Decision Matrix

| Smell | Principle Violated | Action |
|---|---|---|
| Single-implementation `IUserHelperFactoryManager` with no test/IO boundary | KISS / YAGNI | Collapse into cohesive function or module |
| Tax formula copied across API controller, PDF generator, and frontend | DRY (essential rule) | Move to single domain calculator; client reads server snapshot |
| Shared `BaseEntity` forcing Billing to depend on CRM fields | Over-DRY | Split per bounded context; duplicate small value shapes |
| Speculative Redis/Kafka layer with no SLA or throughput requirement | YAGNI | Use PostgreSQL + Transactional Outbox first |
| Generic catch-all handler swallowing typed errors to "save lines" | Misapplied KISS | Preserve explicit typed errors mapped to RFC 9457 |

---

## 5. Verification Gate

- **Automated:** Cyclomatic complexity / nesting lint warnings, dead-export detection, duplicate-code checks scoped to business modules.
- **Manual PR Gate:** Reviewer flags speculative abstractions with zero callers, duplicated domain invariants, and cross-domain coupling.

## Cross-References
- [../rules/clean-code.md](../rules/clean-code.md) · [../architecture/solid.md](../architecture/solid.md) · [../architecture/anti-patterns.md](../architecture/anti-patterns.md) · [../architecture/refactoring-catalog.md](../architecture/refactoring-catalog.md)
