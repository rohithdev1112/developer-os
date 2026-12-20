# Refactoring Catalog & Legacy Modernization Standard

> **Scope:** Safe, incremental, behavior-preserving techniques for untangling legacy codebases without risky "big-bang rewrites."  
> **Rule:** Never mix refactoring commits with feature or bug-fix commits. Establish characterization tests **before** modifying structural behavior.

---

## 1. Safety Pre-Flight Protocol

1. **Pin behavior with Characterization Tests:** Capture current inputs, outputs, side effects, and edge cases (even quirky ones) before changing a single line.
2. **Isolate the seam:** Identify the smallest boundary where you can swap or intercept dependencies without touching callers.
3. **Keep batches tiny & revertible:** Each refactoring commit must pass lint, typecheck, and tests independently.
4. **No behavior changes inside a refactor PR:** If you spot a bug while refactoring, log it and fix it in a separate PR with its own regression test.

---

## 2. High-Leverage Refactoring Playbook

| Smell / Symptom | Named Refactoring | Concrete Steps | Risk Level |
|---|---|---|---|
| 600-line controller mixing SQL, auth, validation, and emails | **Extract Use Case + Parameter Object** | 1. Wrap inputs in DTO. 2. Move core logic verbatim into `Handler.execute()`. 3. Replace globals with injected ports one at a time. 4. Keep controller as thin adapter. | Low |
| Giant `switch`/`if-else` duplicated across 5 files on `type`/`status` | **Replace Conditional with Strategy / Polymorphic Map** | 1. Define shared interface/map. 2. Move one branch at a time into cohesive handler. 3. Assert exhaustiveness (`never` check in TS / `match` in PHP 8.3). | Low |
| Deep nesting (5+ levels of `if` checks) | **Replace Nested Conditional with Guard Clauses** | Invert negative checks and return/throw early; keep happy path unindented at top level. | Very Low |
| Legacy monolith needing gradual replacement | **Strangler Fig Pattern** | 1. Place facade/router at edge. 2. Route single endpoint/tenant slice to new module. 3. Shadow-compare outputs. 4. Migrate traffic progressively. 5. Delete legacy path. | Medium |
| Table column rename / schema split under live traffic | **Expand–Contract (Parallel Change)** | 1. Expand: add new column/table (nullable). 2. Dual-write both. 3. Backfill historical rows idempotently. 4. Cut reads to new. 5. Stop writing old. 6. Contract: drop old in later deploy. | Medium |
| Primitive fields repeated together (`currency`, `amount`, `tax`) | **Introduce Parameter Object / Value Object** | Wrap coupled primitives in immutable `Money` / `DateRange` VO with validation; update callers via IDE refactor. | Low |
| Function mutates passed-in array/object unexpectedly | **Split Query from Modifier / Return New Value** | Return cloned/new immutable result; enforce `readonly` types to lock contract. | Low |
| Slow/untestable query buried inside Aggregate loop | **Extract Read Projection** | Separate read query into dedicated `QueryHandler` using single SQL JOIN/batch query; verify output parity. | Low |
| Dead feature flags / obsolete branches | **Flag Retirement Cleanup** | Verify 100% rollout & zero references via telemetry; delete dead branch, flag config, and obsolete tests. | Very Low |

---

## 3. Strangler Fig Rollout Matrix (Shadow & Cutover)

| Phase | Traffic Routing | Data Source | Rollback Mechanism | Exit Gate |
|---|---|---|---|---|
| **1. Shadow Read** | 100% legacy response; async shadow call to new path | Legacy write | Disable shadow flag | Zero diff mismatches over 7 days + p95 <= legacy |
| **2. Canary Read/Write** | 1%–5% internal/opt-in tenants | New path (with dual-write or CDC sync if needed) | Route flag back to legacy | Error rate < 0.1%, zero invariant violations |
| **3. Progressive Ramp** | 10% -> 25% -> 50% -> 100% | New path | Instant router flip | Full business cycle (e.g., billing close) completed cleanly |
| **4. Decommission** | 100% new path | New only | Archive snapshot backup | 30 days zero legacy hits -> delete legacy code & schema |

---

## 4. When to STOP Refactoring

Stop immediately and ship when:
- The immediate task's change surface is now clear, cohesive, and well-tested.
- Further cleanup crosses unrelated modules outside the PR's scope (file a follow-up ADR/issue instead).
- Test coverage around the target code is still missing — write tests first, do not refactor blind.

---

## 5. Verification Checklist

- [ ] Characterization tests existed and passed **before** and **after** structural edits.
- [ ] Refactoring changes are separated from feature/bug-fix commits (zero mixed diffs).
- [ ] Public API contracts, error codes, and database behaviors remain backward-compatible (or follow Expand–Contract).
- [ ] No speculative abstractions added "for future flexibility."
- [ ] Full lint, typecheck, unit, and integration suites pass.
