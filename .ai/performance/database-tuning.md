# Performance: Database Query Tuning & Connection Management

> **Purpose:** Principal-level tuning across PostgreSQL 16/17, MySQL 8.x InnoDB, and MongoDB 7+ covering `EXPLAIN ANALYZE`, composite index design, N+1 elimination, keyset pagination, locking/bloat hygiene, and connection pooling.  
> **Companions:** [caching-strategies.md](./caching-strategies.md), [nodejs-api.md](./nodejs-api.md), [php-fpm.md](./php-fpm.md), [load-testing.md](./load-testing.md).

---

## 1. Golden Rule: Always Run `EXPLAIN (ANALYZE, BUFFERS)` on Realistic Volume

A query finishing in `0.4ms` on 50 local seed rows often explodes into a `12s` full-table scan at 5M rows. Validate critical queries on staging snapshots or synthesized production-scale datasets.

### Red Flags in Query Plans
- **Seq Scan / `type: ALL` / `COLLSCAN`** on tables > ~10,000 rows for selective OLTP lookups.
- **High `Rows Removed by Filter` (e.g., 500,000 removed to return 10)** → missing or wrong-order composite index.
- **Nested Loop over large outer rowset** with unindexed inner lookup (`O(N × M)`).
- **`temp read/written` (Postgres) / `Using filesort; Using temporary` (MySQL)** → missing sort index or undersized `work_mem` / `sort_buffer_size`.
- **Estimated rows vs Actual rows off by > 10×** → stale statistics (`ANALYZE table;`).

---

## 2. Composite Index Design Rules (Equality → Sort → Range / ESR)

For B-Tree indexes (`PostgreSQL` / `MySQL`), column order is decisive:

1. **Equality predicates first** (`tenant_id = $1 AND status = $2`).
2. **Range or Sort column next** (`created_at DESC` / `id DESC`). Avoid mixing two range predicates expecting both to seek cleanly.
3. **Include covering columns** (`INCLUDE (total_cents, currency)` in Postgres) on ultra-hot read queries to enable **Index-Only Scans** without heap fetches.
4. **Partial indexes (Postgres):** `CREATE INDEX idx_orders_pending ON orders (tenant_id, created_at) WHERE status = 'pending';` — dramatically smaller and faster than indexing 99% completed history.
5. **Index every foreign key** (PostgreSQL does **not** auto-index FKs — missing FK indexes cause full table scans and lock amplification on parent `DELETE`/`UPDATE`).
6. **Avoid over-indexing write-heavy tables:** Every extra index adds write amplification, WAL volume, and buffer-pool pressure. Drop unused indexes (`pg_stat_user_indexes.idx_scan = 0` over 30+ days).

### Non-Sargable Query Traps (Kill Index Usage!)
- `WHERE LOWER(email) = $1` → fix with functional index `LOWER(email)` or `citext` / normalized column.
- `WHERE DATE(created_at) = '2026-01-10'` → fix with range `created_at >= '2026-01-10' AND created_at < '2026-01-11'`.
- `WHERE sku LIKE '%ABC'` → leading wildcard defeats B-Tree; use `pg_trgm` GIN index or dedicated search engine (OpenSearch/Meilisearch).
- Implicit type casts (`WHERE string_code = 12345`) → match parameter type to column type strictly.

---

## 3. Pagination & N+1 Elimination

- **Ban `OFFSET` deep pagination** (`LIMIT 25 OFFSET 50000` reads & discards 50,025 rows). Use **keyset / cursor pagination**:
  ```sql
  SELECT id, tenant_id, created_at, total_cents
  FROM orders
  WHERE tenant_id = $1
    AND (created_at, id) < ($2, $3)
  ORDER BY created_at DESC, id DESC
  LIMIT 26; -- Fetch limit + 1 to detect hasNextPage without running COUNT(*)
  ```
- **Avoid exact `COUNT(*)` on huge filtered tables** just to display "Page 1 of 48,392". Return `hasNextPage` or use approximate stats (`reltuples`) / cached counters.
- **Kill N+1 queries:** Eager-load relations in batches (`WHERE order_id = ANY($1)` / Prisma `include` / Eloquent `with()` / GraphQL DataLoader). Zero DB queries inside `for`/`map` loops.
- **Explicit column selection:** Never `SELECT *` on hot API paths (wastes memory, network, and prevents index-only scans).

---

## 4. Connection Pooling & Transaction Hygiene

- **PostgreSQL:** Put **PgBouncer** (transaction pooling mode) in front of serverless/high-pod microservices. Keep active Postgres server connections near `2–4 × vCPU` (not 2,000 idle app connections thrashing context switches).
- **Keep transactions tiny & fast:** **Never** call external HTTP APIs (Stripe, email, S3, webhooks) inside an open DB transaction — holds row locks, exhausts pool, and risks deadlocks.
- **Always set timeouts:**
  - `statement_timeout = '5s'` (OLTP role; separate longer timeout for analytics/reporting replica role).
  - `lock_timeout = '2s'` (fail fast instead of stacking migration lock queues!).
  - `idle_in_transaction_session_timeout = '10s'`.
- **Zero-downtime index creation:** Always `CREATE INDEX CONCURRENTLY` (PostgreSQL) so production writes aren't blocked; never wrap `CONCURRENTLY` inside a transaction block.

---

## 5. MongoDB & MySQL Specific Quick Checks

- **MySQL 8 InnoDB:** Verify `innodb_buffer_pool_size` (~60–75% of dedicated DB RAM); keep primary keys compact and monotonic (UUIDv7 / `BIGINT`) to prevent clustered-index page fragmentation caused by random UUIDv4.
- **MongoDB 7+:** Follow ESR index rule; inspect `explain("executionStats")` for `totalDocsExamined / nReturned` ratio (target ~1:1); avoid unbounded `$lookup` joins and `$in` arrays with thousands of IDs; keep working set RAM >= index + hot doc size.
- **Read Replicas:** Offload heavy dashboards, exports, and search aggregations to read replicas (account for replication lag — never read-after-write critical state from a replica!).
