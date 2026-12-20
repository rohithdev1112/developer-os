# C4 Level 3 — Component Template

> Copy into `docs/architecture/c4-component-<container>.md` for any non-trivial API, worker, or domain module. Focus on Clean Architecture boundaries, ports/adapters, and dependency direction.

- **Container:** `[e.g., Core API Service]`
- **Module / Bounded Context:** `[e.g., Billing & Invoicing]`
- **Owner:** `[Team]`
- **Last Reviewed:** `[YYYY-MM-DD]`

---

## 1. Component Diagram (Hexagonal / Clean Architecture)

```mermaid
flowchart LR
    subgraph Inbound["Inbound Adapters (Driving)"]
        http["HTTP Controllers (OpenAPI + Zod/DTO)"]
        webhook["Webhook Handler (HMAC Verify + Dedup)"]
        cli["Queue / Cron Consumer"]
    end

    subgraph App["Application Layer (Use Cases)"]
        createInv["CreateInvoiceUseCase"]
        postPayment["RecordPaymentUseCase"]
        authz["Authorization Policy Guard"]
        tx["UnitOfWork / Transaction Boundary"]
    end

    subgraph Domain["Domain Layer (Pure, Zero Framework Imports)"]
        agg["Invoice Aggregate & Invariants"]
        vo["Money (Minor Units) / TaxLine Value Objects"]
        events["Domain Events (InvoiceIssued, PaymentPosted)"]
    end

    subgraph Outbound["Outbound Ports & Adapters (Driven)"]
        invRepo["InvoiceRepository Adapter (PostgreSQL + RLS)"]
        ledgerPort["LedgerPostingPort Adapter"]
        outbox["OutboxPublisher Adapter"]
        taxPort["TaxEnginePort Adapter (HTTP + Timeout)"]
    end

    http --> authz --> createInv
    webhook --> postPayment
    cli --> postPayment

    createInv --> tx
    postPayment --> tx
    createInv --> agg
    postPayment --> agg
    agg --> vo
    agg --> events

    createInv --> invRepo
    createInv --> taxPort
    postPayment --> ledgerPort
    tx --> outbox
```

---

## 2. Dependency Direction Rules

| Layer | May Import | Must Never Import |
|---|---|---|
| `domain/` | Standard library, shared pure value objects | Express/Fastify/Laravel, ORM models, Axios/Fetch, Redis, env config |
| `application/` | `domain/`, port interfaces | Concrete SQL/HTTP/queue implementations, request/response objects |
| `adapters/in/` | `application/`, validators (Zod / FormRequest), DTO mappers | Direct DB repositories (must call use cases) |
| `adapters/out/` | `domain/`, port interfaces, ORM/SDK clients | Inbound controllers, sibling modules' internal tables |

Enforce these boundaries mechanically using ESLint `import/no-restricted-paths`, TypeScript project references, Dependency Cruiser, or PHPStan/Deptrac.

---

## 3. Component Catalog

| Component | Responsibility | Inputs / Outputs | Side Effects | Key Invariant |
|---|---|---|---|---|
| `HTTP Controller` | Parse/validate DTO, attach `requestId` & `tenantContext`, map domain errors to RFC 9457 | HTTP Req → HTTP Res | None directly | Never passes raw `req.body` downstream |
| `Authorization Guard` | Enforce RBAC/ABAC + tenant scope + object ownership | `(principal, action, resource)` → Allow/Deny | Audit log on deny/privileged action | Fails closed on missing policy |
| `Use Case` | Orchestrate domain behavior, transaction boundary, outbox append | Typed Command → Typed Result | Calls ports within `UnitOfWork` | Idempotent for retried commands |
| `Aggregate / Entity` | Enforce business invariants & state transitions | Domain methods → State + Events | Pure (in-memory) | Cannot exist in an invalid state |
| `Repository Adapter` | Persist & hydrate aggregates, apply optimistic lock `version` | Aggregate ↔ SQL rows | DB read/write | Scoped by `tenant_id` + RLS |
| `Outbox Adapter` | Write domain event rows in same DB transaction as state | DomainEvent → `outbox_events` row | DB insert | Zero dual-write loss |

---

## 4. Error & Concurrency Contract

- **Expected domain errors:** Returned as typed `Result` / discriminated union or mapped domain exception (`ConflictError`, `InvalidStateTransitionError`, `InsufficientFundsError`) → HTTP `409` / `422` RFC 9457 payload.
- **Unexpected infrastructure errors:** Logged once at boundary with `correlationId` and redacted context → HTTP `500` generic payload with trace reference.
- **Concurrency:** State-changing aggregates include an integer `version` column (`UPDATE ... WHERE id = $1 AND tenant_id = $2 AND version = $3`). Zero rows updated raises `OptimisticLockConflictError`.
- **Idempotency:** Non-idempotent commands accept an `Idempotency-Key` stored with request hash + serialized response inside the same transaction or unique-constrained table.

---

## 5. Testing Strategy for This Container

| Test Type | Target | Dependencies |
|---|---|---|
| Unit | `domain/` aggregates, value objects, money math, policies | None (fast, deterministic) |
| Integration | `application/` + `adapters/out/` against real PostgreSQL/Redis (Testcontainers) | Real DB, mocked external HTTP |
| Contract | `adapters/in/` HTTP routes & webhook handlers against OpenAPI 3.1 schema | Supertest / Pest / Vitest |
| Negative Security | Cross-tenant IDOR, role escalation, invalid webhook HMAC, replay attacks | Real auth + RLS active |
