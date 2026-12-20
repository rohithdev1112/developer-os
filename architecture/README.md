# Architecture Blueprints & ADRs

Production-grade system design blueprints, C4 modeling templates, domain reference architectures, and Architecture Decision Records (ADRs) for the Enterprise Developer OS.

Every blueprint assumes **Clean Architecture**, **strict tenant isolation**, **security-by-default (OWASP ASVS L2)**, **observability via OpenTelemetry**, and **zero-downtime evolutionary delivery**.

---

## Navigation

### System & Style Blueprints

| Blueprint | Primary Use Case |
|---|---|
| [Modular Monolith](./modular-monolith.md) | Default starting architecture for SaaS, CRM, ERP, and billing platforms |
| [Microservices Boundaries](./microservices-boundaries.md) | Criteria and patterns for extracting services only when justified by load, isolation, or org boundaries |
| [Event-Driven Architecture](./event-driven.md) | Transactional outbox, idempotent consumers, DLQ/replay, saga choreography vs orchestration |
| [Multi-Tenant SaaS](./multi-tenant-saas.md) | Pool/bridge/silo tenancy models, PostgreSQL RLS, cache/queue/storage isolation, noisy-neighbor controls |

### Domain Reference Architectures

| Blueprint | Focus |
|---|---|
| [CRM Architecture](./crm-architecture.md) | Leads, accounts, pipelines, timeline activity streams, custom fields, omnichannel sync, RBAC/ABAC |
| [ERP Architecture](./erp-architecture.md) | Inventory ledger, procurement/O2C workflows, BOM/warehousing, approval engines, fiscal periods |
| [Billing & Double-Entry Ledger](./billing-ledger-architecture.md) | Immutable journal entries, integer minor units / `NUMERIC`, tax calculation, idempotent payments, reconciliation |
| [Offline-First Mobile](./offline-first-mobile.md) | React Native local store, mutation queue, conflict resolution, delta sync, SecureStore, background tasks |
| [3D Web Architecture](./three-d-web-architecture.md) | Next.js + React Three Fiber isolation, GLTF/KTX2 asset pipeline, WebGL fallback, memory & frame budgets |

### C4 Modeling Templates

| Template | Level | Audience |
|---|---|---|
| [C4 Level 1 — Context](./c4-context-template.md) | System Context | Product, security, executives, external integrators |
| [C4 Level 2 — Container](./c4-container-template.md) | Containers / Deployables | Engineers, SRE, platform, AppSec |
| [C4 Level 3 — Component](./c4-component-template.md) | Internals of one container | Feature teams, code reviewers |

### Architecture Decision Records (ADRs)

- [ADR Index & Governance](./adr/README.md)
- [0000 — ADR Template](./adr/0000-template.md)
- [0001 — Universal `AGENTS.md` Contract](./adr/0001-universal-agents-contract.md)
- [0002 — Security-by-Default Baseline](./adr/0002-security-by-default-baseline.md)
- [0003 — Decimal / Minor-Unit Money & Double-Entry Ledger](./adr/0003-decimal-money-and-double-entry.md)

---

## Default Architecture Selection Flow

```mermaid
flowchart TD
    A["New Product or Platform"] --> B{"Multiple independent deploy/scale/compliance domains?"}
    B -- "No (default)" --> C["Modular Monolith + Async Workers"]
    B -- "Yes (proven bottleneck)" --> D["Extract Bounded Service + Outbox/Contracts"]
    C --> E{"Multi-customer B2B?"}
    D --> E
    E -- "Yes" --> F["Apply Multi-Tenant SaaS Isolation (RLS + Scoped Keys)"]
    E -- "No" --> G["Single-Tenant Controls + Strict RBAC"]
    F --> H{"Handles money, inventory, or audit records?"}
    G --> H
    H -- "Yes" --> I["Append-Only Ledger + Idempotency + Audit Log"]
    H -- "No" --> J["Standard CRUD + Optimistic Concurrency"]
```

---

## Core Architectural Invariants

1. **Default to a modular monolith.** Do not pay distributed-systems tax (network partitions, distributed transactions, schema fan-out, tracing complexity) before module boundaries and load profiles justify extraction.
2. **Dependency rule:** Domain entities and use cases never import frameworks, HTTP libraries, ORMs, or UI packages. Adapters implement ports defined inward.
3. **Database-enforced integrity:** `NOT NULL`, `UNIQUE`, `FOREIGN KEY`, `CHECK`, and RLS policies live in the database, not solely in application validation.
4. **Explicit failure boundaries:** Every outbound call specifies timeout, retry policy (with jitter and idempotency check), circuit breaker threshold, and fallback behavior.
5. **Reversible decisions stay lightweight; irreversible decisions require an ADR.** Schema ownership, tenancy model, auth protocol, ledger semantics, and public API versioning always receive an ADR under [`./adr/`](./adr/README.md).

---

## Related Repository Standards

- [Clean Architecture](../.ai/architecture/clean-architecture.md)
- [SOLID Principles](../.ai/architecture/solid.md)
- [Ports & Adapters](../.ai/architecture/ports-and-adapters.md)
- [Security Baseline](../docs/security-baseline.md)
- [TDD Template](../docs/templates/tdd.md)
- [RFC Template](../docs/templates/rfc.md)
