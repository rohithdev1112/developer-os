# Testing Standards & Quality Gates

> **Scope:** Test architecture (Testing Trophy), coverage strategy, security/tenant isolation tests, determinism, test data builders, and CI gates across TypeScript, React/Next.js, React Native, and PHP 8.3+.

---

## 1. Test Portfolio Strategy (Pragmatic Testing Trophy)

| Test Layer | Target Scope | Real Dependencies | Mocking Rule | Speed Target | Share |
|---|---|---|---|---|---|
| **Static Analysis** | Types, lint, architecture boundaries, SAST | Compiler / linters | N/A | < 15s | Foundation |
| **Unit Tests** | Domain entities, VOs, state machines, policies, pure calculators | None | Zero mocks for pure code; frozen clock/ID | < 10ms / test | ~40% |
| **Integration Tests** | Use cases, DB repos, migrations, RLS, queues, HTTP endpoints | **Real ephemeral DB/Redis** (Testcontainers / Docker) | Mock **only** external third-party HTTP (MSW/WireMock) | < 200ms / test | ~40% |
| **Contract Tests** | Port adapters vs fakes; API OpenAPI schema; event payload schemas | Wire mocks / provider fixtures | Shared suite across fake + real adapter | < 100ms / test | ~10% |
| **E2E Tests** | Critical revenue/auth user journeys (login, checkout, invoice issue) | Full app stack (Playwright / Maestro) | Only external SaaS gateways | < 30s / flow | ~10% |

**Anti-pattern:** Unit tests that mock Prisma/SQL/Redis and only assert `expect(mockRepo.save).toHaveBeenCalledTimes(1)` test implementation trivia, not real correctness.

---

## 2. Mandatory Test Categories for Every Production Feature

1. **Happy path:** Primary expected state transition and persisted outcome.
2. **Domain invariants & edge cases:** Boundary values (0, negative, max length, leap year, DST, currency mismatch, empty list, rounding remainder).
3. **Authorization & RBAC/ABAC:** Unauthenticated (`401`), wrong role (`403`), wrong object owner (`403`/`404`).
4. **Multi-tenant isolation (BLOCKER gate):** Tenant A **cannot** read, update, delete, export, or link Tenant B's IDs.
5. **Concurrency & idempotency:** Duplicate `Idempotency-Key` returns cached response without double charge/write; stale `version` returns `409 Conflict`.
6. **Regression test:** Every bug fix **must** add a failing test reproducing the exact defect before applying the fix.

---

## 3. Determinism & Flakiness Policy (Zero Tolerance)

- **No `setTimeout` / `sleep()` waits.** Use deterministic polling assertions (`waitFor`, fake timers, Playwright auto-wait).
- **Freeze clocks and IDs:** Inject `ClockPort` / `FixedClock` and deterministic seeded UUID/ULID generators.
- **Isolate test state:** Run each integration test inside a rolled-back DB transaction or truncate/unique `tenantId` per test so tests execute safely in parallel.
- **No external internet calls** in CI unit/integration tests.
- **Quarantine flaky tests immediately** with an owner and 48h fix SLA — never normalize re-running CI until green.

---

## 4. Test Structure & Naming

Use **Arrange – Act – Assert** (AAA) with explicit behavior-oriented names:

```ts
describe('Invoice.issue', () => {
  it('transitions draft invoice to issued, freezes totals, and emits InvoiceIssuedEvent', () => {
    // Arrange
    const invoice = InvoiceBuilder.aDraft()
      .withLineItem({ unitPriceMinorUnits: 5000n, quantity: 2, currency: 'USD' })
      .build();
    const clock = FixedClock.at('2026-01-15T10:30:00.000Z');

    // Act
    invoice.issue(InvoiceNumber.of('INV-2026-000001'), clock);

    // Assert
    expect(invoice.status).toBe('issued');
    expect(invoice.total.minorUnits).toBe(10000n);
    expect(invoice.pullDomainEvents()).toContainEqual(
      expect.objectContaining({ eventType: 'billing.invoice.issued' }),
    );
  });

  it('rejects issuing an already voided invoice', () => {
    const invoice = InvoiceBuilder.aDraft().voided().build();
    expect(() => invoice.issue(InvoiceNumber.of('INV-2026-000002'), FixedClock.now()))
      .toThrow(InvalidStateTransitionError);
  });
});
```

---

## 5. Coverage Expectations (Meaningful, Not Vanity)

| Module / Layer | Minimum Target | Notes |
|---|---|---|
| Billing / Ledger / Tax / Auth / Multi-tenant policies | **>= 90% branch** | Add property-based tests (e.g., `fast-check`) for ledger balance invariants (`sum(debits) === sum(credits)`) |
| Core Domain & Application Use Cases | **>= 85% line / 80% branch** | Focus on invariants and error paths |
| HTTP Adapters / UI Components | Key states covered | Cover loading, empty, error, success, keyboard/a11y paths |
| Generated code / DTO types / pure config wiring | Excluded | Never write junk tests to inflate numbers |

---

## 6. Verification Checklist

- [ ] Every PR adds tests for happy path, boundary/error cases, and authorization/tenant scope.
- [ ] Bug fixes include a regression test verified to fail before the fix.
- [ ] Integration tests run against real DB engine (not SQLite substituting Postgres features like RLS/JSONB!).
- [ ] Zero hard-coded sleeps, network dependencies, or order-dependent shared mutable state.
- [ ] Test suite runs deterministically and passes in CI with zero skipped unexplained `.skip`/`.only`.
