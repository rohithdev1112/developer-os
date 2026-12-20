# PostgreSQL 16/17 Production Standards

> **Scope:** Canonical configuration, DDL idioms, MVCC/autovacuum hygiene, JSONB, monitoring, and operational patterns for PostgreSQL 16 and 17.  
> **Default Choice:** PostgreSQL is the primary system of record for multi-tenant SaaS, CRM, ERP, and billing workloads.

---

## 1. Baseline Production Configuration (`postgresql.conf`)

Assume a dedicated OLTP host with `R` GB RAM and SSD/NVMe storage (tune empirically with `pg_stat_io` and workload benchmarks):

```ini
# Memory
shared_buffers = 25% of RAM            # e.g., 16GB on 64GB host (cap typically 16-32GB on huge hosts)
effective_cache_size = 75% of RAM      # Planner hint (OS page cache + shared_buffers)
work_mem = 16MB                        # Per sort/hash node! Scale conservatively: RAM / (max_connections * 4)
maintenance_work_mem = 1GB             # For VACUUM, CREATE INDEX, ALTER TABLE

# WAL & Durability
wal_level = replica                    # logical if using CDC / Debezium / logical replication
max_wal_size = 8GB                     # Higher avoids frequent checkpoint spikes
min_wal_size = 2GB
checkpoint_completion_target = 0.9
checkpoint_timeout = 15min
synchronous_commit = on                # NEVER off for billing/financial/ledger writes
wal_compression = zstd                 # PG 15+: major WAL bandwidth & archive savings

# I/O & Planner (NVMe / Cloud SSD)
random_page_cost = 1.1
effective_io_concurrency = 200         # Linux SSD/NVMe
default_statistics_target = 200        # Better cardinality estimates on skewed data
jit = off                              # Disable globally for pure OLTP; enable per analytics session

# Safety Timeouts
lock_timeout = 5s
idle_in_transaction_session_timeout = 30s
transaction_timeout = 60s              # PG 17+: caps total transaction lifetime
statement_timeout = 30s                # Override higher only for dedicated migrator/analytics roles

# Observability
shared_preload_libraries = 'pg_stat_statements,pgaudit'
pg_stat_statements.max = 10000
pg_stat_statements.track = top
log_min_duration_statement = 250ms     # Adjust to 100ms for strict OLTP
log_lock_waits = on
deadlock_timeout = 1s
log_checkpoints = on
log_temp_files = 10MB
log_autovacuum_min_duration = 500ms
```

---

## 2. Schemas, Roles & Privileges

Never run app workloads as a superuser (`postgres`) or table owner. Separate DDL ownership from DML runtime:

```sql
-- 1. Lock down default public schema (default in PG 15+, still enforce explicitly)
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON DATABASE app_prod FROM PUBLIC;

-- 2. Bounded domain schemas
CREATE SCHEMA core;
CREATE SCHEMA billing;
CREATE SCHEMA audit;

-- 3. Role separation
CREATE ROLE app_migrator NOLOGIN;                 -- Owns objects, runs migrations via CI role
CREATE ROLE app_runtime  NOLOGIN NOBYPASSRLS;     -- Application DML only (RLS enforced!)
CREATE ROLE app_readonly NOLOGIN;                 -- Analytics / read-replica BI

-- Default privileges for objects created by app_migrator
ALTER DEFAULT PRIVILEGES FOR ROLE app_migrator IN SCHEMA core, billing
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_runtime;
ALTER DEFAULT PRIVILEGES FOR ROLE app_migrator IN SCHEMA core, billing
  GRANT USAGE, SELECT ON SEQUENCES TO app_runtime;
ALTER DEFAULT PRIVILEGES FOR ROLE app_migrator IN SCHEMA core, billing
  GRANT SELECT ON TABLES TO app_readonly;

-- Audit schema: append-only for runtime (no UPDATE/DELETE/TRUNCATE)
ALTER DEFAULT PRIVILEGES FOR ROLE app_migrator IN SCHEMA audit
  GRANT INSERT, SELECT ON TABLES TO app_runtime;
```

---

## 3. PostgreSQL 16/17 Features Worth Adopting

### `SECURITY INVOKER` Views (PG 15+)
Views default to running as the view **owner** (bypassing caller's RLS policies!). Always specify `security_invoker = true`:
```sql
CREATE VIEW billing.v_open_invoices
  WITH (security_invoker = true) AS
SELECT id, tenant_id, customer_id, due_date, total_minor
FROM billing.invoices
WHERE status IN ('issued', 'partially_paid');
```

### `MERGE ... RETURNING` (PG 17+)
Atomic upsert/sync with full `INSERT`/`UPDATE`/`DELETE` branch control and returned rows including `merge_action()`:
```sql
MERGE INTO crm.contacts AS target
USING (SELECT $1::uuid AS tenant_id, $2::text AS external_id, $3::text AS email) AS src
ON target.tenant_id = src.tenant_id AND target.external_id = src.external_id
WHEN MATCHED AND target.email IS DISTINCT FROM src.email THEN
  UPDATE SET email = src.email, updated_at = now()
WHEN NOT MATCHED THEN
  INSERT (id, tenant_id, external_id, email)
  VALUES ($4::uuid, src.tenant_id, src.external_id, src.email)
RETURNING merge_action() AS action, target.id, target.email;
```

### `pg_stat_io` (PG 16+)
Pinpoints whether I/O bottlenecks come from `shared_buffers` misses, checkpoints, autovacuum, or WAL writes:
```sql
SELECT backend_type, object, context, reads, writes, extends, hits, fsyncs,
       round(read_time::numeric, 1) AS read_ms,
       round(write_time::numeric, 1) AS write_ms
FROM pg_stat_io
WHERE reads > 0 OR writes > 0
ORDER BY read_time + write_time DESC;
```

### Generated Columns (Stored)
```sql
ALTER TABLE core.users
  ADD COLUMN email_normalized TEXT GENERATED ALWAYS AS (lower(btrim(email))) STORED;
```

---

## 4. MVCC, Autovacuum & Wraparound Defense

PostgreSQL MVCC never overwrites tuples in place—`UPDATE` and `DELETE` leave dead tuples until `VACUUM` reclaims space and updates the **Visibility Map (VM)** and **Free Space Map (FSM)**.

### Per-Table Autovacuum Tuning for High-Churn Tables
Global defaults (`autovacuum_vacuum_scale_factor = 0.2`) mean a 100M-row table waits for **20M dead tuples** before vacuuming! Override on large/hot tables:
```sql
ALTER TABLE core.outbox_events SET (
  autovacuum_vacuum_scale_factor = 0.01,
  autovacuum_vacuum_threshold = 1000,
  autovacuum_analyze_scale_factor = 0.005,
  autovacuum_vacuum_cost_limit = 2000
);
```

### Transaction ID (XID) Wraparound Monitoring
Alert at **500M** age (warning), **1B** (critical), before emergency shutdown at ~2.1B:
```sql
SELECT
  datname,
  age(datfrozenxid) AS xid_age,
  round(100.0 * age(datfrozenxid) / 2147483647, 2) AS pct_to_wraparound
FROM pg_database
ORDER BY age(datfrozenxid) DESC;
```

### Bloat & Dead Tuple Inspection
```sql
SELECT
  schemaname || '.' || relname AS table_name,
  n_live_tup,
  n_dead_tup,
  round(100.0 * n_dead_tup / nullif(n_live_tup + n_dead_tup, 0), 2) AS dead_pct,
  last_autovacuum,
  last_autoanalyze
FROM pg_stat_user_tables
WHERE n_dead_tup > 10000
ORDER BY n_dead_tup DESC
LIMIT 20;
```
> **Never** run `VACUUM FULL` on live OLTP tables—it takes an `ACCESS EXCLUSIVE` lock and rewrites the entire table. Use `pg_repack` for online bloat reclamation.

### Replication Slot Hazard
An abandoned **logical or physical replication slot** pins WAL segments forever until disk fills up and crashes the primary! Set:
```ini
max_slot_wal_keep_size = 50GB
```
Alert on `pg_replication_slots` where `active = false` or `pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn) > 10GB`.

---

## 5. JSONB Rules

- Use `JSONB` (binary decomposed), never `JSON` (unless preserving exact whitespace/key ordering for legal hashes).
- Index with `GIN (col jsonb_path_ops)` for `@>` containment queries—it is significantly smaller and faster than default `jsonb_ops`.
- Use **expression B-tree indexes** for single hot scalar keys (`((metadata->>'external_id'))`).
- Validate JSONB shape with `CHECK` constraints or application Zod schemas before write:
  ```sql
  ALTER TABLE core.webhooks
    ADD CONSTRAINT ck_webhooks__metadata_is_object
    CHECK (jsonb_typeof(metadata) = 'object');
  ```
- Avoid storing rapidly updated individual keys inside huge (> 10 KB) JSONB documents—every update rewrites the entire TOASTed value!
- Note on `NULL` vs JSON `'null'`: `metadata->>'foo' IS NULL` catches both missing key and JSON null; distinguish explicitly with `jsonb_typeof(metadata->'foo') = 'null'`.

---

## 6. Bulk Ingestion Patterns

- Never insert 100k rows with 100k single-row `INSERT` statements.
- Fastest to slowest:
  1. `COPY table (cols) FROM STDIN WITH (FORMAT binary)` (or CSV) — 10x–50x faster.
  2. Multi-row batched `INSERT INTO t (a, b) SELECT * FROM unnest($1::uuid[], $2::text[])` — safe, typed, single parameterized plan, ideal in Node/Go/PHP!
  3. Batched `VALUES (...), (...), ...` (500–2,000 rows per batch).
- For large initial backfills into a new table, load data **first**, then build secondary indexes and validate constraints.

---

## 7. Operational Health Checklist Queries

- **Cache hit ratio (target > 99% on OLTP):**
  ```sql
  SELECT round(100.0 * sum(blks_hit) / nullif(sum(blks_hit) + sum(blks_read), 0), 3) AS hit_ratio
  FROM pg_stat_database WHERE datname = current_database();
  ```
- **Long-running transactions (> 30s):**
  ```sql
  SELECT pid, usename, state, now() - xact_start AS xact_age, wait_event_type, wait_event, left(query, 120)
  FROM pg_stat_activity
  WHERE state <> 'idle' AND xact_start < now() - interval '30 seconds'
  ORDER BY xact_age DESC;
  ```
