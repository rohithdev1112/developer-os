# Rule: Database & Persistence Standards

> **Scope:** PostgreSQL 16/17 (default for SaaS/CRM/ERP/Billing), MySQL 8.x, MongoDB 7+, Redis 7+.  
> **Companion:** [../database/schema-design.md](../database/schema-design.md), [../database/migrations.md](../database/migrations.md), [../stack/postgresql.md](../stack/postgresql.md), [security.md](./security.md).

---

## 1. Integrity & Multi-Tenancy (`MUST`)

- **Enforce invariants at the database layer:** `NOT NULL`, `UNIQUE`, `FOREIGN KEY`, and `CHECK` constraints are mandatory — application checks alone lose to concurrency races.
- **Composite tenant-scoped keys/indexes:** Every tenant-owned table includes `tenant_id NOT NULL`. Lead composite indexes with `(tenant_id, ...)` when queries filter by tenant. Enable PostgreSQL Row-Level Security (RLS) as defense-in-depth where applicable.
- **Financial & ledger integrity:**
  - Store currency as `BIGINT` minor units or `NUMERIC(19,4)` — **never** `FLOAT` / `DOUBLE PRECISION` / `REAL`.
  - Posted ledger/journal entries and audit logs are **append-only / immutable**. Corrections use compensating reversal entries.
  - Enforce balanced double-entry postings (`SUM(debits) = SUM(credits)`) inside one ACID transaction.
- **Explicit timestamps & IDs:** Use `TIMESTAMPTZ` (UTC) for PostgreSQL, `DATETIME(6)` (UTC) for MySQL. Prefer UUIDv7 (time-ordered, B-tree friendly) or `BIGINT GENERATED ALWAYS AS IDENTITY` (never expose sequential IDs directly if enumeration leaks business volume).
- **Soft deletes:** Use `deleted_at TIMESTAMPTZ NULL` only where retention/undo requires it; pair with partial unique indexes (`WHERE deleted_at IS NULL`) so deleted emails/SKUs can be re-created cleanly.

---

## 2. Query & Transaction Discipline

### DO (`MUST`)
- **Explicit column selection:** Always list required columns; avoid `SELECT *` in production code.
- **Parameterized queries only:** Zero string interpolation into SQL or dynamic Mongo operators from input.
- **Eliminate N+1 queries:** Use joins, `WHERE id = ANY($1)`, DataLoader, or eager loading (`with(...)` in Laravel / `include` carefully).
- **Short transactions:** Never call external HTTP APIs, send emails, upload files, or sleep while holding a DB transaction/row lock. Publish events via the **transactional outbox** pattern instead.
- **Prevent lost updates / race conditions:** Use atomic `UPDATE ... SET stock = stock - $1 WHERE id = $2 AND tenant_id = $3 AND stock >= $1`, `SELECT ... FOR UPDATE` (ordered by ID to avoid deadlocks), or optimistic `version` columns.
- **Index every FK and high-cardinality predicate:** Check `EXPLAIN (ANALYZE, BUFFERS)` for critical list, search, and reporting queries.

### DON'T (`MUST NOT`)
- Never use `READ UNCOMMITTED` or drop durability settings for financial/order writes.
- Never run unbounded `UPDATE`/`DELETE` without `WHERE` + `tenant_id` (and batch large backfills to avoid table bloat and lock storms).
- Never use `OFFSET 50000` on hot tables — use keyset/cursor pagination (`WHERE (created_at, id) < ($1, $2)`).
- Never put heavy `JOIN`s or multi-tenant `LIKE '%term%'` without pg_trgm/FTS/search index on hot OLTP paths.

---

## 3. Zero-Downtime Migrations (Expand → Contract)

| Change | Safe Pattern | Unsafe Pattern (BANNED) |
|---|---|---|
| Rename column | 1) Add new col → 2) Dual-write → 3) Backfill → 4) Read new → 5) Drop old | Single-step `RENAME COLUMN` while old pods run |
| Add `NOT NULL` col | Add nullable (or PG11+ constant default) → backfill → `NOT NULL` via `CHECK ... NOT VALID` + `VALIDATE` | Full-table rewrite holding `ACCESS EXCLUSIVE` lock |
| Add index (PG) | `CREATE INDEX CONCURRENTLY` (outside transaction block) | Blocking `CREATE INDEX` on hot production table |
| Drop column/table | Stop reading/writing in release N → archive/backup → drop in release N+1 | Dropping in same deploy as code removal |

---

## 4. Verification Gate
- Migrations tested up **and** down (or documented forward-only with rollback mitigation) against realistic seed volume.
- Critical queries verified via `EXPLAIN (ANALYZE, BUFFERS)` showing index scans rather than unintended seq scans.
- Concurrency tests prove no double-spend, negative inventory, or duplicate invoice numbers under parallel requests.
