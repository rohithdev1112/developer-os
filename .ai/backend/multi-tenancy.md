# Multi-Tenancy & Tenant Isolation Standard

> **Scope:** Defense-in-depth tenant isolation across HTTP, services, PostgreSQL (RLS), Redis, object storage, queues, search, and WebSockets.  
> **Companion Specs:** [auth.md](./auth.md) · [database-integration.md](./database-integration.md) · [caching.md](./caching.md) · [file-storage.md](./file-storage.md) · [queues.md](./queues.md)

---

## 1. Isolation Models

| Model | Isolation Strength | Operational Cost | When to Use |
|---|---|---|---|
| **Pool (Shared DB, Shared Schema + RLS)** | High (with mandatory RLS + composite FKs) | Low | Default for B2B/B2C SaaS up to thousands of tenants. |
| **Bridge (Shared DB, Schema per Tenant)** | Very High | Medium (migrations fan out) | Moderate tenant count (`< 500`) with strict separation requests. |
| **Silo (Dedicated DB / VPC per Tenant)** | Maximum | High | Regulated enterprise / HIPAA / FedRAMP / data-residency contracts. |

Regardless of model, application code **must** always resolve a trusted `tenantId` from authentication context and enforce tenant boundaries at **every** layer.

---

## 2. Trusted Tenant Resolution (Never Trust Client IDs)

1. Derive `tenantId` **exclusively** from the verified server-side session, JWT `tid` claim, verified API key record, or verified custom-domain host mapping.
2. If a user belongs to multiple workspaces and sends `X-Tenant-Id` (or path `/orgs/{orgId}/...`), **verify active membership in `tenant_memberships`** before setting tenant context — reject non-members with `404`/`403`.
3. Propagate `tenantId` via Node.js `AsyncLocalStorage` (never mutable module globals) for logging, tracing, and repository enforcement — **and** pass `tenantId` explicitly as a typed parameter in domain service signatures.

---

## 3. PostgreSQL Row-Level Security (Mandatory Defense-in-Depth)

App-level `WHERE tenant_id = $1` alone fails the first time a developer forgets a clause in a new query or join. **PostgreSQL RLS** turns a forgotten filter into zero rows instead of a cross-tenant data breach.

```sql
-- Dedicated non-superuser app role (NEVER run app as postgres or table owner without FORCE!)
CREATE ROLE app_runtime NOINHERIT LOGIN PASSWORD '...';

CREATE TABLE invoices (
  tenant_id       UUID        NOT NULL,
  id              UUID        NOT NULL,
  customer_id     UUID        NOT NULL,
  invoice_number  TEXT        NOT NULL,
  status          TEXT        NOT NULL,
  total_minor     BIGINT      NOT NULL CHECK (total_minor >= 0),
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (tenant_id, id),
  UNIQUE (tenant_id, invoice_number),
  -- Composite FK guarantees invoice.customer_id belongs to the SAME tenant!
  FOREIGN KEY (tenant_id, customer_id) REFERENCES customers (tenant_id, id)
);

ALTER TABLE invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE invoices FORCE ROW LEVEL SECURITY;

CREATE POLICY invoices_tenant_isolation ON invoices
  USING (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid)
  WITH CHECK (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);
```

### Critical RLS Operational Rules
- **Always use `SET LOCAL` (or `set_config('app.tenant_id', $1, true)`):** Transaction-scoped (`is_local = true`) ensures pooled connections (PgBouncer transaction mode) **never** bleed one tenant's context into the next request.
- **Fail closed when unset:** `NULLIF(current_setting('app.tenant_id', true), '')::uuid` returns `NULL`, and `tenant_id = NULL` evaluates to false — returning 0 rows and blocking inserts if a code path forgets to set context.
- **Composite Foreign Keys `(tenant_id, fk_id)`:** Mathematically prevents an attacker in Tenant A from attaching a record to Tenant B's `customer_id`.
- **Composite Primary Keys / Leading Indexes `(tenant_id, ...)`:** Keeps B-tree scans localized per tenant and accelerates partitioned/sharded migrations later.
- **Security Definer functions:** Audit heavily; never use `BYPASSRLS` in normal request handlers. Background cross-tenant sweepers run under a tightly scoped worker role and log every tenant transition.

```ts
import type { Pool, PoolClient } from 'pg';

export async function withTenantTransaction<T>(
  pool: Pool,
  tenantId: string,
  fn: (client: PoolClient) => Promise<T>,
): Promise<T> {
  if (!tenantId) throw new Error('tenantId is required to open a tenant transaction');
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await client.query('SELECT set_config($1, $2, true)', ['app.tenant_id', tenantId]);
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}
```

---

## 4. Every Non-DB Subsystem Must Be Tenant-Scoped

| Subsystem | Mandatory Isolation Key |
|---|---|
| **Redis Cache & Locks** | `t:{tenantId}:{domain}:{key}` — centralized key builder; reject unprefixed keys. |
| **Object Storage (S3/R2)** | `tenants/{tenantId}/{entity}/{uuid}` — never accept raw storage keys from clients; verify prefix before signing URLs. |
| **Background Queues** | Every job envelope includes mandatory `tenantId`; worker re-establishes `withTenantTransaction` before executing. |
| **Full-Text / Vector Search** | Mandatory hard filter `tenant_id = X` (or per-tenant index/namespace); never trust client filter DSL. |
| **WebSockets / SSE** | Authenticate on handshake; room name `tenant:{tenantId}:channel:{id}`; authorize every subscribe event. |
| **Rate Limits & Quotas** | Tenant-scoped buckets prevent one noisy neighbor from starving the platform. |
| **Exports & Audit Logs** | Scoped by `tenantId`; verify ownership before issuing pre-signed download links (TTL `<= 5 min`). |
| **Encryption (Enterprise)** | Optional per-tenant DEK wrapped by KMS KEK (crypto-shredding enables clean GDPR deletion). |

---

## 5. Cross-Tenant Automated Testing (CI Gate)

Maintain an automated isolation test suite creating `Tenant A` and `Tenant B` and asserting that:
1. Authenticated `Tenant A` receives `404`/`403` when reading, updating, deleting, or listing `Tenant B`'s IDs across **every** endpoint.
2. Submitting `Tenant B`'s foreign key inside `Tenant A`'s create/update payload fails cleanly (composite FK + app check).
3. Direct SQL query under `app_runtime` role without `app.tenant_id` set returns `0` rows and rejects `INSERT`.
4. Cache keys, signed storage URLs, and background job payloads never leak across tenants.

---

## 6. Operational Failure Modes

| Failure Mode | Mitigation |
|---|---|
| PgBouncer leaks tenant context between requests | Strictly use transaction-local `set_config(..., true)` inside explicit `BEGIN...COMMIT`. |
| App connects as table owner / superuser | Run runtime as `app_runtime` (non-owner, `NOBYPASSRLS`) + `FORCE ROW LEVEL SECURITY`. |
| Developer writes un-scoped raw SQL join | RLS + composite FKs block data exposure automatically. |
| Noisy neighbor saturates DB/CPU | Statement timeout (`statement_timeout = '5s'`), tenant rate limits, dedicated worker queues for enterprise whales. |
| Tenant offboarding leaves orphan data | Track all tenant-owned tables in a manifest; support export → soft-delete → hard-delete/crypto-shred pipeline with audit trail. |
