# Testing Engineering Guide

Pragmatic, high-signal testing strategy optimizing for **confidence per millisecond** and preventing real regressions across logic, databases, APIs, UI, mobile, and security boundaries.

---

## 1. Enterprise Test Pyramid

```mermaid
flowchart TB
    e2e["E2E / Critical Journeys (Playwright / Maestro) — ~10%"]
    contract["API Contract, Integration & Negative Security (Testcontainers) — ~25-30%"]
    unit["Unit Tests (Domain Invariants, Money Math, Policies, Pure Utils) — ~60-65%"]
```

- **Unit tests** run in milliseconds with zero network/DB/filesystem. Test edge cases, boundary math, rounding, state machines, and authorization policy matrices exhaustively.
- **Integration tests** run against **real PostgreSQL/MySQL/MongoDB/Redis** (via Testcontainers or isolated CI service containers)—never mock SQL queries or ORMs and assume migrations, RLS, unique constraints, and deferred ledger triggers work!
- **Contract tests** verify HTTP responses and error payloads match OpenAPI 3.1 / RFC 9457 schemas.
- **E2E tests** cover a lean set of revenue-critical journeys (auth/MFA, core CRM/ERP CRUD, invoice payment flow, logout/tenant switch) plus automated `@axe-core/playwright` accessibility checks.

---

## 2. Recommended Stack Matrix

| Stack | Unit / Integration | E2E / Visual / A11y |
|---|---|---|
| TypeScript / Node / Express | Vitest (or Jest) + Supertest + Testcontainers | Playwright + `k6` (load) |
| React / Next.js | Vitest + React Testing Library + MSW | Playwright + `@axe-core/playwright` |
| React Native (Expo / CLI) | Jest + React Native Testing Library | Maestro (preferred) or Detox |
| PHP 8.3+ / Laravel | Pest or PHPUnit + real test DB | Playwright (for full-stack apps) |

---

## 3. Mandatory Negative Security Tests

Every feature PR touching auth, tenants, mutations, or billing includes negative assertions:
1. **Unauthenticated:** Expect `401` on every private endpoint.
2. **Cross-Tenant (BOLA / IDOR):** Authenticate as Tenant A, target Tenant B's real resource UUID → assert `403`/`404` and verify DB state is unchanged.
3. **Privilege Escalation:** Standard member attempts admin action (invite, export, approve, void) → assert `403`.
4. **Input Abuse / Mass Assignment:** Inject unexpected fields (`role: 'admin'`, `tenantId`, `price: 0`, `$gt` operators, invalid enum) → assert rejected or strictly ignored.
5. **Webhook & Idempotency:** Invalid HMAC returns `401/403`; stale timestamp rejected; duplicate `Idempotency-Key` or webhook `event_id` executes side effect **exactly once**.
6. **Concurrency / Double-Spend:** Parallel requests debiting the same balance or reserving the last stock unit allow exactly one winner.

---

## 4. Test Quality Rules (Zero Flakiness)

- **Deterministic clocks & randomness:** Inject a `Clock` interface or freeze fake timers (`vi.useFakeTimers()`); never rely on `Date.now()` races or arbitrary `sleep(2000)`.
- **Independent isolated tests:** Each test seeds its own unique data via factories/builders and cleans up (transaction rollback or isolated schema). Tests must pass in **any order**.
- **Assert behavior, not implementation details:** Never assert internal private method call counts when checking observable output/state is clearer.
- **Avoid snapshot bloat:** Do not blindly snapshot huge React trees or JSON blobs; assert specific meaningful fields and user-visible roles/labels.
- **Zero skipped broken tests without ticket:** `it.skip`/`@skip` requires a linked issue ID and expiration date.

---

## 5. Coverage Philosophy

Track coverage as a **regression signal**, not a vanity quota:
- `>= 90%` branch coverage on **domain math, billing/ledger, tax, authz policies, and parsers**.
- Meaningful integration coverage on **every mutation endpoint, migration, and RLS policy**.
- Never write meaningless getter/setter assertions just to hit `100%` line count.

See [Testing AI Standards](../.ai/testing/README.md) and [Pre-PR Checklist](../checklists/pre-pr.md).
