# Query Optimization & `EXPLAIN ANALYZE` Guide

> **Scope:** Empirical query profiling, execution plan interpretation, pagination, batching, and planner hygiene for PostgreSQL 16/17, MySQL 8.x, and MongoDB 7+.  
> **Rule:** Never guess why a query is slow. Capture the actual execution plan with buffers/I/O metrics against production-like cardinality.

---

## 1. PostgreSQL 16/17 `EXPLAIN` Protocol

Always run with `ANALYZE`, `BUFFERS`, and `SETTINGS` (inside `BEGIN; ... ROLLBACK;` for mutating statements so data isn't altered):

```sql
EXPLAIN (ANALYZE, BUFFERS, WAL, SETTINGS, VERBOSE, FORMAT TEXT)
SELECT id, status, total_minor
FROM billing.invoices
WHERE tenant_id = '0193a2b0-1111-7000-8000-000000000001'
  AND status = 'issued'
ORDER BY due_date ASC
LIMIT 50;
```

> **Caution:** `EXPLAIN ANALYZE` **actually executes** the query. Never run it bare on `DELETE`/`UPDATE`/`INSERT` in production without wrapping in `BEGIN; ... ROLLBACK;`—and avoid executing runaway queries without `SET LOCAL statement_timeout = '5s';`.

### Key Plan Metrics & Red Flags

| Metric | Healthy Signal | Red Flag | Root Cause & Fix |
|---|---|---|---|
| `actual rows` vs `plan rows` | Within ~2–5x | Off by 10x–1000x | Stale stats, correlated columns, or non-sargable predicate -> `ANALYZE`, `CREATE STATISTICS` |
| `Buffers: shared hit` vs `read` | High `hit`, low `read` | Thousands of `read` per simple lookup | Missing index, working set > RAM, bloated table |
| `Rows Removed by Filter` | `0` or single digits | `Rows Removed by Filter: 498210` | Index missing trailing equality column or predicate not matching partial index |
| `Heap Fetches` (Index Only Scan) | `0` or very low | Equals `actual rows` | Autovacuum lagging; Visibility Map not set -> tune `autovacuum` |
| `Sort Method` | `quicksort Memory` | `external merge Disk: 45200kB` | Missing sort-aligned index or `work_mem` too low |
| `Hash Batches` | `Batches: 1` | `Batches: 16` or higher | Hash table spilled to temp disk -> add index, filter earlier, or tune `work_mem` per session |
| `Loops` | `1` on outer; low on inner | `Nested Loop` with `loops=50000` doing `Seq Scan` | Missing FK/join index or stale cardinality estimate |
| `JIT: Timing` | Disabled or negligible | `JIT: 180ms` on a `5ms` OLTP query | High `jit_above_cost` threshold too low for OLTP -> raise `jit_above_cost` or disable `jit = off` for OLTP role |
| `Temp Read/Written` | Absent | Any large spill on OLTP path | Rewrite query / add index / paginate |

### Reading a Real Plan (Bottom-Up, Inner-Out)
```text
Limit  (cost=0.43..14.82 rows=50 width=28) (actual time=0.041..0.118 rows=50 loops=1)
  Buffers: shared hit=54
  ->  Index Scan using idx_invoices__tenant_status_due on invoices
        (cost=0.43..1439.21 rows=5000 width=28) (actual time=0.039..0.109 rows=50 loops=1)
        Index Cond: ((tenant_id = '0193...'::uuid) AND (status = 'issued'::text))
        Buffers: shared hit=54
Planning Time: 0.214 ms
Execution Time: 0.149 ms
```
**Key checks:**
- `Index Cond` filters inside the B-tree directly; `Filter` reads rows from the heap and discards them.
- **Total buffers × 8 KB** reveals real I/O: `shared hit=54` ≈ 432 KB touched (excellent). `shared hit=250000` ≈ 2 GB touched (terrible even if cached in RAM!).

---

## 2. Extended Statistics for Correlated Columns (PG)

PostgreSQL assumes columns are statistically independent (`P(a, b) = P(a) * P(b)`). If `country_code = 'US'` and `currency_code = 'USD'` are strongly correlated, the planner dramatically underestimates row counts and picks bad `Nested Loop` plans.

```sql
CREATE STATISTICS st_invoices__tenant_status_currency (dependencies, ndistinct, mcv)
  ON tenant_id, status, currency_code
  FROM billing.invoices;

ANALYZE billing.invoices;
```

---

## 3. Top Query Rewrites (Sargability & Performance)

| Anti-Pattern | Why It Breaks Indexes | Fixed Rewrite |
|---|---|---|
| `WHERE lower(email) = $1` (no functional index) | Expression hides raw column B-tree | Normalize on write OR index `(tenant_id, lower(email))` |
| `WHERE created_at::date = '2026-01-15'` | Cast prevents B-tree range seek | `WHERE created_at >= '2026-01-15T00:00:00Z' AND created_at < '2026-01-16T00:00:00Z'` |
| `WHERE tenant_id = $1 OR status = 'global'` | Often forces `BitmapOr` or `Seq Scan` | Split into `UNION ALL` (dedup with `WHERE status = 'global' AND tenant_id <> $1`) |
| `WHERE id NOT IN (SELECT user_id FROM bans)` | **NULL trap!** Returns 0 rows if subquery yields any `NULL`; poor plan | `WHERE NOT EXISTS (SELECT 1 FROM bans b WHERE b.user_id = u.id)` |
| `SELECT * FROM invoices WHERE ...` | Blocks Index-Only Scans, wastes network/ORM memory, leaks new columns | Explicitly enumerate required columns |
| `WHERE name LIKE '%acme%'` | Leading wildcard cannot use B-tree | Use `pg_trgm` GIN index or full-text `tsvector` |
| `OFFSET 50000 LIMIT 50` | Reads & discards 50,050 rows every page; O(N) latency | Keyset / cursor pagination (below) |
| N+1 query inside app loop | 100 round-trips instead of 1 | `JOIN`, `WHERE id = ANY($1::uuid[])`, or DataLoader batching |

### Keyset (Cursor) Pagination — O(log N) Forever
```sql
-- Deterministic tie-breaker (created_at, id) prevents duplicate/skipped rows!
-- Page 1:
SELECT id, created_at, total_minor
FROM billing.invoices
WHERE tenant_id = $1
ORDER BY created_at DESC, id DESC
LIMIT 51; -- fetch limit + 1 to compute `hasNextPage` without COUNT(*)!

-- Page N (tuple comparison uses index (tenant_id, created_at DESC, id DESC)):
SELECT id, created_at, total_minor
FROM billing.invoices
WHERE tenant_id = $1
  AND (created_at, id) < ($2, $3)
ORDER BY created_at DESC, id DESC
LIMIT 51;
```
Encode `(created_at, id)` in an opaque Base64URL cursor signed/validated server-side. Never run unbounded `SELECT COUNT(*) FROM huge_table` just to render pagination UI; use exact counts only on bounded scoped sets or `pg_class.reltuples` estimates for dashboards.

### `pg_stat_statements` — Finding Top Offenders (PostgreSQL)
```sql
-- Top 15 queries by total execution time
SELECT
  round(total_exec_time::numeric, 1) AS total_ms,
  calls,
  round(mean_exec_time::numeric, 2) AS mean_ms,
  rows,
  round((100.0 * shared_blks_hit / nullif(shared_blks_hit + shared_blks_read, 0))::numeric, 2) AS hit_pct,
  left(query, 120) AS query_snippet
FROM pg_stat_statements
WHERE dbid = (SELECT oid FROM pg_database WHERE datname = current_database())
ORDER BY total_exec_time DESC
LIMIT 15;
```

---

## 4. MySQL 8.x `EXPLAIN` & Optimization

```sql
EXPLAIN FORMAT=TREE
SELECT id, total_minor FROM invoices WHERE tenant_id = ? AND status = 'issued' ORDER BY due_date LIMIT 50;

EXPLAIN ANALYZE
SELECT id, total_minor FROM invoices WHERE tenant_id = ? AND status = 'issued' ORDER BY due_date LIMIT 50;
```

**MySQL Red Flags:**
- `type: ALL` (full table scan) or `type: index` (full index scan). Target `ref`, `eq_ref`, `const`, or tight `range`.
- `Extra: Using filesort` (disk/memory sort not satisfied by index).
- `Extra: Using temporary` (temp table created for `GROUP BY`/`DISTINCT`/`UNION`).
- **Implicit charset/collation or type conversion:** comparing `VARCHAR` column to integer literal (`WHERE phone = 5551234`) disables the index completely! Always bind matching parameter types.
- **`COUNT(*)` on InnoDB** scans an index (never O(1) cache). Maintain counter tables or approximate via `EXPLAIN` / `information_schema.TABLES.TABLE_ROWS` for analytics displays.
- Use `performance_schema.events_statements_summary_by_digest` to identify top queries by `SUM_TIMER_WAIT` and `SUM_NO_INDEX_USED`.

---

## 5. MongoDB 7+ `explain("executionStats")`

```javascript
db.invoices.find({
  tenantId: ObjectId("..."),
  status: "issued"
})
.sort({ dueDate: 1 })
.limit(50)
.explain("executionStats");
```

| Field | Healthy | Red Flag |
|---|---|---|
| `winningPlan.stage` | `FETCH` over `IXSCAN` or `PROJECTION_COVERED` (no `FETCH`) | `COLLSCAN` |
| `totalDocsExamined / nReturned` | `~1.0` | `> 10` (index too broad or missing ESR field) |
| `totalKeysExamined / nReturned` | `~1.0` | `>> nReturned` (range placed before equality/sort) |
| `executionStages` has `SORT` | Absent (satisfied by index) | Present (`SORT` > 100 MB fails without `allowDiskUse`) |

**Aggregation Pipeline Rules:**
- Place `$match` and `$project` (or `$unset`) as **Stage 1** so indexes prune documents immediately before `$lookup`, `$unwind`, or `$group`.
- Never use unbounded `$lookup` inside high-QPS OLTP endpoints—pre-embed bounded summaries or maintain references via app batching.

---

## 6. Parameterization & Prepared Plan Traps

- **PostgreSQL Generic vs. Custom Plans:** After 5 executions of a prepared statement, PG may switch to a **generic plan** ignoring specific parameter skew (e.g., `tenant_id` with 90% of all rows vs 10 rows). Inspect `plan_cache_mode` if a specific hot tenant degrades; use `auto` (default) and verify skewness with `pg_stats`.
- **Huge `IN (...)` lists (> 1,000 items):** Prefer `WHERE id = ANY($1::uuid[])` in PostgreSQL (single parameter, reusable plan, better buffer handling) or join against a `VALUES`/temp table.
- **CTE Optimization Fence:** In PG 12+, non-recursive, single-reference CTEs are inlined automatically; use `AS MATERIALIZED` explicitly only when forcing single evaluation, or `AS NOT MATERIALIZED` when pushing predicates inside.
