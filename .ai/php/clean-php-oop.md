# Clean PHP OOP (Framework-Agnostic)

> **Scope:** Production object-oriented design for framework-agnostic PHP services, reusable Composer packages, Slim/Mezzio/Symfony microservices, and decoupled domain cores.

---

## 1. Hexagonal / Clean Architecture Layers

Enforce strict inward dependency flow:

```text
src/
  Domain/          # Pure PHP: Entities, Aggregate Roots, Value Objects, Domain Events, Exceptions, Repo Interfaces
  Application/     # Use-case Handlers, Commands/Queries (readonly DTOs), Port Interfaces (Clock, Mailer, PaymentGateway)
  Infrastructure/  # PDO Repositories, Redis Cache, HTTP Clients (PSR-18), Monolog, Queue Adapters
  Presentation/    # PSR-15 Middleware, PSR-7 Request Handlers, Serializers, CLI Commands
  Bootstrap/       # Composition Root (PSR-11 container wiring, config validation)
```

Invariants:
- `Domain/` has **zero** dependencies on frameworks, PDO, HTTP, filesystem, Redis, or env vars.
- `Application/` depends only on `Domain/` and PSR interfaces (`Psr\Clock\ClockInterface`, `Psr\Log\LoggerInterface`, `Psr\EventDispatcher\EventDispatcherInterface`).
- Only `Infrastructure/` and `Bootstrap/` touch concrete I/O libraries.
- Wire every concrete class explicitly in the Composition Root—no service locator calls (`$container->get(...)`) inside domain or application classes.

---

## 2. PSR Interoperability Matrix

Use standard PHP-FIG interfaces at module boundaries so adapters remain swappable without rewriting business logic:

| Concern | PSR Standard | Production Usage |
|---|---|---|
| Autoloading | PSR-4 | 1 class/interface/enum per file matching path |
| Logging | PSR-3 | `LoggerInterface` (Monolog JSON handler in prod) |
| Caching | PSR-6 / PSR-16 | Explicit TTL & tenant-prefixed cache keys |
| HTTP Messages & Factories | PSR-7 / PSR-17 | Immutable `ServerRequestInterface` / `ResponseInterface` |
| HTTP Middleware & Handlers | PSR-15 | Composable auth, CORS, rate-limit, trace, error middleware |
| HTTP Client | PSR-18 | `ClientInterface` with timeouts, TLS verify, retry wrapper |
| Container | PSR-11 | Composition root only (PHP-DI / Symfony DI / League) |
| Event Dispatching | PSR-14 | In-process synchronous domain events |
| Clock | PSR-20 | `ClockInterface` for deterministic UTC time |

---

## 3. Value Objects

Value Objects eliminate primitive obsession, centralize validation, and guarantee that invalid states cannot exist in memory.

```php
<?php

declare(strict_types=1);

namespace App\Billing\Domain;

use InvalidArgumentException;

final readonly class Money
{
    public function __construct(
        public int $minorUnits,
        public Currency $currency,
    ) {}

    public function add(self $other): self
    {
        $this->assertSameCurrency($other);

        // Guard against 64-bit signed integer overflow on extreme ledger inputs.
        $sum = $this->minorUnits + $other->minorUnits;
        if (! \is_int($sum)) {
            throw new \OverflowException('Money addition overflowed integer bounds.');
        }

        return new self($sum, $this->currency);
    }

    public function assertNonNegative(): void
    {
        if ($this->minorUnits < 0) {
            throw new InvalidArgumentException('Money amount must be non-negative.');
        }
    }

    private function assertSameCurrency(self $other): void
    {
        if ($this->currency !== $other->currency) {
            throw new InvalidArgumentException(
                sprintf('Currency mismatch: %s vs %s.', $this->currency->value, $other->currency->value),
            );
        }
    }
}
```

Standard value objects to define per codebase: `TenantId`, `UserId`, `EmailAddress` (normalized lowercase, validated length/format), `Money`, `DateRange` (asserts `$start <= $end`), `IdempotencyKey`, `IpAddress`.

---

## 4. Entities, Aggregate Roots & Domain Events

- **Identity equality:** Entities compare by typed ID (`$a->id()->equals($b->id())`), never by object reference or mutable attributes.
- **Encapsulation:** No public setters (`setStatus()`, `setTotal()`). Expose intent-revealing state-transition methods (`issue(DateTimeImmutable $now)`, `recordPayment(Money $amount, PaymentId $id)`) that enforce invariants atomically.
- **Aggregate boundaries:** Keep aggregates small (one transactional consistency boundary). Reference other aggregates by ID only, not deep object graphs.
- **Record domain events internally:** Pull and dispatch events via `pullDomainEvents()` *after* the repository transaction commits (or persist to the outbox table inside the same transaction).

```php
final class Invoice
{
    /** @var list<object> */
    private array $events = [];

    public function __construct(
        private readonly InvoiceId $id,
        private readonly TenantId $tenantId,
        private InvoiceStatus $status,
        private readonly Money $total,
        private ?DateTimeImmutable $issuedAt = null,
    ) {}

    public function issue(DateTimeImmutable $now): void
    {
        if (! $this->status->canTransitionTo(InvoiceStatus::Issued)) {
            throw InvalidInvoiceTransition::from($this->id, $this->status, InvoiceStatus::Issued);
        }

        $this->total->assertNonNegative();
        $this->status = InvoiceStatus::Issued;
        $this->issuedAt = $now;
        $this->events[] = new InvoiceIssued($this->id, $this->tenantId, $this->total, $now);
    }

    /** @return list<object> */
    public function pullDomainEvents(): array
    {
        $pending = $this->events;
        $this->events = [];

        return $pending;
    }
}
```

---

## 5. Repository Contracts & Unit of Work

- Define repository interfaces in `Domain/` using domain terms (`findById(TenantId $tenantId, InvoiceId $id): ?Invoice`, `save(Invoice $invoice): void`), never SQL/ORM jargon (`whereRaw`, `paginate`, `Builder`).
- Require `TenantId` as a mandatory parameter on every multi-tenant read method—make cross-tenant reads unrepresentable at the type level.
- Use explicit `TransactionManager` interface in `Application/` implemented by PDO `beginTransaction`/`commit`/`rollBack` with deadlock retry logic in `Infrastructure/`.

---

## 6. Typed Exception Hierarchy & HTTP Mapping

Separate domain errors (expected business rule violations) from infrastructure failures (transient DB outage, timeout, bug):

```text
Throwable
  └── DomainException (abstract: carries stable errorCode + safe client message)
        ├── NotFoundException          -> HTTP 404
        ├── AccessDeniedException      -> HTTP 403
        ├── ValidationException        -> HTTP 422 (field violation map)
        └── ConflictException          -> HTTP 409 (state/idempotency conflict)
  └── InfrastructureException          -> HTTP 500/503 (never leak detail to client)
```

Handle mapping at a **single** PSR-15 error middleware producing RFC 9457 `application/problem+json` responses with `trace_id`, logging `InfrastructureException` at `error`/`critical` and expected `DomainException` at `info`/`warning` (avoid alert fatigue).

---

## 7. Design Discipline & SOLID Checks

- **Constructor injection only:** Maximum ~5 dependencies per class. If a handler needs 8+ dependencies, split the use case or introduce a cohesive collaborator.
- **No static helper facades:** Static utility methods are permissible only for pure, side-effect-free transformations (e.g., `Currency::fromIso()`). Never static DB, HTTP, clock, or config access.
- **Composition over inheritance:** Avoid deep base classes (`AbstractBaseService`). Use interfaces + decorators (e.g., `CachingProductRepository` wrapping `PdoProductRepository`, `LoggingPaymentGateway` wrapping `StripePaymentGateway`).
- **Interface segregation:** Keep port interfaces focused (1–4 cohesive methods) so fakes and adapters stay minimal.
