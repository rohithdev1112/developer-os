# Database Indexing Strategies

> **Scope:** PostgreSQL 16/17, MySQL 8.x, and MongoDB 7+.  
> **Rule:** Every index accelerates reads while taxing **writes, VACUUM/purge, replication, WAL/binlog, and RAM**. Design indexes from actual query predicates and verify with `EXPLAIN ANALYZE`.

---

## 1. Composite B-Tree Column Ordering (E-S-R Rule)

Order composite B-tree index columns by:
1. **Equality (`=`, `IN`)** predicates first — in multi-tenant systems, **`tenant_id` is almost always leading column #1**.
2. **Sort (`ORDER BY`)** columns next — matching direction (`ASC`/`DESC`) and `NULLS FIRST/LAST`.
3. **Range (`>`, `>=`, `<`, `<=`, `BETWEEN`, `!=`)** predicates last — a range column stops subsequent columns from supporting tight range seeks or sort avoidance.

```sql
-- Query:
-- SELECT id, total_minor, due_date
-- FROM billing.invoices
-- WHERE tenant_id = $1 AND status = 'issued' AND due_date < $2
-- ORDER BY due_date ASC
-- LIMIT 50;

CREATE INDEX CONCURRENTLY idx_invoices__tenant_status_due_inc
  ON billing.invoices (tenant_id, status, due_date ASC)
  INCLUDE (total_minor); -- enables Index Only Scan (PG)
```

> **Note:** An index on `(a, b, c)` accelerates predicates on `(a)`, `(a, b)`, and `(a, b, c)`. It does **not** efficiently satisfy `(b)` or `(c)` alone (except limited skip-scan behavior in MySQL 8.0+ / low-cardinality `a`, which should not be relied upon over proper indexing).

---

## 2. Choosing the Right Index Type (PostgreSQL 16/17)

| Index Type | Best For | Operators | Tradeoffs |
|---|---|---|---|
| **B-tree** (default) | Scalar equality, ranges, sorting, `LIKE 'prefix%'` | `<, <=, =, >=, >, BETWEEN, IN, IS NULL` | High write/RAM cost on huge append-only logs |
| **Partial B-tree** | Skewed predicates (`status = 'open'`, `deleted_at IS NULL`, `retry_at IS NOT NULL`) | Same as B-tree on matching `WHERE` clause | Tiny footprint, fast vacuum, query `WHERE` must imply index predicate |
| **Covering (`INCLUDE`)** | Index-Only Scans eliminating heap lookups | `INCLUDE (non_key_cols)` | Increases index size; requires clean Visibility Map (autovacuum) |
| **GIN** | `JSONB`, arrays (`TEXT[]`), full-text search (`tsvector`), trigram (`pg_trgm`) | `@>, ?, ?|, ?&, @@, LIKE '%sub%'` | Slower updates (`fastupdate=on` pending list causes tail spikes); pair with `gin_pending_list_limit` |
| **GiST** | Ranges (`TSTZRANGE`), PostGIS geometry, exclusion constraints, KNN (`<->`) | `&&, @>, <@, <->` | Lossy on large keys (recheck required) |
| **BRIN** | Huge (>50M row) **physically correlated** append-only tables (`created_at`, `id`) | `<, <=, =, >=, >` | 1000x smaller than B-tree; useless if data is randomly updated/clustered |
| **Hash** | Pure equality on very large keys (rarely beats B-tree in PG) | `=` only | No range/sort/unique/multi-column support |

### High-Value PostgreSQL Patterns

```sql
-- 1. Partial index for active soft-deletable records
CREATE UNIQUE INDEX CONCURRENTLY uq_users__tenant_email_active
  ON core.users (tenant_id, lower(email))
  WHERE deleted_at IS NULL;

-- 2. Partial index for job/outbox queue polling (keeps index near-empty!)
CREATE INDEX CONCURRENTLY idx_outbox__pending_next_run
  ON core.outbox_events (available_at, id)
  WHERE status = 'pending';

-- 3. JSONB containment only (60-70% smaller & faster than default jsonb_ops)
CREATE INDEX CONCURRENTLY gin_events__payload_path
  ON audit.events USING gin (payload jsonb_path_ops);

-- 4. Substring search (`ILIKE '%acme%'`) with pg_trgm
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE INDEX CONCURRENTLY gin_customers__name_trgm
  ON core.customers USING gin (legal_name gin_trgm_ops);

-- 5. BRIN for time-series / append-only audit logs
CREATE INDEX CONCURRENTLY brin_telemetry__recorded_at
  ON telemetry.metrics USING brin (recorded_at)
  WITH (pages_per_range = 64);

-- 6. Prefix LIKE in non-C locales (UTF-8 en_US requires text_pattern_ops!)
CREATE INDEX CONCURRENTLY idx_customers__slug_prefix
  ON core.customers (tenant_id, slug text_pattern_ops);
```

### Mandatory: Index Every Foreign Key in PostgreSQL
PostgreSQL does **not** automatically index referencing FK columns. Missing FK indexes cause:
- Sequential scans on child tables whenever a parent row is deleted or its PK is updated.
- Escalated locking / deadlocks under concurrent deletes.

```sql
-- Audit query: find unindexed foreign keys in PostgreSQL
SELECT
  c.conrelid::regclass AS table_name,
  c.conname AS fk_name,
  array_agg(a.attname ORDER BY u.ord) AS fk_columns
FROM pg_constraint c
CROSS JOIN LATERAL unnest(c.conkey) WITH ORDINALITY AS u(attnum, ord)
JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = u.attnum
WHERE c.contype = 'f'
  AND NOT EXISTS (
    SELECT 1
    FROM pg_index i
    WHERE i.indrelid = c.conrelid
      AND i.indisvalid
      AND (string_to_array(i.indkey::text, ' ')::int2[])[1:array_length(c.conkey, 1)] = c.conkey
  )
GROUP BY c.conrelid, c.conname
ORDER BY table_name;
```

---

## 3. MySQL 8.x Indexing Specifics

- **Clustered Index:** InnoDB stores table rows inside the Primary Key B+Tree. Range scans on PK are blazingly fast; secondary index lookups require a **bookmark lookup** back into the PK tree unless the query is fully covered by the secondary index (which implicitly includes the PK columns at the tail).
- **Functional Indexes (MySQL 8.0.13+):** Wrap expressions in double parentheses:
  ```sql
  CREATE INDEX idx_users__tenant_lower_email
    ON users (tenant_id, (LOWER(email)));
  ```
- **Multi-Valued Indexes (MySQL 8.0.17+):** Index JSON arrays with `CAST(... AS UNSIGNED ARRAY)`.
- **Invisible Indexes (Zero-Risk Drop Test):**
  ```sql
  -- Hide index from optimizer before dropping; instant rollback if latency regresses
  ALTER TABLE orders ALTER INDEX idx_orders__legacy INVISIBLE;
  -- Rollback:
  ALTER TABLE orders ALTER INDEX idx_orders__legacy VISIBLE;
  ```
- **Prefix Indexing:** For long `VARCHAR`/`TEXT` strings, index prefixes only when cardinality warrants it (`email(32)`), understanding prefix indexes cannot satisfy `ORDER BY` or covering scans.
- **Avoid `ALGORITHM=COPY`:** Create indexes online using `ALGORITHM=INPLACE, LOCK=NONE` (or `gh-ost` on heavily saturated replicas).

---

## 4. MongoDB 7+ Indexing Rules

- **Strict ESR Rule:** Equality -> Sort -> Range.
- **Default `_id` index** exists on every collection and cannot be dropped.
- **Multikey indexes:** Indexing array fields creates an entry per array element; you **cannot** create a compound index over two parallel array fields (`cannot index parallel arrays`).
- **Partial & TTL indexes:**
  ```javascript
  // Unique email only for non-deleted users within tenant
  db.users.createIndex(
    { tenantId: 1, emailNormalized: 1 },
    {
      name: "uq_tenant_email_active",
      unique: true,
      partialFilterExpression: { deletedAt: { $type: "null" } }
    }
  );

  // Auto-expire idempotency records after 24h (TTL background monitor runs every 60s)
  db.idempotency_keys.createIndex(
    { expiresAt: 1 },
    { name: "ttl_expiresAt", expireAfterSeconds: 0 }
  );
  ```
- **Wildcard indexes** for unpredictable tenant metadata schemas (`{ "metadata.$**": 1 }`), scoped carefully so you do not inflate RAM.
- **Index size discipline:** Active working-set indexes should fit completely in WiredTiger cache (~50% of RAM by default).

---

## 5. Safe Index Lifecycle (Create, Audit, Drop)

### Zero-Downtime Index Creation (PostgreSQL)
- **Never** run bare `CREATE INDEX` on production tables > 10k rows—it takes a `SHARE` lock blocking **all writes** (`INSERT`/`UPDATE`/`DELETE`).
- Always run `CREATE INDEX CONCURRENTLY` **outside** a transaction block (`BEGIN`/`COMMIT`).
- Always verify validity afterward! If `CONCURRENTLY` fails (e.g., unique violation or deadlock), it leaves behind an **`INVALID`** index that still slows down writes while never serving reads:
  ```sql
  SELECT indexrelid::regclass AS invalid_index
  FROM pg_index
  WHERE NOT indisvalid;

  -- Clean up and retry after fixing root cause:
  DROP INDEX CONCURRENTLY schema_name.invalid_index_name;
  ```

### Detecting Unused & Duplicate Indexes (PostgreSQL)
Run only after sufficient uptime (at least 1 full billing/reporting cycle—never drop monthly report indexes because they read `0` during a Tuesday check!):
```sql
SELECT
  s.schemaname,
  s.relname AS table_name,
  s.indexrelname AS index_name,
  s.idx_scan,
  pg_size_pretty(pg_relation_size(s.indexrelid)) AS index_size
FROM pg_stat_user_indexes s
JOIN pg_index i ON i.indexrelid = s.indexrelid
WHERE s.idx_scan = 0
  AND NOT i.indisunique
  AND NOT i.indisprimary
  AND pg_relation_size(s.indexrelid) > 1024 * 1024 -- > 1 MB
ORDER BY pg_relation_size(s.indexrelid) DESC;
```

### Safe Drop Protocol
1. Confirm `idx_scan = 0` on **primary AND all read replicas** over >= 30 days.
2. PostgreSQL: no native invisible index without HypoPG/extension tricks—document exact `CREATE INDEX CONCURRENTLY` DDL in the PR before running `DROP INDEX CONCURRENTLY`.
3. MySQL 8.x: mark `INVISIBLE` for 7–14 days, then `DROP INDEX`.
4. Never drop `UNIQUE` or PK constraints purely based on `idx_scan = 0`—they enforce data integrity on writes!

---

## 6. HOT Updates & Fillfactor (PostgreSQL)

When an `UPDATE` modifies **only non-indexed columns** and free space exists on the same heap page, PostgreSQL performs a **Heap-Only Tuple (HOT)** update—skipping all index writes entirely.
- Over-indexing destroys HOT updates.
- For update-heavy narrow tables (counters, job statuses, balances), set `fillfactor` to reserve per-page headroom:
  ```sql
  ALTER TABLE billing.account_balances SET (fillfactor = 70);
  ```
  Monitor `n_tup_upd` vs `n_tup_hot_upd` in `pg_stat_user_tables`.
