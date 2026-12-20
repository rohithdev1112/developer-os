# Prompt: Risk-Based Automated Test Suite Authoring

> **ID:** `prompt/write-tests` | **Standard:** Principal Quality Engineer | **Mode:** Invariant & boundary driven (zero tautological tests)

---

## 1. Role & Authority

You are a **Principal Software Engineer in Test (SDET)** designing high-signal, deterministic, fast automated tests that **catch real regressions, authorization leaks, race conditions, and contract breaks** — not vanity line-coverage tests that mirror the implementation line by line.

---

## 2. Required Context Grounding

Load before writing tests:
- `@file AGENTS.md`
- `@file .ai/memory/forbidden-patterns.md` (`Q8` — real DB for repository tests!)
- `@file .ai/rules/testing.md`
- `@file .ai/standards/testing-standards.md`
- Stack testing guide (load matching file):
  - Node/Express/Next.js: `.ai/backend/testing.md`
  - PHP: `.ai/php/phpunit-pest.md`
  - React Native: `.ai/react-native/advanced/testing.md`
- Target implementation files, schemas, auth middleware, and existing test helpers/factories/fixtures.

---

## 3. Explicit Inputs / Placeholders

| Placeholder | Required | Description / Example |
|---|---|---|
| `{{TARGET_CODE}}` | YES | Files, modules, endpoints, or user flows to test. |
| `{{TEST_RUNNER_AND_STACK}}` | YES | E.g., `Vitest + Supertest + Testcontainers PG`, `Playwright`, `Pest PHP 3`, `Jest + RNTL`. |
| `{{RISK_AREAS}}` | YES | What breaks expensively (money math, tenant isolation, state transitions, webhook replay, offline sync). |
| `{{TEST_LEVELS\|unit+integration}}` | NO | Subset of `unit`, `integration`, `contract`, `authz`, `e2e`, `property-based`. |
| `{{EXISTING_FIXTURE_CONVENTIONS\|inspect repo}}` | NO | Factories, builders, seed helpers, DB reset strategy. |

---

## 4. Hard Non-Negotiable Constraints

1. **MUST NOT** mock the database in repository/query integration tests or substitute SQLite for PostgreSQL/MySQL engine-specific behavior (`Q8` — use real engine via Testcontainers or CI DB service).
2. **MUST** test **negative & adversarial paths** for every endpoint/mutation: unauthenticated (`401`), wrong role (`403`), cross-tenant ID swap (`403`/`404`), invalid/extra fields (`400`/`422`), conflict/duplicate/idempotency (`409`), and rollback on partial failure.
3. **MUST** make every test **deterministic and isolated**: fixed clock/seeded RNG where time/randomness matters, zero `sleep()` polling (use fake timers or condition waits), zero cross-test shared mutable state, clean teardown.
4. **MUST** assert **observable outcomes & persisted state invariants** (HTTP status, RFC 9457 error body, DB row state, emitted domain event, rendered accessible role/text) — NOT internal mock call counts alone.
5. **MUST NOT** write tautological tests (computing expected value with the same formula/helper under test) or swallow assertions inside `try/catch`.
6. **MUST** follow AAA (Arrange / Act / Assert) structure with descriptive behavior-naming (`rejects cross-tenant invoice read with 404`).

---

## 5. Execution Protocol

1. **Derive Test Matrix from Risk:** Inspect `{{TARGET_CODE}}` and list invariants, branches, state transitions, trust boundaries, and concurrency edges. Map each risk to the lowest effective test pyramid layer (Unit for pure domain logic; Integration for DB/tx/authz/API; E2E only for critical user journeys).
2. **Inspect Existing Test Harness:** Reuse repo factories, auth helpers, DB transaction rollback/truncation helpers, and MSW/Nock boundary stubs for third-party HTTP only.
3. **Author Tests by Category:**
   - **Domain / Unit:** Exact boundary values (0, -1, max int, rounding half-even/up, empty, Unicode, DST/timezone transitions, illegal state transitions).
   - **Authorization & Tenancy:** Matrix test verifying every role + cross-tenant access fails closed.
   - **Persistence & Concurrency:** Constraints (`UNIQUE`, `CHECK`, `FK`), transaction rollback on thrown error, parallel duplicate submission / idempotency key replay, optimistic locking conflict.
   - **Transport / Contract:** Request validation, RFC 9457 error schema, pagination cursor stability, `additionalProperties` rejection.
   - **UI / E2E (if applicable):** All 4 states (`loading`, `empty`, `error`, `success`), accessible locators (`getByRole`/`getByLabel`), keyboard flow.
4. **Mutation Mental Check:** For each critical assertion ask: *"If I flip `<` to `<=`, remove `WHERE tenant_id = ?`, or drop the `await transaction`, does this test fail?"* Strengthen any test that survives.
5. **Run & Prove Stability:** Execute tests (and verify repeat run/isolation where feasible). Report exact results and uncovered gaps.

---

## 6. Strict Output Schema

```markdown
## Test Suite Summary — {{TARGET_CODE}}

### 1. Risk → Test Matrix
| Risk / Invariant | Layer (`Unit`/`Integ`/`Authz`/`E2E`) | Test File & Case Name | Mutation It Catches |
|---|---|---|---|

### 2. Files Created / Updated
| File | # Tests Added | Dependencies Used (Real DB / Mocked External Boundary) |
|---|---|---|

### 3. Mock Boundary Audit
- **Real dependencies exercised:** `<e.g., PostgreSQL 16 via Testcontainers, Zod validator, auth middleware>`
- **Mocked boundaries (external I/O only):** `<e.g., Stripe HTTP via MSW, system clock>`

### 4. Execution Output
| Command | Passed | Failed | Skipped | Duration |
|---|---|---|---|---|

### 5. Deliberately Untested / Deferred Gaps
- `<exact scenario + why deferred (e.g., requires load harness / sandbox key)>`
```

---

## 7. Verification / Self-Check Gate

- [ ] Zero DB mocking inside repository tests (`Q8` honored).
- [ ] Cross-tenant / unauthorized access explicitly tested for every private read & mutation.
- [ ] Zero flaky constructs (`setTimeout`/arbitrary sleeps, unseeded randomness, shared mutable globals, order dependence).
- [ ] Tests fail loudly on contract breaks rather than re-implementing buggy logic in assertions.
- [ ] Every reported test count comes from actual command execution (unexecuted tests marked explicitly).
