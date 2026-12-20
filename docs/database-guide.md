# Database Engineering Guide

Production database standards across **PostgreSQL 16/17** (primary relational default), **MySQL 8.x**, **MongoDB 7+**, and **Redis 7+**.

---

## 1. Engine Selection Defaults

| Workload | Recommended Engine | Notes |
|---|---|---|
| SaaS, CRM, ERP, Billing, Ledgers, Multi-Tenant | **PostgreSQL 16/17** | Strong ACID, RLS, deferred triggers, `JSONB` + GIN, `NUMERIC`, partial/expression indexes |
| Existing LAMP / Laravel ecosystem | **MySQL 8.0/8.4 (InnoDB)** | `utf8mb4_0900_ai_ci`, strict SQL mode (`STRICT_TRANS_TABLES`), transactions enforced |
| Document-native catalog / flexible event archive | **MongoDB 7+** | Enforce JSON Schema validation, explicit multi-document tx where needed, tenant-scoped indexes |
| Ephemeral cache, rate limits, locks, sessions | **Redis 7+** | Not a durable system of record; configure eviction policy (`allkeys-lru` cache vs `noeviction` queues) |

---

## 2. Schema Design Rules (PostgreSQL / MySQL)

- **Naming:** `snake_case`, plural table names (`journal_entries`), singular FKs (`account_id`), explicit constraint/index names (`fk_invoices_tenant_id`, `uq_users_tenant_email`).
- **Primary Keys:** UUIDv7 (time-ordered, B-tree friendly, safe to expose) or `BIGINT GENERATED ALWAYS AS IDENTITY` internally paired with public UUID/ULID. Avoid random UUIDv4 on ultra-high-insert write-heavy tables without awareness of B-tree page splits.
- **Timestamps:** Always `TIMESTAMPTZ` (stored in UTC) on PostgreSQL; `DATETIME(3)` UTC on MySQL. Include `created_at` and `updated_at` on mutable tables.
- **Money & Quantities:** `BIGINT` minor units + `CHAR(3)` ISO currency, or `NUMERIC(20, 4)`/`NUMERIC(20, 6)`. Never `FLOAT`/`DOUBLE`/`REAL`.
- **Constraints at the DB Layer:** `NOT NULL`, `FOREIGN KEY`, `UNIQUE`, and `CHECK` constraints (e.g., `CHECK (amount_minor > 0)`). App validation improves UX; DB constraints guarantee integrity under races and scripts.
- **Soft Deletes:** Use `deleted_at TIMESTAMPTZ NULL` selectively where audit/undo requires it; pair with **partial unique indexes** (`CREATE UNIQUE INDEX ... ON users (tenant_id, email) WHERE deleted_at IS NULL`) so deleted accounts don't permanently block re-registration.
- **Multi-Tenancy:** Every tenant-owned table includes `tenant_id NOT NULL` as the **leading column** of most composite indexes, uses composite FKs `(tenant_id, parent_id)`, and enables `FORCE ROW LEVEL SECURITY` on PostgreSQL.

---

## 3. Indexing & Query Performance

- Index **every** foreign key column (PostgreSQL does **not** auto-index FKs).
- **Composite B-tree order:** Equality columns first (`tenant_id`, `status`), range/sort columns last (`created_at DESC`, `id DESC`).
- Use **partial indexes** for hot sparse predicates (e.g., `WHERE published_at IS NULL` on `outbox_events`).
- Use **GIN** indexes for `JSONB` containment (`@>`) and full-text `tsvector` search.
- Verify critical queries with `EXPLAIN (ANALYZE, BUFFERS)` against realistic row counts—watch for `Seq Scan` on large tables, `Rows Removed by Filter`, disk sorts, and N+1 loops in ORM code.
- Set `statement_timeout` (e.g., `5s` API, `30s` worker) and `lock_timeout` (`2–5s`) so runaway queries never pile up and take down the cluster.

---

## 4. Zero-Downtime Migrations (Expand → Contract)

Never run locking or breaking schema changes in a single deploy:

1. **Expand:** Add new nullable column / new table / index (`CREATE INDEX CONCURRENTLY` outside transaction on PG; `ALGORITHM=INPLACE, LOCK=NONE` on MySQL). Deploy code that dual-writes or handles both shapes.
2. **Backfill:** Populate existing rows in throttled batches (e.g., `1,000–5,000` rows with sleep/lag check) so replication lag and autovacuum stay healthy.
3. **Switch Reads & Validate:** Deploy read switch; add `NOT NULL` / `CHECK` constraint using `NOT VALID` + `VALIDATE CONSTRAINT` (avoids heavy `ACCESS EXCLUSIVE` lock on PG).
4. **Contract (Next Release):** Remove dual-write code, verify zero queries reference legacy column, then drop it.

See [Database Migration Checklist](../checklists/database-migration.md) and [Migration Plan Template](./templates/migration-plan.md).

---

## 5. Connection Pooling & Roles

- Use **PgBouncer** (transaction pooling mode) between horizontally scaled Node/PHP pods and PostgreSQL. Avoid session-level state (`SET`, temp tables, session advisory locks) under transaction pooling; use `SET LOCAL` inside explicit transactions.
- Separate database roles:
  - `app_migrator` — schema DDL owner (CI/deploy job only).
  - `app_rw` — least-privilege DML (`SELECT, INSERT, UPDATE, DELETE` — **revoke `UPDATE/DELETE`** on ledger/audit tables), no `SUPERUSER`, no `BYPASSRLS`.
  - `app_ro` — read-only replica role for BI/analytics/MCP inspection.

---

## 6. MongoDB 7+ Hardening

- Define collection `$jsonSchema` validators for required fields and types.
- Always include `tenantId` in compound index prefixes and **every** query filter via repository wrappers.
- Strip/reject keys starting with `$` or containing `.` from untrusted inputs (prevent NoSQL operator injection).
- Never pass unvalidated `req.body` or `req.query` directly into `.find()`, `.updateOne()`, or `.aggregate()`.

---

## 7. Backups, PITR & Disaster Recovery

- Continuous WAL archiving / PITR + automated daily encrypted snapshots stored in a separate account/region with immutable retention (object lock).
- Quarterly automated restore drills to an isolated environment verifying **actual RPO/RTO** and row/ledger checksums. An untested backup is not a backup.

See [PostgreSQL Standards](../.ai/database/postgresql.md), [MySQL Standards](../.ai/database/mysql.md), [MongoDB Standards](../.ai/database/mongodb.md), and [Disaster Recovery Checklist](../checklists/disaster-recovery.md).
