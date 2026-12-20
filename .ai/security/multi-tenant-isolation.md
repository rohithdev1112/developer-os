# Multi-Tenant Isolation Specification

> **Standards:** OWASP ASVS v4.0.3 V4.2 (Level 2), OWASP API1:2023 (BOLA), SaaS / CRM / ERP / Billing Isolation Baseline.  
> **Non-Negotiable Invariant:** Tenant A must **never** read, infer, mutate, delete, cache-hit, search, or trigger jobs against Tenant B's data — even if a single application bug omits a `WHERE` clause.

---

## 1. Threat Vectors

- **Missing `WHERE tenant_id = ?`:** One forgotten filter in a repository query dumps cross-tenant records.
- **Tenant ID spoofing:** Accepting `tenantId` from request body, query string, or untrusted header instead of the verified session/token.
- **Foreign key cross-linking:** Tenant A creates an invoice referencing Tenant B's `customer_id` or `product_id`.
- **Shared cache poisoning / collision:** Cache key `invoice:123` serves Tenant A's cached record to Tenant B.
- **Object storage / export traversal:** Presigned URL or key `uploads/${filename}` leaks another tenant's attachment.
- **Queue / worker context bleed:** Async job processes Tenant B's record using Tenant A's pooled DB connection or stale global tenant context.
- **Search / vector index leakage:** Elasticsearch, OpenSearch, or RAG embeddings omit mandatory `tenant_id` pre-filter.

---

## 2. Five-Layer Isolation Defense

| Layer | Mandatory Control |
|---|---|
| **1. Identity / Edge** | Derive `tenantId` strictly from verified server session / signed JWT `tid` claim / API key lookup (and verify active membership if user belongs to multiple tenants). |
| **2. Application / ORM** | Pass immutable `TenantContext` explicitly into every repository method; reject client-supplied `tenantId` via `.strict()`. |
| **3. Database (PostgreSQL RLS)** | Enable **Row-Level Security (`FORCE ROW LEVEL SECURITY`)** on every tenant-owned table using `SET LOCAL app.current_tenant_id` inside every transaction. App role **never** has `BYPASSRLS` or table-owner bypass. |
| **4. Composite Constraints** | Use composite foreign keys `(tenant_id, referenced_id)` so the DB **physically prevents** cross-tenant FK links! |
| **5. Async, Cache & Storage** | Namespace every Redis key (`t:{tenantId}:...`), S3/R2 path (`tenants/{tenantId}/...`), search filter, and queue payload (`{ tenantId, ... }`). |

---

## 3. Hardened PostgreSQL RLS Setup (Migration SQL)

```sql
-- Dedicated least-privilege runtime role (NO SUPERUSER, NO BYPASSRLS)
CREATE ROLE app_runtime NOINHERIT LOGIN PASSWORD '<INJECTED_VIA_VAULT>';

CREATE TABLE invoices (
  id UUID PRIMARY KEY,
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  customer_id UUID NOT NULL,
  number TEXT NOT NULL,
  total_minor BIGINT NOT NULL CHECK (total_minor >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  -- Unique composite key enables tenant-safe FK references from child tables
  UNIQUE (tenant_id, id),
  -- Physically blocks linking Tenant A invoice to Tenant B customer!
  FOREIGN KEY (tenant_id, customer_id) REFERENCES customers(tenant_id, id)
);

CREATE INDEX idx_invoices_tenant_created ON invoices (tenant_id, created_at DESC);

ALTER TABLE invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE invoices FORCE ROW LEVEL SECURITY;

-- Fail CLOSED if app.current_tenant_id is unset/null (nullif returns NULL -> matches zero rows)
CREATE POLICY invoices_tenant_isolation ON invoices
  USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
  WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

GRANT SELECT, INSERT, UPDATE, DELETE ON invoices TO app_runtime;
```

### Safe Transaction-Scoped Context (TypeScript / `pg` / Prisma)
**CRITICAL with connection pooling (PgBouncer / `pg.Pool`):** ALWAYS use **`SET LOCAL`** (second arg `true` in `set_config`) inside an explicit transaction — **NEVER** session-level `SET`, which bleeds Tenant A's ID onto the next request reusing that pooled connection!

```ts
export async function withTenantTx<T>(
  tenantId: string,
  fn: (tx: Prisma.TransactionClient) => Promise<T>,
): Promise<T> {
  if (!UUID_RE.test(tenantId)) throw new Error('Invalid tenantId');
  return prisma.$transaction(async (tx) => {
    // third arg `true` == transaction-local (cleared automatically on COMMIT/ROLLBACK)
    await tx.$executeRaw`SELECT set_config('app.current_tenant_id', ${tenantId}, true)`;
    return fn(tx);
  });
}
```

---

## 4. Cache, Storage, Queue & AI/RAG Isolation Rules

- **Redis cache keys:** Always build via central helper: `tenantKey(tenantId, 'invoice', invoiceId)` → `t:<tenantId>:invoice:<invoiceId>`. Never use bare `invoice:<id>`.
- **Object storage (S3/R2/GCS):** Key prefix must start with `tenants/${tenantId}/`. Never generate a presigned URL without first verifying DB row ownership inside `withTenantTx(tenantId, ...)`.
- **Background jobs / queues:** Every message carries `{ tenantId, actorId, requestId, payload }`. Worker wraps execution in `withTenantTx(job.tenantId, ...)` and validates referenced entities belong to `job.tenantId`.
- **Search / RAG / Vector DBs:** Enforce `tenantId` as a mandatory **pre-retrieval metadata filter** before cosine similarity ranking — never retrieve top-K across tenants and filter afterwards (leaks count & wastes recall).
- **Rate limiting & quotas:** Scope per `tenantId` so one abusive tenant cannot degrade others.

---

## 5. Multi-Tenant User Switching

When a single user belongs to multiple workspaces/tenants:
- Store active `tenantId` in the server session (or require explicit tenant route segment `/api/v1/tenants/:tenantId/...`).
- On every switch or request, verify an active `memberships(tenant_id, user_id, status='active')` row exists in the DB (not stale JWT claims alone).
- Clear all client-side React Query / Redux / SWR caches when switching tenants so stale Tenant A views never flash under Tenant B.

---

## 6. Mandatory Negative Test Cases

- [ ] Tenant A querying Tenant B's record ID via `GET/PATCH/DELETE` returns `404` and mutates zero rows.
- [ ] **RLS defense test:** Run a raw query *without* `WHERE tenant_id = ...` inside `withTenantTx(tenantA)` → returns **zero** Tenant B rows.
- [ ] **Unset-context fail-closed test:** Query `invoices` as `app_runtime` with no `app.current_tenant_id` set → returns **zero** rows (and `INSERT` fails).
- [ ] **Cross-tenant FK test:** Insert invoice with `tenant_id = A` and `customer_id = B` → PostgreSQL throws FK violation.
- [ ] **Connection-pool bleed test:** Run Tenant A tx followed immediately on the same single DB connection (`max: 1`) by Tenant B tx and unset tx → zero context bleed.
- [ ] **Cache test:** Warm cache as Tenant A, fetch same ID as Tenant B → cache miss & `404`.
- [ ] **Body spoofing test:** Send `tenantId: tenantB` in `POST` body as Tenant A → rejected (`400`).

---

## 7. Audit Verification Items

- [ ] Every tenant-owned table has `tenant_id NOT NULL`, composite `(tenant_id, id)` unique/FK keys, index starting with `tenant_id`, and `FORCE ROW LEVEL SECURITY`.
- [ ] App runtime DB role verified to have `rolbypassrls = false` and `rolsuper = false`.
- [ ] All transactions set `app.current_tenant_id` via `set_config(..., true)` (`SET LOCAL`).
- [ ] CI runs automated cross-tenant negative test suite on every PR.
