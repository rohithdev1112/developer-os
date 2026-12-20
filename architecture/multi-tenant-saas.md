# Multi-Tenant SaaS Architecture

Defense-in-depth blueprint for B2B multi-tenant platforms (CRM, ERP, billing, analytics). Guarantees **zero cross-tenant data leakage** across database queries, caches, queues, object storage, search indexes, and logs.

---

## 1. Tenancy Isolation Models

| Model | Storage Layout | Best For | Trade-Offs |
|---|---|---|---|
| **Pool (Shared DB + RLS)** | Single DB, `tenant_id` column + PostgreSQL Row-Level Security | High-density SaaS (100–100k+ tenants), cost efficiency | Requires strict RLS + GUC discipline + noisy-neighbor throttling |
| **Bridge (Schema per Tenant)** | Single cluster, separate PG schema per tenant | Mid-market (< 500 tenants) needing logical separation | Migration fan-out and catalog bloat past ~1,000 schemas |
| **Silo (DB / Cluster per Tenant)** | Dedicated DB & encryption key per tenant | Enterprise / regulated (HIPAA, sovereign data residency, banks) | Highest cost and ops overhead; easiest compliance audit & deletion |

**Recommended Default:** Start with **Pool + mandatory PostgreSQL RLS**, architected behind a `TenantConnectionProvider` port so enterprise tiers can route seamlessly to **Silo** databases via tenant metadata lookup.

---

## 2. Request-to-Data Isolation Flow

```mermaid
flowchart LR
    req["Incoming Request (Cookie / JWT)"] --> auth["Verify Auth Signature & Session"]
    auth --> resolve["Resolve Tenant Membership (Server-Side Only)"]
    resolve --> guard{"Active Membership + RBAC/ABAC Allow?"}
    guard -- "No" --> deny["403 Forbidden + Audit Event"]
    guard -- "Yes" --> ctx["Bind Immutable TenantContext (AsyncLocalStorage)"]
    ctx --> db["DB Tx: SET LOCAL app.tenant_id = :tid"]
    ctx --> cache["Redis Key: t:{tid}:{module}:{key}"]
    ctx --> store["Object Path: tenants/{tid}/{resource}/{uuid}"]
    ctx --> q["Job Payload: { tenantId, actorId, correlationId }"]
    db --> rls["PostgreSQL RLS Policy Enforced"]
```

> **Cardinal Rule:** Never trust `tenantId` from request body, query params, URL slugs, or client headers alone. Always derive or verify the caller's **membership** server-side against the authenticated principal.

---

## 3. PostgreSQL Row-Level Security (RLS) Standard

```sql
-- Dedicated non-superuser runtime role (superusers and BYPASSRLS skip policies!)
CREATE TABLE crm.accounts (
    id          UUID PRIMARY KEY,
    tenant_id   UUID NOT NULL REFERENCES iam.tenants(id),
    name        TEXT NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, id)  -- enables composite FKs that prevent cross-tenant linking
);

ALTER TABLE crm.accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE crm.accounts FORCE ROW LEVEL SECURITY;

CREATE POLICY accounts_tenant_isolation ON crm.accounts
    USING (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);
```

### Mandatory RLS Rules
1. Use `SET LOCAL app.tenant_id = '...'` inside an explicit transaction (`BEGIN ... COMMIT`)—never session-level `SET`, which leaks across PgBouncer transaction-pooled connections!
2. Use `NULLIF(current_setting('app.tenant_id', true), '')::uuid` so a missing tenant context evaluates to `NULL` and **fails closed** (returns zero rows / rejects writes).
3. Use **composite foreign keys** `(tenant_id, account_id) REFERENCES crm.accounts(tenant_id, id)` so child records can never reference another tenant's parent UUID even if app code bugs out.
4. Application runtime role must **never** own tables, hold `SUPERUSER`, or hold `BYPASSRLS`.

---

## 4. Isolation Beyond SQL

| Layer | Mandatory Isolation Control | Common Leak Bug |
|---|---|---|
| **Redis / Cache** | Prefix every key with `t:{tenantId}:` via wrapper helper | Unscoped cache key `dashboard:stats` serving Tenant A's KPIs to Tenant B |
| **Object Storage (S3/R2)** | Prefix `tenants/{tenantId}/...`, validate ownership before signing short-lived URLs (`<= 5 min`) | Guessable sequential file URLs or public bucket ACLs |
| **Background Jobs / Cron** | Carry `tenantId` in job envelope; fan out one job per tenant instead of giant unscoped loops | Global job keeps Tenant A's `AsyncLocalStorage` context when processing Tenant B |
| **Search (ES / Meilisearch)** | Mandatory tenant filter injected by search repository (never optional) | User-editable query filter removes `tenant_id` clause |
| **Rate Limiting & Quotas** | Partition buckets per `(tenantId, routeClass)` and per `(ip)` | One runaway tenant exhausts global worker pool or PSP quota |
| **Support / Admin Access** | Explicit JIT elevation, reason ticket ID, time-boxed token, immutable audit log | Shared "god admin" account with unscoped queries |
| **AI / RAG / Vector Stores** | Namespace collections or enforce metadata filter `{ tenant_id }` at retrieval layer | Embeddings leaked across tenants in semantic search |

---

## 5. Tenant Lifecycle & Noisy-Neighbor Controls

- **Provisioning:** Idempotent onboarding workflow creating tenant row, default roles, chart of accounts (if billing/ERP), and plan quota record inside one transaction.
- **Offboarding / GDPR Erasure:** Export archive → grace period → cryptographic key shredding (silo) or batched tenant-scoped deletion + backup expiry documentation; retain legally mandated financial ledger records pseudonymized where law requires.
- **Noisy-Neighbor Protection:** Per-tenant queue fairness (round-robin or weighted fair queues), query `statement_timeout`, export concurrency cap, and API burst quotas tied to tier.

---

## 6. Verification Requirement

Every multi-tenant PR adding a table, endpoint, cache key, or job must include an automated **cross-tenant negative test**: authenticate as Tenant A, target Tenant B's real resource ID, and assert `403`/`404` and zero side effects.

See [Multi-Tenant Isolation Security](../.ai/security/multi-tenant-isolation.md) and [PostgreSQL RLS](../.ai/database/multi-tenancy-rls.md).
