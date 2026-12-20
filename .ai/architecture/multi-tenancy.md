# Multi-Tenancy Architecture Standard

> **Scope:** Tenant isolation models, database security (RLS), caching, storage, queues, observability, and noisy-neighbor protection for B2B SaaS, CRM, ERP, and Billing systems.  
> **Non-Negotiable Invariant:** **Zero cross-tenant data leakage** across DB reads/writes, caches, files, search indexes, background jobs, logs, and AI/RAG contexts.

---

## 1. Isolation Model Decision Matrix

| Model | Data Isolation | Cost / Ops Complexity | Best Fit | Risks |
|---|---|---|---|---|
| **Pool (Shared DB, Shared Schema + `tenant_id` + RLS)** | Logical (DB-enforced RLS + app scope) | Lowest cost, simplest migrations | Default for SaaS / SMB / mid-market (100–100k+ tenants) | Missing `tenant_id` predicate without RLS causes breach; noisy neighbors |
| **Bridge (Shared DB, Schema per Tenant)** | Medium (namespace separation) | Moderate; migrations scale poorly past ~1,000 tenants | Moderate compliance needs, <500–1,000 tenants | Connection pool bloat, migration runtime explosion |
| **Silo (Database / Cluster per Tenant)** | Physical (strongest blast-radius isolation) | Highest cost & ops automation | Enterprise / regulated (HIPAA, FinTech, data residency EU/US) | Automated fleet migration, cross-tenant ops reporting |
| **Hybrid (Pool default + Silo for Enterprise Tier)** | Tiered | Balanced | Growing B2B SaaS offering enterprise dedicated DB add-on | Must keep identical repository/migration contracts for both |

**Default:** Start with **Pool + PostgreSQL Row-Level Security (RLS)** behind a `TenantContext` abstraction that allows upgrading enterprise tenants to Silo later.

---

## 2. Defense-in-Depth Enforcement Layers

Never rely on a single developer remembering `WHERE tenant_id = ?`. Enforce isolation at **all five** layers:

### Layer 1: Trusted Tenant Resolution
Derive `tenantId` **exclusively** from verified server-side credentials:
- Verified session cookie / JWT claim (validated against active membership row — handles revoked access immediately).
- Verified API key hash mapped to a single tenant in DB.
- Validated subdomain/custom-domain lookup **cross-checked** against the authenticated user's memberships.
- **Forbidden:** Accepting `tenantId` from request body, query string, or unverified `X-Tenant-Id` header.

### Layer 2: Application & Repository Contract
Every tenant-owned repository/port method requires `tenantId: TenantId` as an explicit first parameter. Never build ambient hidden queries that omit tenant scope.

### Layer 3: Database Enforcement (PostgreSQL RLS + Composite Constraints)

```sql
-- 1. Every tenant-owned table has NOT NULL tenant_id + composite PK/UNIQUE
CREATE TABLE invoices (
    id          UUID NOT NULL,
    tenant_id   UUID NOT NULL,
    invoice_no  TEXT NOT NULL,
    status      TEXT NOT NULL,
    total_minor BIGINT NOT NULL,
    PRIMARY KEY (tenant_id, id),
    UNIQUE (tenant_id, invoice_no)
);

-- 2. Enable and FORCE Row-Level Security (even for table owner where applicable)
ALTER TABLE invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE invoices FORCE ROW LEVEL SECURITY;

CREATE POLICY tenant_isolation_policy ON invoices
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);
```

- Set `SET LOCAL app.current_tenant_id = $1;` inside **every** transaction (use `SET LOCAL`, NEVER session-level `SET`, to prevent pool leakage across requests!).
- Application DB role must NOT have `BYPASSRLS` or `SUPERUSER`.
- Fail **closed**: if `app.current_tenant_id` is unset/empty, `NULLIF(..., '')` returns `NULL` -> zero rows returned, zero rows writable.

### Layer 4: Cache, Storage, Search & Queue Namespacing

| Subsystem | Mandatory Key / Path / Envelope Format |
|---|---|
| **Redis / Cache** | `t:{tenantId}:{module}:{resource}:{key}` (flush/invalidate by tenant prefix without touching others) |
| **Object Storage (S3/R2)** | `tenants/{tenantId}/{module}/{yyyy}/{mm}/{uuid}.{ext}` (never trust user filename; pre-signed URLs scoped + short TTL) |
| **Search Index (OpenSearch/Typesense)** | Mandatory `tenant_id` filter enforced in server query builder, or index-per-tenant for silo tier |
| **Background Queues / Events** | Envelope MUST include `tenantId`; worker verifies tenant exists & is active, sets `app.current_tenant_id` before DB work |
| **AI / RAG / Vector Stores** | Mandatory metadata filter `tenant_id = $ctx.tenantId` on every retrieval query; never mix tenant embeddings |

### Layer 5: Noisy-Neighbor Protection & Quotas
- Per-tenant rate limiting (`token bucket` keyed by `tenantId` + endpoint tier), not just global IP limits.
- Per-tenant job concurrency caps (fair-share scheduling so one tenant importing 100k CSV rows never starves others).
- Query statement timeouts (`SET LOCAL statement_timeout = '5s'`) and per-tenant storage/API usage quotas.

---

## 3. Cross-Tenant Foreign Key Safety

Prevent referencing another tenant's entity by ID (e.g., attaching Tenant B's `customer_id` to Tenant A's `invoice`):
- Use **composite foreign keys** including `tenant_id`:
  `FOREIGN KEY (tenant_id, customer_id) REFERENCES customers(tenant_id, id)`
- This guarantees tenant integrity mathematically at the database layer even if application validation fails.

---

## 4. Verification Checklist (Mandatory Integration Tests)

- [ ] Negative isolation test suite runs in CI: **Tenant A attempts GET / PATCH / DELETE / export on Tenant B's resource IDs** -> must return `404` or `403` (never `200`, prefer `404` to avoid ID enumeration).
- [ ] PostgreSQL RLS tested with `app.current_tenant_id` unset -> confirms **0 rows** returned and inserts rejected.
- [ ] Connection pool reuse test verifies `SET LOCAL` does not leak Tenant A's context to Tenant B's subsequent transaction.
- [ ] Cache, S3 path, search query, and queue job payload tests assert tenant prefixing and cross-tenant rejection.
- [ ] Composite `(tenant_id, id)` unique indexes and FKs prevent cross-tenant entity linking.
- [ ] Background/super-admin impersonation requires explicit audited `SupportSession` with time-bound expiry and `impersonatedBy` audit fields.
