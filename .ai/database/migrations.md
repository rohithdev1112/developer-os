# Database Migrations Engineering Standards

> **Scope:** Versioning, safety invariants, backward compatibility, lock timeouts, rollback discipline, and CI gates for SQL and MongoDB migrations.  
> **Golden Rule:** Every schema migration must be safe to run **while the previous application version is actively serving live traffic** (see [expand-contract.md](./expand-contract.md)).

---

## 1. Non-Negotiable Migration Rules

1. **Immutable history:** Once a migration has merged to `main` and applied to staging/prod, **never edit it**. Fix mistakes with a new forward migration.
2. **One cohesive change per file:** Never bundle unrelated index builds, table rewrites, and data backfills inside one migration file.
3. **Never mix DDL + heavy DML** in the same migration transaction. Backfills run in bounded, resumable batches (separate CLI job or chunked script).
4. **Separate schema migrations from seed data:** Reference/lookup enums essential to runtime may be idempotent (`ON CONFLICT DO NOTHING`), but never put demo/dev fixtures into production migrations.
5. **Explicit lock & statement timeouts** on every PostgreSQL migration touching existing tables:
   ```sql
   SET lock_timeout = '3s';
   SET statement_timeout = '30s';
   ```
6. **Direct migrator connection:** Migrations run using a dedicated `app_migrator` role bypassing PgBouncer transaction mode (required for `CREATE INDEX CONCURRENTLY`, DDL locks, and schema ownership).
7. **Deterministic naming:** `YYYYMMDDHHMMSS__<bounded_context>_<action>.sql` (timestamp prefix avoids merge-conflict numbering collisions across parallel PRs!).

---

## 2. Dangerous vs. Safe DDL Matrix (PostgreSQL 16/17)

| Operation | Dangerous Pattern (Outage Risk) | Safe Zero-Downtime Pattern |
|---|---|---|
| Add column | `ADD COLUMN foo TEXT NOT NULL` (if volatile default like `gen_random_uuid()` or older PG) | Nullable or constant default (instant metadata in PG 11+); volatile defaults require expand-contract |
| Add `NOT NULL` | `ALTER TABLE t ALTER COLUMN c SET NOT NULL` (scans full table under `ACCESS EXCLUSIVE`) | PG 12+: Add `CHECK (c IS NOT NULL) NOT VALID` -> `VALIDATE CONSTRAINT` -> `SET NOT NULL` (metadata-only instant!) -> drop redundant CHECK |
| Add `CHECK` / `FOREIGN KEY` | `ADD CONSTRAINT fk ...` (validates full table under strong lock) | Add with **`NOT VALID`**, then separate `ALTER TABLE t VALIDATE CONSTRAINT fk;` (`SHARE UPDATE EXCLUSIVE` — doesn't block reads/writes!) |
| Add index | `CREATE INDEX idx ...` (blocks all writes!) | **`CREATE INDEX CONCURRENTLY`** (outside transaction block!) + verify `indisvalid = true` |
| Drop index | `DROP INDEX idx` (blocks writes briefly) | **`DROP INDEX CONCURRENTLY`** (outside transaction block) |
| Rename / drop column | Immediate `RENAME` / `DROP` breaks running app pods | 4-phase [expand-contract.md](./expand-contract.md) |
| Change column type (`INT -> BIGINT`, `VARCHAR(50) -> TEXT`) | `ALTER COLUMN c TYPE BIGINT` rewrites table under `ACCESS EXCLUSIVE` (`VARCHAR(50) -> TEXT` is actually metadata-only in PG!) | Add new column, dual-write, backfill, swap, drop (or verify metadata-only cast rules!) |
| Drop table | `DROP TABLE old_t` immediately after PR merge | Revoke runtime privileges first (scream test for 1–2 weeks), then drop |

### Example: Zero-Downtime `NOT NULL` + `FOREIGN KEY` (PostgreSQL 16/17)
```sql
-- Migration 1: Fast metadata lock (< 5ms)
SET lock_timeout = '3s';

ALTER TABLE billing.invoices
  ADD CONSTRAINT ck_invoices__currency_not_null
  CHECK (currency_code IS NOT NULL) NOT VALID;

ALTER TABLE billing.invoices
  ADD CONSTRAINT fk_invoices__plan
  FOREIGN KEY (tenant_id, plan_id) REFERENCES billing.plans (tenant_id, id)
  NOT VALID;
```
```sql
-- Migration 2: Online validation (allows concurrent SELECT/INSERT/UPDATE/DELETE)
SET lock_timeout = '3s';
SET statement_timeout = '10min';

ALTER TABLE billing.invoices VALIDATE CONSTRAINT ck_invoices__currency_not_null;
ALTER TABLE billing.invoices VALIDATE CONSTRAINT fk_invoices__plan;

-- PG 12+ recognizes validated NOT NULL check constraint and flips attnotnull instantaneously!
ALTER TABLE billing.invoices ALTER COLUMN currency_code SET NOT NULL;
ALTER TABLE billing.invoices DROP CONSTRAINT ck_invoices__currency_not_null;
```

---

## 3. Data Backfill Standards

Never execute a single unbounded `UPDATE table SET new_col = compute(old_col);` on tables > 50k rows—it generates massive WAL spikes, blows up replication lag, locks millions of rows, and triggers table bloat.

```sql
-- Chunked, resumable, idempotent backfill pattern (run from worker/script, NOT migration txn)
-- Loop in app code advancing :cursor_id until 0 rows updated, sleeping 50-200ms if replica lag > 1s:
WITH batch AS (
  SELECT id
  FROM billing.invoices
  WHERE id > $1
    AND total_minor_v2 IS NULL
  ORDER BY id ASC
  LIMIT 1000
)
UPDATE billing.invoices i
SET total_minor_v2 = i.subtotal_minor + i.tax_minor
FROM batch
WHERE i.id = batch.id
RETURNING i.id;
```
**Backfill rules:**
- Batch size: 500–2,000 rows per transaction.
- Check replica lag between batches; throttle automatically if lag > 1–2s.
- Always make `WHERE new_col IS NULL` (or `IS DISTINCT FROM`) so restarts resume seamlessly.
- Run `VACUUM (ANALYZE) <table>;` after finishing large backfills so planner stats and Visibility Map recover.

---

## 4. Rollback Reality & Forward-Fix Strategy

- **Deploy-time rollback:** Application deploys should be backward-compatible with the *expanded* schema, so rolling back app code requires **zero** database rollback.
- **Destructive migrations** (dropping columns/tables, type narrowing) are **irreversible without backup restore**. Always take a snapshot/verify PITR before destructive contract phases.
- **MySQL 8.x caveat:** DDL executes implicit `COMMIT`—a failing multi-statement migration leaves earlier statements committed! Use single-statement migrations or `gh-ost`.
- Maintain working `down` migrations **only** for local dev/staging verification and pure expand steps (like dropping a newly added unused nullable column).

---

## 5. CI/CD Migration Gate Checks

Automate these checks on every PR touching `migrations/`:
1. **Static SQL linter** (`squawk` for PostgreSQL) — blocks bare `CREATE INDEX`, missing `NOT VALID`, `SET NOT NULL` without check constraint, `DROP COLUMN` without annotation.
2. **Fresh-DB replay + idempotency check** — apply all migrations from zero against ephemeral PG/MySQL container.
3. **Previous-version compatibility test** — apply new migration, run previous release's test suite against the migrated DB.
4. **Migration lock check** — execute migrations in staging against production-like row counts and record execution duration + lock modes acquired (`pg_locks`).
5. **Multi-tenant RLS drift check** — verify every new table with `tenant_id` enables `FORCE ROW LEVEL SECURITY` and policies.
6. **FK index check** — verify every new FK referencing column is indexed.

---

## 6. MongoDB Migration Standards

- Store versioned migration scripts (`migrate-mongo` or custom runner) tracked in a `_migrations` collection with checksum and timestamp.
- Always include `schemaVersion` on documents so application readers handle `v1` and `v2` gracefully during rolling upgrades.
- Build indexes with `createIndex` (non-blocking by default in MongoDB 4.2+ using hybrid build).
- Relax `$jsonSchema` validator (`additionalProperties` / `enum` of old+new shapes) during expand, backfill in batches using `bulkWrite({ ordered: false })`, then tighten validator in contract.
