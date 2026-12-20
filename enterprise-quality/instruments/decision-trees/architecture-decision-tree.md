# Architecture Decision Tree

> **Authority:** Inherits [../../../AGENTS.md](../../../AGENTS.md), [../../../.ai/architecture/clean-architecture.md](../../../.ai/architecture/clean-architecture.md), and [../../../.ai/memory/architecture-decisions.md](../../../.ai/memory/architecture-decisions.md).  
> **Mandate:** Record every irreversible or cross-cutting selection as an ADR using [../../../automation/github/issue-templates/adr-proposal.yml](../../../automation/github/issue-templates/adr-proposal.yml) or [../../../.ai/memory/templates/adr-memory-template.md](../../../.ai/memory/templates/adr-memory-template.md).

---

## 1. Master Architecture Flow

```mermaid
flowchart TD
    Start["New System / Major Capability"] --> D1{"Independent scaling, separate failure blast radius, AND >= 3 autonomous teams?"}
    D1 -- "No" --> MM["Modular Monolith (Default)"]
    D1 -- "Yes" --> MS["Microservices (Strict Contract + Mesh)"]

    MM --> D2{"Data model relational, transactional, or financial/ledger?"}
    MS --> D2
    D2 -- "Yes" --> SQL["SQL: PostgreSQL (Default) / MySQL"]
    D2 -- "No" --> D2b{"Schema-less high-ingest documents with no cross-entity joins/ACID?"}
    D2b -- "Yes" --> NoSQL["NoSQL: MongoDB (+ Redis cache if hot)"]
    D2b -- "No" --> SQL

    SQL --> D3{"Multi-tenant B2B system?"}
    NoSQL --> D3
    D3 -- "No" --> Single["Single-Tenant Schema"]
    D3 -- "Yes" --> D3b{"Enterprise compliance/residency or noisy-neighbor SLA isolation?"}
    D3b -- "No" --> Pool["Pool Model (Shared DB + tenant_id + RLS)"]
    D3b -- "Mixed" --> Bridge["Bridge Model (Shared Cluster + Schema/DB per Enterprise Tier)"]
    D3b -- "Strict Regulatory / Dedicated" --> Silo["Silo Model (Dedicated DB/Infra per Tenant)"]

    Pool --> D4{"Cross-service or > 200ms side effect / non-atomic external call?"}
    Bridge --> D4
    Silo --> D4
    Single --> D4
    D4 -- "No" --> Sync["Synchronous Request/Response (Bounded Timeout)"]
    D4 -- "Yes" --> Outbox["Transactional Outbox + Idempotent Queue Worker"]

    Sync --> D5{"Web UI Surface (Next.js)?"}
    Outbox --> D5
    D5 -- "Data read, SEO, or secret-bearing fetch" --> RSC["React Server Components (Default)"]
    D5 -- "Interactive state, forms, canvas, realtime" --> Client["Client Component Leaf ('use client')"]

    RSC --> D6{"Mobile App Required?"}
    Client --> D6
    D6 -- "Standard JS/native APIs, rapid OTA & EAS" --> Expo["Expo (Managed / Prebuild + CNG)"]
    D6 -- "Custom legacy native SDK, proprietary Gradle/Xcode control" --> RNCLI["React Native CLI"]
```

---

## 2. Decision Criteria Matrices

### 2.1 Modular Monolith vs Microservices

| Criterion | Modular Monolith (Default) | Microservices |
|---|---|---|
| Team topology | 1–2 teams or single product unit | `>= 3` autonomous teams owning distinct bounded contexts |
| Deployment coupling | Single versioned artifact; fast local refactor | Independent release cadence with backward-compatible contracts |
| Consistency needs | Frequent cross-module ACID transactions | Eventual consistency acceptable; sagas/compensation funded |
| Operational maturity | Standard CI/CD, single DB ops | Tracing, contract testing, service discovery, on-call ownership ready |
| **Mandatory Guardrail** | Enforce module boundaries; zero cross-module internal table writes | Zero shared mutable databases; versioned APIs + idempotent events |
| **Reference** | [modular-monolith.md](../../../.ai/architecture/modular-monolith.md) | [ddd-tactical.md](../../../.ai/architecture/ddd-tactical.md) · [cqrs.md](../../../.ai/architecture/cqrs.md) |

### 2.2 SQL vs NoSQL

| Criterion | SQL — PostgreSQL / MySQL | NoSQL — MongoDB |
|---|---|---|
| Primary workload | Relational integrity, joins, ERP/CRM/Billing, multi-step ACID | High-write document aggregates, polymorphic catalogs, event snapshots |
| Financial / ledger | **Mandatory** (`NUMERIC`/`DECIMAL`, double-entry constraints) | **Prohibited** as system of record for money/ledger |
| Tenant isolation | Row-Level Security (`RLS`) + composite tenant-leading indexes | Mandatory `tenantId` predicate + repository-level enforcement |
| Query flexibility | Ad-hoc reporting, aggregations, strict `CHECK`/`FK` constraints | Predictable key/document access patterns; bounded document size |
| **Reference** | [postgresql.md](../../../stack-standards/database/postgresql.md) · [mysql.md](../../../stack-standards/database/mysql.md) · [transactions.md](../../../.ai/database/transactions.md) | [mongodb.md](../../../.ai/database/mongodb.md) · [nosql-injection.md](../../../.ai/security/nosql-injection.md) |

### 2.3 Expo vs React Native CLI

| Criterion | Expo (Default) | React Native CLI |
|---|---|---|
| Native customization | Covered by Expo SDK, config plugins, or CNG/prebuild | Unsupported custom native build steps, proprietary vendor SDKs, bespoke Gradle/Xcode |
| Build & release pipeline | EAS Build / Submit + controlled OTA updates | Custom Fastlane/Xcode/Gradle CI runners with native signing management |
| Upgrade velocity | Predictable SDK alignment and dependency checks | Manual native diffing per React Native version bump |
| Security baseline | `SecureStore`, certificate pinning as required, strict deep links | `Keychain`/`Keystore`, ProGuard/R8, native secret isolation |
| **Reference** | [expo.md](../../../stack-standards/mobile/expo.md) · [react-native-expo/blueprint.md](../../../project-templates/react-native-expo/blueprint.md) | [react-native-cli.md](../../../stack-standards/mobile/react-native-cli.md) · [react-native-cli/blueprint.md](../../../project-templates/react-native-cli/blueprint.md) |

### 2.4 React Server Components (RSC) vs Client Components

| Criterion | RSC (Default) | Client Component (`'use client'`) |
|---|---|---|
| Data fetching / secrets | Direct server reads, DB/internal API access, zero client secret leak | Public/proxied APIs only via typed fetch/query layer |
| Bundle impact | Zero client JS shipped for server-rendered subtrees | Contributes to hydration cost and Core Web Vitals (INP/LCP) |
| Interactivity | Static/streaming markup, server actions with authz + Zod | Local UI state, forms, drag/drop, animations, WebGL/3D canvas |
| Placement rule | Keep page/layout shells and heavy formatting on server | Push `'use client'` down to smallest interactive leaf |
| **Reference** | [nextjs.md](../../../stack-standards/frontend/nextjs.md) · [nextjs-standards.md](../../../.ai/frontend/nextjs-standards.md) | [react.md](../../../stack-standards/frontend/react.md) · [web-vitals.md](../../../.ai/performance/web-vitals.md) |

### 2.5 Synchronous Request vs Transactional Outbox / Queue

| Criterion | Synchronous (REST / RPC) | Transactional Outbox + Async Queue |
|---|---|---|
| User expectation | Caller requires immediate authoritative result | Eventual completion acceptable (email, webhook, PDF, sync, ledger fan-out) |
| External failure risk | Low; strict timeout (`<= 2–5s`) and circuit breaker | Moderate/high; retries with exponential backoff + DLQ required |
| Atomicity | Single DB transaction | Domain write + outbox row committed atomically in same DB transaction |
| Duplicate safety | Idempotency key on non-idempotent POST | Mandatory idempotent consumer + deduplication key |
| **Reference** | [api-design.md](../../../.ai/backend/api-design.md) · [idempotency.md](../../../.ai/backend/idempotency.md) | [queues.md](../../../.ai/backend/queues.md) · [background-jobs.md](../../../.ai/backend/background-jobs.md) · [webhooks.md](../../../.ai/backend/webhooks.md) |

### 2.6 Multi-Tenancy: Pool vs Bridge vs Silo

| Model | Storage Topology | Best Fit | Isolation Controls | Trade-Offs |
|---|---|---|---|---|
| **Pool** | Shared DB, shared schema, `tenant_id` on every table | High-volume self-serve SaaS, cost-sensitive tiers | PostgreSQL RLS, composite `(tenant_id, id)` keys, tenant-scoped cache/storage/queue prefixes, negative cross-tenant tests | Lowest infra cost; highest blast radius if scoping bug slips through |
| **Bridge** | Shared cluster/app, dedicated schema or DB per tenant | Mid-market B2B, enterprise tier add-on, per-tenant backup/restore | Separate DB roles/credentials per schema or DB, automated migration fan-out | Balanced cost vs blast radius; migration orchestration complexity |
| **Silo** | Dedicated DB (+ optional dedicated compute/VPC/KMS key) | Regulated finance/healthcare, data residency contracts, heavy enterprise | Isolated encryption keys, private networking, independent maintenance windows | Highest isolation & SLA predictability; highest unit cost & ops overhead |
| **Reference** | [multi-tenancy.md](../../../.ai/architecture/multi-tenancy.md) · [multi-tenancy-rls.md](../../../.ai/database/multi-tenancy-rls.md) | [saas.md](../../../stack-standards/domains/saas.md) · [multi-tenant-isolation.md](../../../.ai/security/multi-tenant-isolation.md) | [enterprise-saas.md](../../../.ai/contexts/enterprise-saas.md) | [saas/blueprint.md](../../../project-templates/saas/blueprint.md) |

---

## 3. Reversal & Escalation Triggers

Re-open an existing architectural decision when **any** threshold persists for `>= 2` consecutive quarters or triggers a SEV1/SEV2:

- Pool noisy-neighbor query degradation violates p95 SLO despite indexing/caching -> evaluate Bridge/Silo migration for top tenants.
- Modular monolith deploy queue contention blocks `>= 3` teams daily -> evaluate extracting single bounded context.
- Synchronous downstream call drives `> 20%` of error budget burn -> refactor to Outbox + Queue + fallback state.
- Expo CNG/config plugins fail to support a mandatory vendor native SDK -> record ADR before ejecting/moving to RN CLI.

**Related Instruments:** [../review-matrices/pr-risk-review-matrix.md](../review-matrices/pr-risk-review-matrix.md) · [../review-matrices/domain-compliance-matrix.md](../review-matrices/domain-compliance-matrix.md) · [../../../.ai/prompts/architecture-review.md](../../../.ai/prompts/architecture-review.md)
