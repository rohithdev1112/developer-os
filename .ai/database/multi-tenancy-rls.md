# Multi-Tenancy & PostgreSQL Row-Level Security (RLS)

> **Scope:** Database-enforced tenant isolation using PostgreSQL 16/17 RLS, composite foreign keys, PgBouncer safety, performance tuning, and operational patterns for SaaS, CRM, ERP, and billing platforms.  
> **Defense-in-Depth Principle:** Application `WHERE tenant_id = ?` is Layer 1. PostgreSQL RLS is Layer 2 — so a single forgotten `WHERE` clause in an ORM query, raw report, or engineer script **cannot** leak another tenant's data.

---

## 1. Tenancy Architecture Comparison

| Model | Isolation Strength | Operational Cost | Best Fit |
|---|---|---|---|
| **Shared DB, Shared Schema + RLS** | Strong (enforced by DB kernel) | Lowest (1 schema, 1 migration run) | Default for B2B SaaS (10–100,000+ tenants) |
| **Shared DB, Schema per Tenant** | High | High (>500 schemas bloat catalogs, slow migrations, hurts PgBouncer) | Small count (<200) of mid-market tenants with strict customization |
| **Database / Cluster per Tenant** | Maximum (physical + KMS key) | Very High | Enterprise regulated customers (HIPAA/FedRAMP/EU data residency) |
| **Hybrid (Pool + Silo)** | Tunable per tier | Moderate | Shared RLS pool for Free/Pro; dedicated cluster for Enterprise tier |

---

## 2. Canonical PostgreSQL 16/17 RLS Implementation

### Step 1: Non-Privileged Runtime Role (CRITICAL)
Superusers and roles with `BYPASSRLS` **silently ignore all RLS policies**. **Table owners also bypass RLS by default** unless `FORCE ROW LEVEL SECURITY` is set!

```sql
CREATE ROLE app_migrator NOLOGIN;                 -- Owns tables, runs DDL
CREATE ROLE app_runtime  NOLOGIN NOBYPASSRLS;     -- Application queries (NO BYPASSRLS!)
CREATE ROLE app_api_user LOGIN PASSWORD '...' IN ROLE app_runtime;
```

### Step 2: Enable & Force RLS with Fail-Closed Policy
```sql
CREATE TABLE crm.contacts (
  id         UUID        NOT NULL,
  tenant_id  UUID        NOT NULL,
  email      TEXT        NOT NULL,
  full_name  TEXT        NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT pk_contacts PRIMARY KEY (id),
  CONSTRAINT uq_contacts__tenant_id_id UNIQUE (tenant_id, id)
);

-- Index leading with tenant_id is MANDATORY for fast RLS filtering!
CREATE INDEX idx_contacts__tenant_created
  ON crm.contacts (tenant_id, created_at DESC);

-- Enable AND Force RLS (applies even to table owner!)
ALTER TABLE crm.contacts ENABLE ROW LEVEL SECURITY;
ALTER TABLE crm.contacts FORCE ROW LEVEL SECURITY;

-- Fail-CLOSED policy: returns 0 rows if app.current_tenant_id is unset or empty!
-- Wrapping current_setting() in (SELECT ...) lets PG evaluate it ONCE per query (InitPlan)!
CREATE POLICY p_contacts__tenant_isolation
  ON crm.contacts
  AS RESTRICTIVE
  FOR ALL
  TO app_runtime
  USING (
    tenant_id = (SELECT NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
  )
  WITH CHECK (
    tenant_id = (SELECT NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
  );

-- Note: A table MUST also have at least one PERMISSIVE policy for rows to be visible!
-- Combine a permissive base policy with restrictive tenant guard (prevents future additive
-- feature policies from accidentally OR-ing around tenant isolation!).
CREATE POLICY p_contacts__runtime_access
  ON crm.contacts
  AS PERMISSIVE
  FOR ALL
  TO app_runtime
  USING (true)
  WITH CHECK (true);
```

> **Why `AS RESTRICTIVE`?** Multiple `PERMISSIVE` policies are combined with **`OR`**. If a developer later adds a permissive policy like `FOR SELECT USING (is_public = true)` without repeating the `tenant_id` check, it leaks cross-tenant data! A `RESTRICTIVE` tenant policy is always combined with **`AND`**, acting as an unbreakable floor.

### Step 3: Transaction-Scoped Context (PgBouncer-Safe!)
**Always** use `SET LOCAL` (or `set_config(..., is_local => true)`) **inside an explicit transaction**. **Never** use session-level `SET`—behind PgBouncer transaction pooling, the next unrelated request inherits the previous tenant's ID!

```typescript
// Repository / middleware wrapper (PostgreSQL)
export async function withTenant<T>(
  pool: Pool,
  tenantId: string, // Validated UUID from verified server session/JWT — NEVER raw client body!
  fn: (client: PoolClient) => Promise<T>
): Promise<T> {
  if (!UUID_RE.test(tenantId)) {
    throw new Error("Invalid tenant context");
  }
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    // Parameterized set_config with is_local = true (no SQL interpolation!)
    await client.query("SELECT set_config('app.current_tenant_id', $1, true)", [tenantId]);
    const result = await fn(client);
    await client.query("COMMIT");
    return result;
  } catch (err) {
    await client.query("ROLLBACK");
    throw err;
  } finally {
    client.release();
  }
}
```

> **Important:** Note that `SET LOCAL app.current_tenant_id = $1` does NOT accept `$1` placeholders in PostgreSQL protocol; **always use `SELECT set_config('app.current_tenant_id', $1, true)`** so it stays parameterized and immune to SQL injection!

---

## 3. Performance Pitfalls & Solutions

1. **Per-Row Policy Evaluation:** Calling `current_setting(...)` directly inside `USING (...)` can run on every scanned row if the planner cannot hoist it. Wrap in a scalar subquery **`(SELECT NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)`** to force a single `InitPlan` evaluation per statement.
2. **Missing `tenant_id` Index Prefix:** Every index on an RLS-protected table should lead with `tenant_id` (unless partial/global maintenance).
3. **Cross-Tenant Joins & FK Enforcement:** Always define composite `(tenant_id, id)` unique constraints and composite FKs `FOREIGN KEY (tenant_id, customer_id) REFERENCES customers (tenant_id, id)`. FK checks bypass RLS internally, so composite FKs are the *only* guarantee that Tenant A cannot link to Tenant B's record ID.
4. **Views Bypassing RLS:** Before PG 15, views ran as owner. **Always** declare views with `WITH (security_invoker = true)`!
5. **Non-`LEAKPROOF` Functions:** PostgreSQL prevents user-defined predicates from running *before* RLS filters (to stop side-channel division-by-zero timing leaks). Prefer built-in operators and keep RLS checks on simple equality (`tenant_id = ...`).
6. **Bulk Background Jobs / System Tasks:** Use a **separate** narrowly scoped role/connection for cross-tenant cron tasks (e.g., billing scheduler that iterates tenant IDs first, then enters `withTenant(tenantId, ...)` for each tenant's work). Never grant `BYPASSRLS` to the web API role!

---

## 4. `pg_dump` & Backups with RLS

- `pg_dump` runs as superuser or with `--enable-row-security` flag depending on role. Dedicated backup roles must be explicitly verified in restore drills.
- **Warning:** Logical replication subscribers and `COPY` respect RLS differently—never run `COPY table FROM` with mismatched tenant context; Postgres rejects rows violating `WITH CHECK`.

---

## 5. Mandatory Automated RLS Verification Tests

Include in CI integration suite for every tenant-scoped table:
1. **Unset context test:** Query `SELECT * FROM <table>` with no `app.current_tenant_id` -> **must return 0 rows** (and `INSERT` must fail!).
2. **Cross-tenant read test:** Seed Tenant A & Tenant B rows; inside Tenant A context, querying Tenant B's exact `id` -> **must return 0 rows**.
3. **Cross-tenant write test:** Inside Tenant A context, `INSERT` with `tenant_id = Tenant B` -> **must throw `42501 insufficient_privilege` (RLS violation)**.
4. **Cross-tenant update/delete test:** Inside Tenant A context, `UPDATE`/`DELETE` Tenant B's `id` -> **0 rows affected**.
5. **Cross-tenant FK test:** Inside Tenant A context, insert `invoice` referencing Tenant B's `customer_id` -> **must throw `23503 foreign_key_violation`**.
6. **Catalog drift test:** Assert every table containing a `tenant_id` column has `relrowsecurity = true` AND `relforcerowsecurity = true` in `pg_class`!

```sql
-- CI Drift Gate: fails if any table with tenant_id forgot RLS or FORCE RLS
SELECT n.nspname AS schema_name, c.relname AS table_name,
       c.relrowsecurity, c.relforcerowsecurity
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid
WHERE c.relkind IN ('r', 'p')
  AND n.nspname NOT IN ('pg_catalog', 'information_schema', 'staging')
  AND a.attname = 'tenant_id'
  AND a.attnum > 0
  AND NOT a.attisdropped
  AND (NOT c.relrowsecurity OR NOT c.relforcerowsecurity);
```
