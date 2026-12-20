# Rule: Testing & Quality Verification

> **Scope:** Unit, integration, contract, E2E, mobile, security, and regression tests across all stacks.  
> **Principle:** Test observable behavior, invariants, and security boundaries — not implementation trivia.

---

## 1. Test Pyramid Strategy

| Layer | Purpose | Tooling | Speed Target |
|---|---|---|---|
| **Unit** | Pure domain logic, money/tax calculations, state machines, validators, mappers | Vitest / Jest / Pest / PHPUnit | `< 50ms` / test |
| **Integration** | DB repositories (real PG/MySQL/Mongo via Testcontainers/docker), Express/Laravel routes, auth/tenant isolation, queues | Supertest, Vitest, Pest/Feature tests | `< 1s` / test |
| **Contract** | OpenAPI schema conformance, webhook signatures, third-party adapter fakes | OpenAPI validator, MSW, Pact | `< 1s` / test |
| **E2E** | Critical revenue/auth user journeys only (signup, login, create invoice, checkout, RBAC block) | Playwright (web), Maestro (RN) | Focused suite, parallelized |

---

## 2. Mandatory Coverage Scenarios (`MUST`)

For every new feature or bug fix:
1. **Happy path** verifying exact persisted state and response contract.
2. **Boundary & edge cases** (empty input, max length, zero/negative amounts, rounding half-even/up, timezone DST transitions, leap years, Unicode).
3. **Validation rejection** (`400`/`422` with RFC 9457 payload and stable error `code`).
4. **Authorization & tenant isolation** (unauthenticated → `401`, wrong role → `403`, Tenant A accessing Tenant B resource ID → `404`/`403`).
5. **Concurrency / idempotency** (for payments, ledger posts, inventory decrements, unique constraints, duplicate webhook events).
6. **Bug regression test:** Every bug fix **must** add a test that fails before the fix and passes after.

---

## 3. Test Quality Rules

### DO (`MUST`)
- **Structure as Arrange → Act → Assert (AAA)** with one logical assertion goal per test.
- **Keep tests deterministic:** Freeze clocks (`vi.useFakeTimers()` / `Carbon::setTestNow()`), seed PRNGs, isolate DB rows/transactions per test, never depend on test execution order or live external internet APIs.
- **Use factories/builders** for test entities rather than massive brittle shared fixture JSON files.
- **Query UI by accessibility semantics** (`getByRole`, `getByLabelText`, `findByText`) in Testing Library and Playwright.

### DON'T (`MUST NOT`)
- **Never mock the database for repository/query tests** — mocks cannot catch bad SQL, missing indexes, wrong constraint behavior, or tenant-filter omissions.
- **Never write tautological tests** (e.g., asserting a mock returns what you configured it to return).
- **Never use arbitrary `sleep(2000)`** to wait for async UI/jobs — use deterministic condition waits (`expect.poll`, `findByRole`, webhook/outbox drain helper).
- **Never skip/quarantine failing tests** (`test.skip`) without a linked ticket and owner.

---

## 4. Verification Gate
- Zero skipped/flaky regressions introduced in the PR.
- CI executes unit + integration + critical E2E checks cleanly against production-matching DB engine (never substitute SQLite for PostgreSQL-specific queries/RLS).
