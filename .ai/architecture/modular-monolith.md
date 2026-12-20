# Modular Monolith Architecture Standard

> **Scope:** Default architecture for greenfield SaaS, CRM, ERP, billing, and B2B platforms.  
> **Principle:** Enforce **microservice-grade logical boundaries** inside a single deployable artifact until independent scaling, team autonomy, or compliance isolation empirically justifies network splits.

---

## 1. Topology & Module Boundaries

```text
apps/api/src/
├── bootstrap/                 # Composition root, DI container, HTTP server, telemetry
├── shared/                    # Shared Kernel ONLY (Money, TenantId, Result, ClockPort, errors)
│   └── ...                    # NO business entities, NO feature DTOs
└── modules/
    ├── identity/              # Bounded context: users, sessions, RBAC, tenants
    │   ├── index.ts           # PUBLIC CONTRACT ONLY (facade, query/command tokens, event types)
    │   └── internal/          # domain/, application/, infrastructure/, presentation/
    ├── crm/
    │   ├── index.ts
    │   └── internal/
    ├── billing/
    │   ├── index.ts
    │   └── internal/
    └── notifications/
        ├── index.ts
        └── internal/
```

---

## 2. Hard Isolation Rules (Non-Negotiable)

| Boundary | Rule | Enforcement |
|---|---|---|
| **Code imports** | Module A may import **only** `modules/B/index.ts` (public facade & event contracts). Zero deep imports into `modules/B/internal/**`. | `dependency-cruiser` / `eslint-plugin-boundaries` / `deptrac` |
| **Database schemas** | Each module owns its tables (dedicated Postgres schema e.g. `billing.*`, `crm.*` or strict table prefix `billing_*`). | No cross-module `JOIN` on write paths; CI SQL lint / separate DB roles in strict deployments |
| **Cross-module foreign keys** | Avoid hard FK constraints across independently extractable bounded contexts; store immutable ID references and enforce consistency via events/contracts. | Schema review gate (exceptions allowed for `tenant_id` in same cluster with ADR) |
| **Transactions** | One module commits its own transaction + outbox rows. Cross-module workflows coordinate via **domain events** (eventual consistency) or an explicit orchestration facade. | Code review + unit-of-work scoping |
| **Circular dependencies** | `A -> B -> A` is strictly forbidden. Break cycles with Domain Events or extract a minimal contract into the upstream/orchestrating module. | `madge --circular` / `dependency-cruiser` CI error |
| **Shared Kernel hygiene** | `shared/` holds only stable primitives (`Money`, `TenantId`, pagination types, `DomainError`). Never dump `utils.ts` or cross-feature models into `shared/`. | PR review + LOC budget |

---

## 3. Inter-Module Communication Matrix

| Pattern | Coupling | Consistency | Use When |
|---|---|---|---|
| **Synchronous Public Facade Call** (`billingFacade.getSubscriptionStatus(tenantId)`) | Tight (compile-time) | Strong (immediate) | Required synchronous read/validation before completing a command (e.g., quota check) |
| **In-Process Outbox + Async Domain Event** (`crm.deal.won` -> `billing` creates draft invoice) | Loose | Eventual | Side effects across contexts; independent retry/DLQ needed |
| **Read Projection Table** (subscriber maintains local `crm_customer_snapshots` inside `billing`) | Very loose | Eventual | High-volume listing/reporting requiring local joins without querying owning module synchronously |

**Forbidden:** Module A directly querying Module B's internal ORM repository or mutating Module B's tables in SQL.

---

## 4. Microservice Extraction Readiness Gate

Before splitting any module out of the modular monolith into a standalone service, **ALL** must be verified:
1. Measured bottleneck: independent scaling, deployment velocity conflict across >3 squads, runtime/language requirement, or regulatory boundary (e.g., PCI CDE isolation).
2. Zero deep code imports or direct cross-module table reads remain.
3. Public facade API is already serializable (plain DTOs, no live entity/DB references, explicit error contracts).
4. Cross-module mutations already flow through versioned outbox events with idempotent consumers.
5. Distributed tracing (OpenTelemetry), SLO alerting, and contract tests are already active in production.

---

## 5. Verification Checklist

- [ ] CI fails on any import into another module's `internal/` directory or any circular module dependency.
- [ ] Every module declares ownership of its DB schema/tables and exposes a minimal `index.ts` public API.
- [ ] Zero cross-module write transactions or direct SQL mutations against foreign-owned tables.
- [ ] `shared/` contains only stable technical/kernel primitives — zero feature-specific business logic.
- [ ] Async cross-module flows use versioned events persisted via Transactional Outbox.
