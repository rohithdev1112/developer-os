# Deterministic Test Data Factories & Fixtures

> **Purpose:** Keep tests readable, fast, parallel-safe, and free of flaky timestamps, brittle shared JSON blobs, or leaked real PII.

---

## 1. Core Principles

1. **Minimal Explicit Intent:** Each test overrides *only* the attributes relevant to the behavior under test; factory defaults supply valid, schema-compliant baseline fields.
2. **Deterministic Sequences & Seeded Randomness:** Never rely on unseeded `Math.random()` or wall-clock `new Date()`. Use deterministic counters/UUIDs and an injected `FixedClock`.
3. **Synthetic Non-PII Only:** Use RFC 2606 reserved domains (`@example.test`), RFC 555/dummy phone ranges, and gateway test tokens — never copy production customer data into test fixtures.
4. **Domain-Valid Invariants by Default:** Builders construct valid aggregates (e.g., balanced invoice totals matching line items) unless a test explicitly requests an invalid state for negative testing.
5. **Tenant-Scoped Isolation:** Every factory generating tenant-owned rows accepts or creates an explicit `tenantId` so parallel tests never collide on unique keys (`email`, `invoiceNumber`, `slug`).

---

## 2. TypeScript Builder Pattern (Domain & DB)

```ts
// tests/factories/invoice.builder.ts
import type { Invoice, InvoiceLineItem, InvoiceStatus } from '../../src/domain/invoice.js';

let sequence = 0;
export function resetFactorySequence(): void {
  sequence = 0;
}

export class InvoiceBuilder {
  private readonly seq = ++sequence;
  private tenantId = `tenant_test_${String(this.seq).padStart(4, '0')}`;
  private currency = 'USD';
  private status: InvoiceStatus = 'draft';
  private issuedAt: Date | null = null;
  private lines: InvoiceLineItem[] = [
    { description: 'Standard Seat', unitPriceMinorUnits: 2500n, quantity: 1 },
  ];

  static aDraft(): InvoiceBuilder {
    return new InvoiceBuilder();
  }

  forTenant(tenantId: string): this {
    this.tenantId = tenantId;
    return this;
  }

  withCurrency(currency: string): this {
    this.currency = currency;
    return this;
  }

  withLineItems(lines: InvoiceLineItem[]): this {
    this.lines = lines;
    return this;
  }

  issued(at = new Date('2026-01-15T10:30:00.000Z')): this {
    this.status = 'issued';
    this.issuedAt = at;
    return this;
  }

  voided(): this {
    this.status = 'voided';
    return this;
  }

  build(): Invoice {
    const subtotalMinorUnits = this.lines.reduce(
      (sum, line) => sum + line.unitPriceMinorUnits * BigInt(line.quantity),
      0n,
    );
    return {
      id: `inv_test_${String(this.seq).padStart(6, '0')}`,
      tenantId: this.tenantId,
      currency: this.currency,
      status: this.status,
      issuedAt: this.issuedAt,
      lines: [...this.lines],
      subtotalMinorUnits,
    };
  }
}
```

Reset sequences in `beforeEach` when asserting deterministic IDs, or rely on per-worker prefixes when running tests in parallel.

---

## 3. Database Persistence Factories & Teardown

- Separate **in-memory builders** (`InvoiceBuilder.aDraft().build()`) for fast unit tests from **persistence helpers** (`createPersistedInvoice(db, overrides)`) for integration tests.
- Persistence helpers always insert dependencies through the same tenant graph (e.g., `Tenant` → `Organization` → `Customer` → `Invoice`) so foreign-key and RLS checks match production.
- **Zero Mystery Fixtures:** Avoid giant shared `seed.sql` files where 200 tests silently depend on row #4 (`user_id = 4`). Reserve shared seeds strictly for read-only reference lookups (ISO currency codes, country codes, static permissions).
- **Cleanup Strategy:** Prefer rolled-back DB transaction (single-connection tests) or unique per-test `tenantId` with cascade/truncate cleanup in `afterAll` (multi-connection HTTP & concurrency tests).

---

## 4. PHP / Laravel Factory Standards

- Define explicit named states (`Invoice::factory()->for($tenant)->issued()->create()`).
- Enforce `withoutEvents()` only when intentionally isolating a unit invariant — never suppress observers that maintain security/audit integrity without testing them elsewhere.
- Pair Faker with a fixed seed (`fake()->seed(42)`) inside deterministic CI suites when reproducible output matters.
