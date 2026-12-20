# SOLID Design Principles Standard

> **Scope:** Operational, code-reviewable interpretation of SOLID for production TypeScript/Node.js, React, and PHP 8.3+ systems.  
> **Goal:** Minimize change blast radius, isolate volatile dependencies, and keep domain logic testable without mocking half the runtime.

---

## 1. Principle Matrix & Violation Signals

| Principle | Operational Rule | Concrete Violation Signal | Remediation |
|---|---|---|---|
| **S — Single Responsibility (SRP)** | A module/class has **one axis of change** (one actor/stakeholder reason to change). | `OrderService` computes tax, writes SQL, sends SendGrid emails, renders PDFs, and formats HTTP status codes. | Split into domain policy (`TaxCalculator`), use case (`PlaceOrderHandler`), notifier port (`OrderNotifier`), and presenter. |
| **O — Open/Closed (OCP)** | Extend behavior by adding new strategies/plugins/handlers rather than editing central switch chains for every new variant. | 180-line `switch (paymentProvider)` modified inside core checkout logic on every gateway integration. | Define `PaymentGatewayPort` registry/strategy map resolved at the Composition Root. |
| **L — Liskov Substitution (LSP)** | Subtypes/implementations must honor the full contract (preconditions, postconditions, invariants, error semantics) of the base abstraction. | `ReadOnlyRepository` implementing `Repository` and throwing `NotImplementedError` on `save()`. | Segregate interfaces (`ReadableRepository`, `WritableRepository`). Never throw unsupported-op exceptions from required methods. |
| **I — Interface Segregation (ISP)** | Clients must depend only on the narrow subset of methods they actually call. | `UserService` interface with 22 methods forcing a read-only audit consumer to mock 21 unused methods. | Slice into cohesive role interfaces (`UserReader`, `UserCredentialWriter`, `UserRoleAssigner`). |
| **D — Dependency Inversion (DIP)** | High-level policies and low-level details both depend on abstractions owned by the **policy** layer. | Use case directly does `new Stripe(process.env.STRIPE_KEY)` or imports `prisma` singleton. | Inject `PaymentGatewayPort` via constructor; instantiate concrete `StripeGateway` only in Composition Root. |

---

## 2. Production Nuances (Avoiding Dogmatic Over-Engineering)

### SRP ≠ "One Function Per File"
SRP groups code that **changes together for the same stakeholder**. Splitting a cohesive 40-line invariant check across 5 tiny files creates indirection cost without decoupling.

- **Good cohesion:** `Invoice.issue()`, `Invoice.void()`, `Invoice.assertDraft()` live together inside `Invoice` because they all protect the same lifecycle invariants.
- **Bad coupling:** Putting `Invoice.toCsvRow()` or `Invoice.sendEmail()` inside the `Invoice` entity mixes accounting rules with presentation/delivery actors.

### OCP via Composition Over Inheritance
Prefer **functional composition, discriminated unions, and strategy records** over deep class inheritance hierarchies (`BaseAbstractManager -> TenantAwareManager -> CachedTenantManager`).

```ts
export interface DiscountStrategy {
  readonly kind: 'percentage' | 'fixed' | 'tiered';
  calculate(subtotalCents: bigint): bigint;
}

export class DiscountEngine {
  constructor(private readonly strategies: ReadonlyMap<string, DiscountStrategy>) {}

  apply(kind: string, subtotalCents: bigint): bigint {
    const strategy = this.strategies.get(kind);
    if (!strategy) {
      throw new UnsupportedDiscountStrategyError(kind);
    }
    return strategy.calculate(subtotalCents);
  }
}
```

### LSP Contract Rules for Repository & Port Implementations
Every implementation of a port (e.g., Postgres repo, in-memory test fake, Redis-backed adapter) must agree on:

1. **Nullability & Not-Found semantics:** Either all implementations return `null` or all throw `NotFoundError`. Never mix.
2. **Idempotency guarantees:** If a port specifies idempotent `save()` / `delete()`, retries must not duplicate rows or fail unexpectedly.
3. **Tenant isolation:** Every adapter must enforce the same `tenantId` predicate — an in-memory fake that ignores `tenantId` invalidates security tests.
4. **Input mutation:** Adapters must not mutate caller-owned command/entity objects as a side effect.

### ISP in TypeScript & PHP
Use structural TypeScript types or narrow PHP interfaces at consumer boundaries:

- **TypeScript:** Prefer `Pick<OrderRepository, 'findById'>` or explicit `OrderFinder` interface for query handlers that never mutate state.
- **PHP 8.3+:** Compose intersection types (`OrderReader&OrderLocker`) when a rare coordinator needs multiple narrow contracts instead of bloating one god interface.

### DIP: Where NOT to Create Interfaces
Do **not** create 1:1 `FooService` / `IFooService` pairs for:
- Pure deterministic domain helpers (Value Objects, formatters, math/tax functions).
- Internal private collaborators with a single stable implementation and zero I/O.
- Data containers / DTOs / Zod schemas.

**Create an interface ONLY when at least one is true:**
1. It crosses an I/O or external vendor boundary (DB, queue, HTTP, cache, filesystem, clock, RNG, KMS).
2. Multiple production strategies exist (payment providers, notification channels, storage drivers).
3. It defines a cross-module public contract owned by the consuming module.

---

## 3. Code Review Decision Table

| Question | If NO -> Action |
|---|---|
| Does changing a transport/vendor SDK leave Domain & Application untouched? | Violation of **DIP** — extract a port in `application/ports/`. |
| Can a single unit test exercise the policy without mocking > 2 collaborators? | Violation of **SRP / ISP** — split policy or narrow interfaces. |
| Can a new provider/rule be registered without editing existing tested handlers? | Violation of **OCP** — introduce strategy/handler registry. |
| Do all fakes/adapters pass the exact same shared contract test suite? | Violation of **LSP** — tighten contract and run shared test suite. |
| Are methods on an interface all called by at least one client using that interface? | Violation of **ISP** — split into role-specific interfaces. |

---

## 4. Verification Checklist

- [ ] No class/module combines business policy + persistence + transport + notification.
- [ ] Zero deep inheritance chains (`depth > 2`); favor composition and interfaces.
- [ ] Shared contract tests exist for critical ports with multiple implementations (real adapter + in-memory fake).
- [ ] No `NotImplementedError` or empty no-op overrides violating LSP.
- [ ] Zero speculative `I*Service` interfaces wrapping pure in-process helpers.
