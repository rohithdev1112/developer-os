# Refactoring Plan Template

> **Instructions:** Plan structural improvements without silently altering observable behavior. Keep refactors separate from feature or bug-fix PRs.  
> **Follow-up workflow:** [../workflows/refactoring.md](../workflows/refactoring.md).

---

## Metadata
- **Title:** `<Refactor Target>`
- **Owner:** `<engineer / agent>`
- **Driver:** `Unblock feature` | `Remove bug class` | `Decouple boundary` | `Fix circular dep` | `Perf bottleneck` | `Testability`
- **Behavior Change Permitted:** `NO (strictly behavior-preserving)`
- **Target PR Count:** `<1 small PR | N stacked atomic PRs>`

---

## 1. Current Pain & Evidence
- Exact files/modules affected and concrete defect/friction (e.g., coupling metric, circular import, 400-line controller mixing SQL + HTTP + pricing, measured latency).

## 2. Invariants That MUST Not Change
- [ ] Public HTTP/API/OpenAPI shapes, status codes, and RFC 9457 error bodies.
- [ ] Database schema semantics, transaction boundaries, and persisted values.
- [ ] Authorization, RBAC/ABAC, and multi-tenant isolation predicates.
- [ ] Published domain events / webhook payloads / queue job contracts.
- [ ] External observable timing/idempotency guarantees.

## 3. Characterization Test Plan (Run BEFORE Refactor)
- Existing tests covering this area: `<paths>`
- Missing behaviors requiring new characterization tests before editing:
  - [ ] `<happy path + edge case + error path>`

## 4. Incremental Execution Steps (Each Step Always Green)
| Step | Strategy (`Strangler` / `Branch by Abstraction` / `Extract` / `Move`) | Files Touched | Verification | Rollback |
|---|---|---|---|---|
| 1 | `<e.g., Add characterization tests>` | `<tests/...>` | `<test cmd>` | `git revert` |
| 2 | `<e.g., Introduce port interface & wrap legacy>` | `<...>` | `<tsc + tests>` | `git revert` |
| 3 | `<e.g., Migrate callers batch A>` | `<...>` | `<tests>` | `git revert` |
| 4 | `<e.g., Remove dead legacy code>` | `<...>` | `<full CI + build>` | `git revert` |

## 5. Risks & Guardrails
- Dynamic callers checked (`queues`, `cron`, `webhooks`, `dynamic import()`, `string event names`): `<verified>`
- Performance / query-count parity checked: `<how verified>`
- Out-of-scope discoveries (bugs/debt found along the way → separate tickets, **do not mix**): `<list>`

## 6. Exit Criteria
- [ ] All characterization + existing tests pass unchanged.
- [ ] Zero new `any`, `@ts-ignore`, circular dependencies, or dead compatibility shims.
- [ ] Full lint, typecheck, test suite, and build green.
