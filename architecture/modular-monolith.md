# Modular Monolith Architecture

The **default enterprise architecture** for greenfield SaaS, CRM, ERP, and billing platforms. Delivers strong domain boundaries and independent team ownership inside a single deployable unit—preserving ACID transactions, simple debugging, and low operational overhead—while keeping future service extraction cheap.

---

## 1. System Topology

```mermaid
flowchart TB
    client["Web / Mobile / Partner Clients"] --> edge["Reverse Proxy / WAF"]
    edge --> host["Monolith Runtime (API + Optional Worker Entrypoint)"]

    subgraph host["Single Deployable Repository & Artifact"]
        direction LR
        subgraph iam["Module: IAM & Tenancy"]
            iamApi["Public Facade"]
            iamCore["Domain + Use Cases"]
        end
        subgraph crm["Module: CRM"]
            crmApi["Public Facade"]
            crmCore["Domain + Use Cases"]
        end
        subgraph billing["Module: Billing & Ledger"]
            bilApi["Public Facade"]
            bilCore["Domain + Use Cases"]
        end
        bus["In-Process Event Bus + Outbox Relay"]
    end

    db[("PostgreSQL (Schema per Module: iam, crm, billing, shared)")]
    redis[("Redis (Prefixed Keys)")]

    iamCore --> db
    crmCore --> db
    bilCore --> db
    bus --> db
    host --> redis
    crmApi -. "Facade / Event Only" .-> bilApi
```

---

## 2. Module Folder Layout (Node/TS & PHP Equivalent)

```text
src/
├── shared/                     # Truly generic kernel: Money, Result, Clock, Logger, TenantContext
├── modules/
│   ├── iam/
│   │   ├── index.ts            # ONLY public API exported to other modules
│   │   ├── domain/             # Entities, value objects, domain events, errors
│   │   ├── application/        # Use cases, commands, queries, port interfaces
│   │   ├── infrastructure/     # Repositories, external adapters, migrations
│   │   ├── http/               # Route registration, controllers, Zod schemas
│   │   └── tests/              # Unit, integration, contract tests
│   ├── crm/
│   │   └── ...
│   └── billing/
│       └── ...
└── app/                        # Composition root: DI container, HTTP server, graceful shutdown
```

For PHP/Laravel projects, mirror the exact structure under `app/Modules/{ModuleName}/` with `Contracts/` as the public facade and enforce boundaries via Deptrac.

---

## 3. Five Hard Boundary Rules

1. **Public Facade Only:** Module A may import **only** `modules/b/index.ts` (or `Contracts/` interfaces + DTOs). Direct imports into another module's `domain/`, `application/`, or `infrastructure/` fail CI.
2. **Schema Ownership (No Cross-Module Joins in Write Path):** Each module owns its database schema (`iam.*`, `crm.*`, `billing.*`). No module executes `INSERT`/`UPDATE`/`DELETE` on another module's tables. Cross-module read models use explicit view contracts or projected read tables.
3. **No Shared Mutable ORM Models:** Pass immutable DTOs/primitives or IDs across module boundaries—never active-record/Eloquent/Mongoose entity instances that trigger hidden lazy queries.
4. **Decoupled Side Effects via Domain Events / Outbox:** Synchronous calls across modules are reserved for immediate queries or strict invariants requiring the same DB transaction. Downstream reactions (email, analytics, webhook dispatch, audit sync) go through the transactional outbox.
5. **Module-Scoped Configuration & Feature Flags:** Each module validates its own env subset at boot; missing required config fails startup fast.

---

## 4. Database Strategy

- **Single PostgreSQL cluster, separate schemas per module.**
- **Foreign keys:** Avoid cross-schema hard FKs if you plan to split physically soon; otherwise enforce FKs inside the schema and validate cross-module references via application contracts + periodic reconciliation jobs. (For strict financial/multi-tenant integrity such as `tenant_id`, keeping a DB FK to `iam.tenants(id)` is preferred while inside the monolith.)
- **Migrations:** Versioned sequentially per module or unified linear migration runner with module prefixes (`20260401_billing_create_ledger_entries.sql`).

---

## 5. Transaction & Runtime Separation

- **Same binary, separate process roles:** Run `web/api` pods and `worker` pods from the same immutable container image using different entrypoint flags (`--role=api`, `--role=worker`, `--role=scheduler`). Long-running imports, PDF rendering, and webhook retries never compete with HTTP latency pools.
- **Connection pool isolation:** Give API and worker processes distinct PgBouncer pools and statement timeouts (e.g. API `5 s`, worker `30 s`).

---

## 6. Automated Boundary Enforcement

| Ecosystem | Tool | Rule |
|---|---|---|
| TypeScript / Node | `dependency-cruiser` or ESLint `boundaries` | Forbid imports matching `modules/*/!(index).*` from sibling modules |
| PHP 8.3 / Laravel | `deptrac` | Each module layer only depends on `SharedKernel` and explicit `*Contracts` layers |
| SQL | Separate DB roles or CI SQL linter | Flag cross-schema DML outside owning module migrations |

---

## 7. Graduation Triggers (When to Extract a Module)

Extract a module into a standalone service **only** when at least one trigger is empirically proven:
- Dramatically different compute/GPU/runtime profile (e.g., video transcoding, ML inference, headless PDF Chromium fleet).
- Strict compliance/blast-radius isolation (e.g., PCI cardholder vault, KMS signing enclave).
- Sustained independent scaling bottleneck after profiling, indexing, caching, and worker separation are exhausted.
- Multiple autonomous teams (> 15–20 engineers per module) blocked by shared deployment queues.

See [Microservices Boundaries](./microservices-boundaries.md) before extracting.
