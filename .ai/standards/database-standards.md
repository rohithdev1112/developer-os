# Database Standards (Relational & Document)

> **Scope:** Schema design, integrity constraints, indexing, migrations, query performance, money/time storage, and operational safety for PostgreSQL (default), MySQL 8+, and MongoDB.

---

## 1. Non-Negotiable Schema Rules

1. **Enforce integrity in the database, not only in app code.** Every invariant expressible declaratively MUST be a DB constraint: `NOT NULL`, `PRIMARY KEY`, `UNIQUE`, `FOREIGN KEY`, `CHECK`.
2. **Primary Keys:** Use time-ordered **UUIDv7** (preferred for Postgres/distributed systems — great B-tree locality + non-enumerable externally) or `BIGINT GENERATED ALWAYS AS IDENTITY` internally paired with public UUIDv7. Avoid random UUIDv4 on high-write clustered tables.
3. **Tenant Scope:** Every tenant-owned table has `tenant_id NOT NULL` + composite unique/PK `(tenant_id, id)` + composite FK `(tenant_id, ref_id)` + RLS (see `.ai/architecture/multi-tenancy.md`).
4. **Timestamps:** Always `TIMESTAMPTZ` (UTC) in PostgreSQL / `DATETIME(6)` (UTC) in MySQL. Standard audit columns: `created_at`, `updated_at`, and `version INTEGER NOT NULL DEFAULT 1` on mutable aggregates.
5. **Money & Financial Values:** `BIGINT` minor units (e.g., cents/paise) + `currency CHAR(3) CHECK (currency ~ '^[A-Z]{3}$')`, OR `NUMERIC(19, 4)` for unit prices/FX rates. **Never `FLOAT`, `REAL`, or `DOUBLE PRECISION`.**
6. **Soft Deletes:** Do NOT add `deleted_at` blindly to every table. Use soft delete only for auditable business records (customers, invoices — though financial ledger rows are **append-only/reversed, never deleted!**). Pair soft deletes with partial unique indexes: `CREATE UNIQUE INDEX ... WHERE deleted_at IS NULL`.
7. **Enums vs. `CHECK` Constraints:** Prefer `TEXT NOT NULL CHECK (status IN ('draft', 'issued', 'paid', 'void'))` or lookup tables over Postgres native `ENUM` types (which are painful to rename/remove in migrations).

---

## 2. Indexing Strategy & Rules

| Predicate Pattern | Index Design |
|---|---|
| Multi-tenant filtered list | Composite B-tree leading with `tenant_id`: `(tenant_id, status, issued_at DESC, id DESC)` |
| Every Foreign Key | Explicit index on FK column(s) — Postgres does **not** auto-index FKs |
| Active/sparse subset (e.g., pending outbox) | Partial index: `WHERE published_at IS NULL` |
| Unique business key per tenant | `UNIQUE (tenant_id, invoice_number)` |
| JSONB / full-text search | `GIN` index with explicit operator class (`jsonb_path_ops` or `tsvector`) |
| Keyset/cursor pagination | Index columns must match exact `ORDER BY` direction + unique tie-breaker (`id`) |

**Anti-rules:**
- Never index low-cardinality standalone booleans (`is_active`) without making it a partial index or trailing composite column.
- Do not add speculative unused indexes — every index slows `INSERT`/`UPDATE` and bloats WAL/RAM.

---

## 3. Zero-Downtime Migrations (Expand–Contract)

Every schema migration must be **safe under rolling deployments** (old and new app versions running simultaneously) and **reversible** (explicit `down` migration or documented rollback strategy).

| Change | Unsafe (Single Deploy) | Safe (Expand–Contract) |
|---|---|---|
| Rename column | `ALTER TABLE RENAME COLUMN` | 1. Add new column. 2. Dual-write both. 3. Backfill batches. 4. Switch reads. 5. Drop old later. |
| Add `NOT NULL` column | `ADD COLUMN x TEXT NOT NULL` on huge table | 1. Add nullable. 2. Backfill in batches (1k–10k rows). 3. `ADD CHECK (x IS NOT NULL) NOT VALID` -> `VALIDATE CONSTRAINT` -> `SET NOT NULL`. |
| Add index (Postgres) | `CREATE INDEX` (blocks writes!) | `CREATE INDEX CONCURRENTLY` (outside transaction block). |
| Drop column / table | Immediate `DROP` while old code runs | 1. Remove code refs & deploy. 2. Verify zero queries. 3. Drop in subsequent deploy. |
| Large backfill | Single `UPDATE` on 10M rows | Chunked idempotent background job with throttling & sleep between batches. |

Set `SET lock_timeout = '2s';` and `SET statement_timeout = '30s';` at the top of DDL migration scripts so migrations fail fast rather than piling up behind a long transaction and taking down production traffic.

---

## 4. Query Performance & Safety Gates

- **Parameterized queries only** — zero string interpolation of values or unallowlisted identifiers.
- **No `SELECT *`** in application queries; select explicit columns to avoid over-fetching PII and breaking index-only scans.
- **No N+1 queries:** Fetch parent + child records in 1–2 batched queries (`WHERE id = ANY($1)`).
- **Mandatory `LIMIT`** on every query returning multiple rows.
- Run `EXPLAIN (ANALYZE, BUFFERS)` on every new high-frequency or complex query; verify index scans (no unexpected `Seq Scan` on large tables) and bounded buffer reads.
- **Connection pooling:** Always deploy PgBouncer / managed pooler in transaction mode for serverless or high-replica workloads (disable prepared statement caching if incompatible or configure PgBouncer protocol-level support).

---

## 5. Verification Checklist

- [ ] Every foreign key, tenant filter, and cursor `ORDER BY` has a backing index verified via `EXPLAIN (ANALYZE, BUFFERS)`.
- [ ] All money/rate columns use `BIGINT` minor units or `NUMERIC`/`DECIMAL` — zero floats.
- [ ] Multi-tenant tables enforce `tenant_id NOT NULL`, composite FKs, and RLS policies.
- [ ] Migrations are non-blocking (`CONCURRENTLY`, `NOT VALID` + `VALIDATE`, `lock_timeout = '2s'`).
- [ ] Zero destructive drops or column renames mixed into the same deploy that stops using them.
- [ ] Backfills run in throttled, resumable, idempotent batches — never inside blocking DDL migration.
- [ ] Automated backup + **tested Point-in-Time Recovery (PITR) restore drill** scheduled quarterly.
