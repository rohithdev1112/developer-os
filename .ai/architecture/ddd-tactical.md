# Tactical Domain-Driven Design (DDD) Standard

> **Scope:** Tactical building blocks for core domains (CRM pipelines, ERP inventory/procurement, Billing ledgers, multi-tenant entitlements).  
> **Rule:** Apply full tactical DDD only to **core/high-invariant subdomains**. Use lightweight transaction scripts for simple CRUD/supporting subdomains.

---

## 1. Building Block Contract Matrix

| Building Block | Identity | Mutability | Equality | Validation Site | Persistence |
|---|---|---|---|---|---|
| **Entity** | Unique immutable ID (`EntityId`) | Controlled via domain methods only | By ID | Constructor + every state transition | Via Aggregate Root repository only |
| **Aggregate Root** | Global/tenant-scoped ID | Controlled via command methods | By ID | Protects **all** invariants inside consistency boundary | **1 Aggregate = 1 Repository = 1 Transaction** |
| **Value Object (VO)** | None | **Strictly immutable** (`readonly`) | Structural (all attributes) | Constructor (fail-fast; invalid VO cannot exist) | Embedded columns / JSONB / composite type |
| **Domain Event** | Event ID + occurred timestamp | Immutable fact (past tense) | Event ID | Factory from Aggregate transition | Persisted via Transactional Outbox |
| **Domain Service** | Stateless | N/A | N/A | Validates cross-aggregate invariants | Never performs I/O directly (receives VOs/entities or pure specs) |
| **Repository** | N/A | N/A | N/A | Enforces tenant scope & optimistic version check | Persists/reconstitutes **complete Aggregates** only |
| **Specification** | Stateless | N/A | N/A | Encapsulates reusable business predicate | Evaluable in-memory or translated in repo adapter |

---

## 2. Aggregate Design Rules (Vaughn Vernon's Four Rules)

1. **Model true invariants in consistency boundaries.** If two fields/child rows must be strongly consistent on every write (e.g., `JournalEntry` debits === credits; `Order` total === sum of line items), they belong in the **same Aggregate**.
2. **Design small Aggregates.** Large object graphs (`Tenant -> all Users -> all Invoices -> all Payments`) destroy concurrency and cause lock contention. Keep child collections strictly bounded.
3. **Reference other Aggregates by ID only.** Hold `customerId: CustomerId`, never an embedded `customer: Customer` entity graph.
4. **Use eventual consistency outside the boundary.** Cross-aggregate side effects (e.g., `InvoiceIssued` -> update `AccountBalance` projection, send email, grant entitlement) propagate via **Domain Events + Transactional Outbox** (or an explicit Process Manager / Saga).

```text
+-----------------------------------+       ID ref only        +----------------------------------+
| Aggregate: Invoice                | -----------------------> | Aggregate: Customer              |
|  - id: InvoiceId                  |   customerId: CustomerId |  - id: CustomerId                |
|  - tenantId: TenantId             |                          |  - tenantId: TenantId            |
|  - status: Draft|Issued|Paid|Void |                          |  - creditLimit: Money            |
|  - version: number (optimistic)   |                          +----------------------------------+
|  - lines: InvoiceLine[] (bounded) |
|  + issue(clock, number): Event    | ---> Outbox Event: InvoiceIssuedV1 (same DB tx)
|  + recordPayment(amount): Event   |
+-----------------------------------+
```

---

## 3. Invariant & Construction Rules

### Make Illegal States Unrepresentable
- **Private constructors** + named static factories:
  - `Invoice.createDraft(...)` enforces creation invariants and records `InvoiceDraftCreated`.
  - `Invoice.reconstitute(snapshot)` restores persisted state **without** re-firing creation events or bypassing corruption checks.
- **No public setters (`setStatus`, `setTotal`, `setBalance`).** Every mutation uses ubiquitous domain language (`issue()`, `approve()`, `void(reason)`, `allocateStock(qty)`).
- **Primitive obsession forbidden for critical fields.** Wrap `Money` (integer minor units + ISO 4217 currency), `TenantId`, `EmailAddress`, `Quantity`, `DateRange`, `PercentageBps` (basis points) as Value Objects.

### Canonical Money Value Object (Zero Floating Point)

```ts
export class Money {
  private constructor(
    public readonly minorUnits: bigint,
    public readonly currency: string, // ISO 4217 uppercase 3-letter code
  ) {}

  static ofMinorUnits(minorUnits: bigint, currency: string): Money {
    const normalized = currency.trim().toUpperCase();
    if (!/^[A-Z]{3}$/.test(normalized)) {
      throw new InvalidCurrencyError(currency);
    }
    return new Money(minorUnits, normalized);
  }

  add(other: Money): Money {
    this.assertSameCurrency(other);
    return new Money(this.minorUnits + other.minorUnits, this.currency);
  }

  subtract(other: Money): Money {
    this.assertSameCurrency(other);
    return new Money(this.minorUnits - other.minorUnits, this.currency);
  }

  private assertSameCurrency(other: Money): void {
    if (this.currency !== other.currency) {
      throw new CurrencyMismatchError(this.currency, other.currency);
    }
  }
}
```

---

## 4. Domain Events & Transactional Outbox Contract

Aggregates **collect** domain events internally; they never publish directly to Kafka/RabbitMQ/BullMQ (which breaks atomicity with the DB commit).

```json
{
  "eventId": "01J8Z8M4X9N2K7P3Q5R6S7T8U9",
  "eventType": "billing.invoice.issued",
  "schemaVersion": 1,
  "occurredAt": "2026-01-15T10:30:00.000Z",
  "tenantId": "01J8Z8K1...",
  "aggregateType": "Invoice",
  "aggregateId": "01J8Z8M3...",
  "aggregateVersion": 2,
  "correlationId": "req_01J8Z8...",
  "causationId": "cmd_01J8Z8...",
  "payload": {
    "invoiceNumber": "INV-2026-000142",
    "totalMinorUnits": "125000",
    "currency": "USD",
    "dueAt": "2026-02-14T23:59:59.000Z"
  }
}
```

**Outbox rules:**
1. Persist aggregate state + outbox rows in the **same atomic DB transaction**.
2. Relay worker publishes outbox rows with **at-least-once** delivery and marks `published_at`.
3. Every consumer **must be idempotent** (deduplicate by `(consumer_name, event_id)` inside consumer transaction).
4. Evolve event payloads strictly additively; breaking changes require a new `schemaVersion` or new `eventType`.

---

## 5. Optimistic Concurrency Control

Every Aggregate Root carries an integer `version` column. Repository `save()` executes:

```sql
UPDATE invoices
SET status = $1, version = version + 1, updated_at = $2
WHERE id = $3 AND tenant_id = $4 AND version = $5;
```

- `rowCount === 0` -> throw `ConcurrencyConflictError` (maps to HTTP `409 Conflict` with retry guidance).
- Never use blind "last write wins" on financial, inventory, approval, or quota aggregates.

---

## 6. Subdomain Classification Gate

| Subdomain Type | Characteristic | Tactical Pattern |
|---|---|---|
| **Core** | Competitive differentiator, complex invariants, high failure cost | Full tactical DDD (Aggregates, VOs, Domain Events, Outbox, Property tests) |
| **Supporting** | Necessary domain glue, moderate rules | Clean module + Entities/VOs without heavy eventing |
| **Generic** | Auth, email delivery, file storage, PDF rendering | Buy/adopt library behind a thin Port; do not hand-roll DDD model |

---

## 7. Verification Checklist

- [ ] Every Aggregate protects a real transactional invariant and references other Aggregates by ID only.
- [ ] Zero public setters or anemic property-bag mutations on core Entities.
- [ ] All money, tax, rate, and quantity calculations use integer minor units / basis points / `DECIMAL` VOs.
- [ ] Optimistic concurrency (`version`) checked on every Aggregate update; `409 Conflict` on mismatch.
- [ ] Domain events persisted in the same DB transaction via Transactional Outbox and consumed idempotently.
- [ ] Ubiquitous language matches product/domain specs across class names, events, DB tables, and API routes.
