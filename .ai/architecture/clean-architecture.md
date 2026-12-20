# Clean Architecture Standard

> **Scope:** Canonical layer topology, dependency inversion rules, boundary contracts, and enforcement gates for all backend services, modular monoliths, and complex frontend/mobile modules.  
> **Applies to:** TypeScript/Node.js, PHP 8.3+, and domain-heavy client applications.  
> **Precedence:** Defers only to task overrides, project ADRs, and `.ai/security/*`.

---

## 1. Core Invariant — The Dependency Rule

Source code dependencies MUST point **strictly inward**. Inner rings must never import types, exceptions, decorators, ORM models, HTTP frameworks, or SDKs from outer rings.

```text
+-----------------------------------------------------------------------+
|  Outer: Infrastructure & Delivery (HTTP, CLI, Queue, ORM, SDKs, UI)   |
|  +-----------------------------------------------------------------+  |
|  |  Interface Adapters (Controllers, Presenters, Repo Impls, DTOs) |  |
|  |  +-----------------------------------------------------------+  |  |
|  |  |  Application (Use Cases, Commands/Queries, Ports, Policies)|  |  |
|  |  |  +-----------------------------------------------------+  |  |  |
|  |  |  |  Domain (Entities, Value Objects, Events, Errors)   |  |  |  |
|  |  |  +-----------------------------------------------------+  |  |  |
|  |  +-----------------------------------------------------------+  |  |
|  +-----------------------------------------------------------------+  |
+-----------------------------------------------------------------------+
         Dependencies point INWARD ONLY  --->  Domain has ZERO external deps
```

---

## 2. Layer Contract Matrix

| Layer | May Import | Must NEVER Import | Primary Artifacts | Transaction / I/O Ownership |
|---|---|---|---|---|
| **Domain** | Language stdlib, pure shared kernel value objects | Frameworks, ORMs, HTTP, DB drivers, `process.env`, loggers, queues, clocks | Entities, Aggregates, Value Objects, Domain Events, Domain Errors, Specification policies | None (100% pure, deterministic) |
| **Application** | Domain, Application Ports (interfaces), pure schema/result helpers | ORM entities/models, Express/Fastify/Next/Laravel HTTP objects, SQL builders, vendor SDKs | Use Cases / Command & Query Handlers, Port interfaces, Input/Output DTOs, Authorization guards | Orchestrates Unit of Work & transaction boundaries via ports |
| **Interface Adapters** | Application, Domain, framework adapters, validation libs | Direct cross-module internals (must call public module facade or port) | HTTP Controllers, GraphQL Resolvers, Queue Consumers, Repository implementations, Mappers, Presenters | Translates transport schemas <-> Application DTOs; maps Domain Errors <-> RFC 9457 |
| **Infrastructure** | Interface Adapters, Application Ports, vendor SDKs, config | Domain business branching logic (no pricing/tax/state transitions) | ORM schemas, DB pool, Redis/S3/Stripe clients, OpenTelemetry setup, DI Composition Root | Owns connection pools, retries, circuit breakers, timeouts |

---

## 3. Feature-First Module Layout

Combine Clean Architecture rings with **feature/bounded-context cohesion**. Never organize large codebases solely by technical layer (`controllers/`, `services/`, `repositories/` containing 80 unrelated domains).

```text
src/modules/invoicing/
├── domain/
│   ├── entities/invoice.entity.ts
│   ├── value-objects/invoice-number.vo.ts
│   ├── value-objects/money.vo.ts
│   ├── events/invoice-issued.event.ts
│   ├── errors/invoice.errors.ts
│   └── services/invoice-numbering.policy.ts
├── application/
│   ├── ports/
│   │   ├── invoice.repository.ts
│   │   ├── clock.port.ts
│   │   └── unit-of-work.port.ts
│   ├── commands/issue-invoice.handler.ts
│   ├── queries/get-invoice-by-id.handler.ts
│   └── dto/invoice.dto.ts
├── infrastructure/
│   ├── persistence/prisma-invoice.repository.ts
│   ├── persistence/invoice.mapper.ts
│   └── messaging/outbox-event.publisher.ts
├── presentation/
│   ├── http/invoice.controller.ts
│   ├── http/invoice.schemas.ts
│   └── http/invoice.presenter.ts
└── index.ts                      # Public module API facade & DI bindings only
```

**Cross-module rule:** External modules may import **only** from `src/modules/<module>/index.ts`. Deep imports into `domain/`, `infrastructure/`, or `persistence/` are forbidden and lint-blocked.

---

## 4. Boundary Crossing Rules

1. **DTO isolation:** Never return ORM models, raw database rows, or mutable Domain Entities across HTTP/RPC/module boundaries. Map explicitly (`toDomain()`, `toPersistence()`, `toResponseDto()`).
2. **Ports are owned by the consumer:** Define repository, mailer, clock, and gateway interfaces inside `application/ports/` using domain language (`ChargePaymentPort`), never vendor vocabulary (`StripeChargeService`).
3. **Explicit clock and ID generation:** Domain and Application code must receive `ClockPort` and `IdGeneratorPort` instead of calling `Date.now()`, `new Date()`, or `Math.random()`.
4. **Authorization at the Application boundary:** Controllers parse and validate authentication context; **Use Cases** enforce RBAC/ABAC, tenant scope, and object ownership (`ActorContext` required on every mutating or private read command/query).
5. **Composition Root only:** Instantiate concrete classes and wire dependency injection exclusively in `src/bootstrap/` or framework service providers — never via global singletons or service locators inside handlers.

### Canonical Use Case Contract (TypeScript)

```ts
export interface ActorContext {
  readonly userId: UserId;
  readonly tenantId: TenantId;
  readonly roles: ReadonlySet<string>;
  readonly permissions: ReadonlySet<string>;
  readonly requestId: string;
}

export interface CommandHandler<TCommand, TResult> {
  execute(actor: ActorContext, command: TCommand): Promise<TResult>;
}
```

### Canonical Error Flow

```text
Domain invariant violated  -> throws typed DomainError (e.g., InvoiceAlreadyIssuedError)
Application port failure   -> throws typed ApplicationError (e.g., ConflictError, ForbiddenError)
Adapter / Presentation     -> maps error code -> HTTP status + RFC 9457 Problem Details
Unknown unexpected error   -> logged structurally with requestId; returned as opaque 500
```

---

## 5. When NOT to Over-Abstract (Pragmatic Decision Matrix)

| Workload Type | Recommended Architecture | Avoid |
|---|---|---|
| Simple internal CRUD / reference lookup table | Vertical slice + thin service + repository (no empty pass-through interfaces) | 6-file boilerplate per column table |
| Multi-step business workflow, state machines, approvals | Full Clean Architecture (Domain + Application + Ports + Adapters) | Transaction script stuffed into HTTP controller |
| Financial ledger, billing, ERP inventory, multi-tenant auth | Full Clean + DDD Aggregate + explicit Unit of Work + Idempotency + Outbox | Direct ORM mutation from routes |
| High-throughput read-only reporting / analytics | Separate read query adapter (SQL views / projections) bypassing heavy aggregates | Hydrating 10,000 aggregates just to render a table |

---

## 6. Automated Enforcement Rules

Configure static boundary checks in CI so the Dependency Rule cannot drift:

- **TypeScript:** `eslint-plugin-boundaries` or `dependency-cruiser` rules forbidding:
  - `domain/**` importing from `application/**`, `infrastructure/**`, `presentation/**`, or external runtime packages.
  - `application/**` importing from `infrastructure/**`, `presentation/**`, `express`, `fastify`, `@prisma/client`, `drizzle-orm`, `mongoose`.
  - Cross-module imports bypassing `modules/<name>/index.ts`.
- **PHP:** `deptrac` or `phpstan` architecture tests with identical layer matrix (`Domain -> []`, `Application -> [Domain]`, `Infrastructure -> [Application, Domain]`).

---

## 7. Verification Checklist

- [ ] `domain/` builds and passes unit tests with zero database, network, or env vars.
- [ ] Every Use Case accepts `ActorContext` (or explicit `SystemActor` for scheduled/webhook jobs) and validates authorization + tenant scope.
- [ ] No ORM entity, HTTP `Request`/`Response`, or vendor SDK type leaks into `domain/` or `application/`.
- [ ] Cross-module dependencies route exclusively through each module's public barrel/facade or domain events.
- [ ] Error mapping produces RFC 9457 payloads with zero stack trace or SQL leakage.
- [ ] Boundary linter (`dependency-cruiser` / `eslint-plugin-boundaries` / `deptrac`) passes in CI.
