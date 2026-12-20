# Expand-Contract Zero-Downtime Migrations

> **Scope:** Step-by-step blue/green and rolling-deploy safe playbook for breaking schema changes without maintenance windows or failed requests.  
> **Core Rule:** Never break the contract expected by currently running application pods. Decouple **schema deployment** from **code deployment** across 4 discrete phases.

---

## 1. The 4-Phase Lifecycle

```text
Phase 1: EXPAND    Add new schema structures alongside old (backward compatible).
                   Deploy DB migration. Old app runs untouched.

Phase 2: MIGRATE   (a) Deploy app v2: dual-writes BOTH old & new; reads from old (fallback-safe).
                   (b) Run chunked, throttled backfill for historical rows.
                   (c) Run parity verification query (must return 0 diffs!).
                   (d) Deploy app v3: switch reads to new (keep dual-write briefly for instant rollback).

Phase 3: VERIFY    Observe latency, error rates, and zero reads/writes hitting old column/table.
                   Keep rollback window open (typically 24h–14d depending on risk).

Phase 4: CONTRACT  (a) Deploy app v4: stop writing old structure; remove old references from code.
                   (b) Run DB migration: revoke/drop old constraints, indexes, columns, or tables.
```

> **Rollback Superpower:** At any point in Phases 1–2, rolling back app code takes seconds with **zero data loss** because the old schema remains intact and synchronized via dual-writes.

---

## 2. Playbook A: Rename a Column (`full_name` -> `display_name`)

*(Never run `ALTER TABLE users RENAME COLUMN full_name TO display_name;` in zero-downtime prod—every old pod immediately throws `column "full_name" does not exist`!)*

1. **Expand (DB):**
   ```sql
   SET lock_timeout = '3s';
   ALTER TABLE core.users ADD COLUMN display_name TEXT;
   ```
2. **Dual-Write (App v2):**
   - On `INSERT`/`UPDATE`: write `display_name = input` AND `full_name = input`.
   - On `SELECT`: still read `full_name`.
   - *(Optional DB trigger alternative if multiple services write to the table: `BEFORE INSERT OR UPDATE` sync trigger keeping both columns aligned!)*
3. **Backfill (Job):**
   - Chunked update where `display_name IS NULL`: `SET display_name = full_name`.
   - Verify parity: `SELECT count(*) FROM core.users WHERE display_name IS DISTINCT FROM full_name;` -> **0**.
4. **Switch Reads (App v3):**
   - Read `display_name` (keep dual-writing `full_name` temporarily for instant rollback).
5. **Enforce `NOT NULL` (DB, if required):**
   - `ADD CONSTRAINT ck_users__display_name_nn CHECK (display_name IS NOT NULL) NOT VALID;`
   - `VALIDATE CONSTRAINT` -> `SET NOT NULL` -> drop check constraint.
6. **Stop Dual-Write (App v4):**
   - Remove all references to `full_name`.
7. **Contract (DB):**
   - Drop sync trigger (if used), then `ALTER TABLE core.users DROP COLUMN full_name;`.

---

## 3. Playbook B: Change Column Data Type (`order_number INT` -> `BIGINT` or `price_decimal` -> `price_minor`)

1. **Expand (DB):**
   ```sql
   SET lock_timeout = '3s';
   ALTER TABLE billing.order_items ADD COLUMN unit_price_minor BIGINT;
   ```
2. **Dual-Write (App v2):**
   - Write exact converted minor unit alongside legacy column. Handle rounding explicitly (`ROUND_HALF_EVEN`).
3. **Backfill (Job):**
   - Update batches `WHERE unit_price_minor IS NULL`, verify currency-specific scale factors (e.g., `JPY` × 1, `USD` × 100, `KWD` × 1000).
4. **Parity Audit:**
   - Assert 0 mismatches across 100% of rows; alert on any drift during dual-write window.
5. **Cut Over Reads + Indexes:**
   - Create any needed indexes `CONCURRENTLY` on the new column before cutting reads.
   - Switch reads to `unit_price_minor` (App v3).
6. **Contract:**
   - Drop `unit_price_decimal` references (App v4).
   - Drop old indexes `CONCURRENTLY`, then `DROP COLUMN unit_price_decimal`.

---

## 4. Playbook C: Split a Column (`full_name` -> `first_name`, `last_name`)

Same 4-phase flow with extra attention to **edge cases**:
- Document deterministic parsing rules for single names, multi-word surnames, Unicode, and empty strings.
- Store `first_name` and `last_name` nullable during Expand/Backfill so historical rows lacking surnames don't fail constraints.
- If third-party APIs or reporting views depend on `full_name`, expose a **generated column** or `SECURITY INVOKER` view instead of breaking consumers.

---

## 5. Playbook D: Split / Move a Table (Extracting High-Churn Columns)

Example: moving `last_login_at` and `login_count` out of `core.users` into `core.user_activity` to eliminate MVCC bloat on `users`.

1. **Expand:** Create `core.user_activity (user_id PK FK, tenant_id, last_login_at, login_count)` with RLS + indexes.
2. **Dual-Write:** App v2 writes login updates to both `users` and `user_activity` inside the same transaction.
3. **Backfill:** `INSERT INTO core.user_activity ... SELECT ... FROM core.users ON CONFLICT (user_id) DO NOTHING;` in batches.
4. **Verify Parity:** Compare counts and values between both tables (must match 0 drift).
5. **Switch Reads:** App v3 reads from `user_activity`.
6. **Contract:** App v4 stops writing to `core.users.{last_login_at, login_count}`; later drop those columns from `users`.

---

## 6. Playbook E: Adding a `UNIQUE` Constraint on Dirty Production Data

1. **Audit duplicates first:**
   ```sql
   SELECT tenant_id, lower(email), count(*)
   FROM core.users
   GROUP BY 1, 2
   HAVING count(*) > 1;
   ```
2. **Ship application validation first** (prevent *new* duplicates from entering).
3. **Remediate existing duplicates** (merge/rename/soft-delete with stakeholder sign-off).
4. **Build unique index online (PostgreSQL):**
   ```sql
   CREATE UNIQUE INDEX CONCURRENTLY uq_users__tenant_lower_email
     ON core.users (tenant_id, lower(email))
     WHERE deleted_at IS NULL;
   ```
   *(Verify `indisvalid = true` in `pg_index`!)*
5. If a constraint object (for FK targeting) is required, attach it instantaneously using the pre-built index:
   ```sql
   ALTER TABLE core.users
     ADD CONSTRAINT uq_users__tenant_id_id UNIQUE USING INDEX idx_uq_users__tenant_id_id;
   ```

---

## 7. Playbook F: Dropping a Column or Table Safely ("Scream Test")

Before running irreversible `DROP COLUMN` or `DROP TABLE`:
1. Confirm zero code references via repo search (API, workers, cron, analytics dbt models, BI dashboards, raw SQL exports).
2. **PostgreSQL:** `ALTER TABLE` cannot "hide" a single column directly—for tables, `REVOKE ALL ON old_table FROM app_runtime;` (or rename to `old_table__deprecated_YYYYMMDD` with a `VIEW` or monitor `pg_stat_user_tables` `seq_scan + idx_scan + n_tup_*` delta = `0` for 14 days).
3. **MySQL 8.x:** For indexes, mark `INVISIBLE` for 7–14 days before dropping.
4. Confirm a recent tested backup/PITR exists before issuing the final `DROP`.
5. Note on PostgreSQL `DROP COLUMN`: it only marks `attisdropped = true` (instant metadata, does **not** shrink disk space immediately); space is reclaimed gradually as rows rewrite or via `pg_repack`.
