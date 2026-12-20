# Enterprise Design Patterns Catalog

> **Scope:** Pragmatic catalog of patterns proven to reduce coupling and defects in enterprise systems — plus explicit constraints on **when NOT to apply them**.

---

## 1. Pattern Selection Matrix

| Problem / Force | Pattern | Layer | When NOT to Use |
|---|---|---|---|
| Multiple interchangeable algorithms (pricing, tax, shipping, payment gateways) | **Strategy** | Domain / Application | Only 1 stable rule with no roadmap for variants |
| Complex lifecycle with illegal transitions (`Draft -> Issued -> Paid -> Void`) | **State Machine / Explicit Transition Table** | Domain | Simple boolean flag (`isArchived`) |
| Atomic DB write + reliable async event publishing | **Transactional Outbox** | Infrastructure | Ephemeral non-critical telemetry (e.g., debug logs) |
| Long-running multi-step workflow across contexts with compensation | **Saga / Process Manager** | Application | Single DB transaction handles all invariants |
| Decoupling third-party API model changes from domain | **Anti-Corruption Layer (ACL)** | Infrastructure Adapter | Internal libraries under same repo ownership |
| Guarding external dependency outages from cascading | **Circuit Breaker + Timeout + Bulkhead** | Infrastructure Adapter | In-process synchronous calls |
| Safe retry of mutating HTTP/queue requests | **Idempotency Key** | Presentation / Application | Pure read (`GET`) queries |
| Complex, composable domain filter/eligibility predicates | **Specification** | Domain | One-off 2-line `if` statement |
| Cross-cutting concerns (logging, auth, validation, timing) | **Decorator / Pipeline Middleware** | Application / Presentation | Hiding core domain mutations inside invisible decorators |
| Coordinating atomic persistence of one or more operations | **Unit of Work** | Application Port / Infra | Single-statement read-only queries |
| Complex multi-attribute test/domain construction | **Builder (Test Data Builder / Factory)** | Domain / Tests | Flat 3-field DTOs (use object literal) |

---

## 2. Canonical High-Value Implementations

### Explicit State Transition Table (Prevents Invalid Mutations)

```ts
export type InvoiceStatus = 'draft' | 'issued' | 'partially_paid' | 'paid' | 'void';

const ALLOWED_TRANSITIONS: Readonly<Record<InvoiceStatus, readonly InvoiceStatus[]>> = {
  draft: ['issued', 'void'],
  issued: ['partially_paid', 'paid', 'void'],
  partially_paid: ['paid'],
  paid: [],
  void: [],
};

export function assertCanTransition(from: InvoiceStatus, to: InvoiceStatus): void {
  if (!ALLOWED_TRANSITIONS[from].includes(to)) {
    throw new InvalidStateTransitionError('Invoice', from, to);
  }
}
```

### Idempotency Key Pattern (Financial & Mutating Endpoints)
1. Client sends `Idempotency-Key: <uuid-v4>` header.
2. Compute canonical SHA-256 hash of `(method, path, normalizedBody)`.
3. Insert `(tenant_id, key, request_hash, state='in_progress')` inside DB transaction with `UNIQUE(tenant_id, key)`.
4. If unique conflict:
   - Same `request_hash` + `completed` -> replay stored status code & response body.
   - Different `request_hash` -> return `422 Unprocessable Entity` (key reuse conflict).
   - State `in_progress` -> return `409 Conflict` with `Retry-After`.
5. On handler success -> persist `response_status`, `response_body`, `state='completed'` atomically with mutation.

### Anti-Corruption Layer (ACL)
Place an explicit translator class at the boundary of any legacy ERP, SOAP gateway, or third-party webhook so external quirks (`status_code: "04"`, amounts as formatted strings `"$1,234.50"`, inconsistent timezones) **never** pollute the internal Domain model.

### Decorator for Resilience / Telemetry
Wrap driven port implementations at the Composition Root rather than mixing retries/metrics into adapter business logic:

```text
Application -> LoggingDecorator -> TimeoutRetryDecorator -> StripePaymentAdapter
```

---

## 3. Patterns to Avoid / Retire

| Legacy Pattern | Why Avoided in Modern TS / PHP 8.3+ | Preferred Replacement |
|---|---|---|
| **Service Locator** (`Container::get()` inside business logic) | Hides dependencies, breaks testability, fails at runtime | Constructor injection wired at Composition Root |
| **Global Mutable Singleton** (shared state across requests) | Cross-tenant data leakage, race conditions in async runtimes | Request-scoped context or stateless pure services |
| **Active Record leaked into Controllers/Views** | Couples DB schema to transport, enables mass-assignment bugs | Explicit DTOs + Repository mapping |
| **Generic `IRepository<T>` with `findAll()`** | Encourages unbounded queries and leaks query-builder abstractions | Domain-specific repositories with bounded cursor pagination |
| **Inheritance-based Template Method trees** | Fragile base class problem | Composition + strategy functions/interfaces |

---

## 4. Verification Checklist

- [ ] Every pattern introduced solves an explicit, documented force (no pattern tourism).
- [ ] All state machines enumerate legal transitions declaratively and reject invalid transitions deterministically.
- [ ] Mutating external/financial endpoints implement the Idempotency Key pattern with request-hash verification.
- [ ] Third-party schemas terminate inside an ACL mapper before touching Application or Domain code.
- [ ] Zero Service Locators or mutable request-spanning Singletons exist outside the Composition Root.
