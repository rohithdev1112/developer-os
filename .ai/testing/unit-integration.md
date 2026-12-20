# Unit & Integration Testing (Vitest / Jest)

> **Purpose:** Fast, deterministic unit tests for pure domain logic paired with real-engine integration tests using Testcontainers, transaction rollback isolation, and MSW/WireMock for external APIs.

---

## 1. Vitest Baseline Configuration

```ts
// vitest.config.ts (reference baseline)
import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    globals: false,
    environment: 'node',
    restoreMocks: true,
    clearMocks: true,
    mockReset: true,
    testTimeout: 10_000,
    hookTimeout: 30_000,
    coverage: {
      provider: 'v8',
      reporter: ['text', 'lcov', 'json-summary'],
      thresholds: {
        lines: 85,
        branches: 80,
        functions: 85,
        statements: 85,
      },
      exclude: ['**/*.d.ts', '**/generated/**', '**/migrations/**', 'tests/**'],
    },
  },
});
```

Separate projects/configs for fast unit vs container-backed integration:
- `pnpm test:unit` — `*.unit.test.ts` (zero Docker, `< 5s`)
- `pnpm test:integration` — `*.int.test.ts` (Testcontainers PG/MySQL/Mongo/Redis, sequential pool or per-test tenant isolation)

---

## 2. Unit Testing Standards (Domain & Pure Logic)

- **Zero I/O, zero network, zero timers.** Inject `ClockPort` (`FixedClock`) and `IdGeneratorPort` (`SequentialIdGenerator`).
- **AAA Structure** (Arrange – Act – Assert) with single clear behavior per `it(...)`.
- **Table-driven boundary tests (`it.each`)** for pricing, tax rounding, date/DST math, permissions matrices, and parsers.
- **Property-based tests (`fast-check`)** for invariants:
  - Double-entry ledger: sum of debits always equals sum of credits across arbitrary line counts.
  - Money allocation / split: sum of allocated parts always equals exact original minor-unit total (zero lost pennies).
  - Serialization round-trip: `decode(encode(x))` equals `x`.

```ts
import { describe, expect, it } from 'vitest';
import fc from 'fast-check';
import { allocateMinorUnits } from '../src/domain/money.js';

describe('allocateMinorUnits', () => {
  it('conserves exact total across arbitrary positive weights', () => {
    fc.assert(
      fc.property(
        fc.bigInt({ min: 0n, max: 100_000_000n }),
        fc.array(fc.integer({ min: 1, max: 100 }), { minLength: 1, maxLength: 12 }),
        (total, weights) => {
          const parts = allocateMinorUnits(total, weights);
          expect(parts.reduce((acc, p) => acc + p, 0n)).toBe(total);
        },
      ),
    );
  });
});
```

---

## 3. Integration Testing Standards (Real Dependencies)

1. **Testcontainers / CI Service Engine:** Run migrations once in `globalSetup` against the exact major version deployed to prod (e.g., `postgres:16-alpine`).
2. **Parallel-Safe State Isolation:** Choose one strategy consistently:
   - Unique `tenantId` per test (preferred for HTTP full-stack & concurrency tests that open separate DB connections/transactions).
   - Outer transaction rolled back in `afterEach` (works only when code under test shares the same client connection).
3. **External HTTP Only Mocked at Wire Boundary:** Use **MSW** (`setupServer` with `onUnhandledRequest: 'error'`) or **WireMock** to simulate Stripe/SendGrid/webhook providers, timeouts, `429`, and `500` responses. Never allow silent live internet calls.
4. **Mandatory Integration Scenarios:**
   - Schema constraints (`NOT NULL`, `UNIQUE`, `CHECK`, composite `FK`) throw expected mapped domain errors.
   - Optimistic concurrency (`version` mismatch → `409 Conflict`) and parallel double-submit with same `Idempotency-Key`.
   - RLS policy under pooled connection: Tenant A session receives 0 rows when querying Tenant B UUID, and session reset clears `app.tenant_id`.
   - Outbox atomicity: failed DB write persists zero outbox events; committed write persists both entity and event atomically.
   - Transaction rollback leaves zero partial state.

---

## 4. Shared Adapter Contract Tests

When defining a port (e.g., `InvoiceRepository`, `ObjectStoragePort`), export a single reusable `runInvoiceRepositoryContract(factory)` suite and execute it against **both** the in-memory fake (used by fast unit tests) and the real PostgreSQL/S3 adapter. This eliminates fake-to-real behavior drift.
