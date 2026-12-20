# MySQL 8.x (8.0 / 8.4 LTS) Production Standards

> **Scope:** InnoDB architecture, strict SQL mode, charset/collation, online DDL, replication hygiene, and performance tuning for MySQL 8.0 and 8.4 LTS.  
> **Note:** In MySQL 8.4 LTS, `mysql_native_password` is disabled by default; standardize on `caching_sha2_password` with TLS.

---

## 1. Mandatory Server Configuration (`my.cnf`)

```ini
[mysqld]
# Character Set & Timezone
character_set_server       = utf8mb4
collation_server           = utf8mb4_0900_ai_ci
default_time_zone          = '+00:00'

# Strict Correctness (NO silent truncation, NO '0000-00-00' dates!)
sql_mode                   = STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION,ONLY_FULL_GROUP_BY
explicit_defaults_for_timestamp = ON

# InnoDB Memory & Durability (ACID-safe defaults)
innodb_buffer_pool_size    = 70% of dedicated RAM   # Check resident memory headroom
innodb_buffer_pool_instances = 8                    # When pool >= 8GB
innodb_redo_log_capacity   = 4G                     # MySQL 8.0.30+ replaces log_file_size/files_in_group
innodb_flush_log_at_trx_commit = 1                  # Durable commits (NEVER 0/2 for billing)
innodb_flush_method        = O_DIRECT
innodb_file_per_table      = ON
innodb_print_all_deadlocks = ON
innodb_lock_wait_timeout   = 5                      # Fast failure instead of 50s pileup

# Binary Logging & GTID Replication
server_id                  = 1                      # Unique integer per node
log_bin                    = mysql-bin
binlog_format              = ROW
binlog_row_image           = FULL                   # MINIMAL breaks some CDC tools; FULL is safest
binlog_expire_logs_seconds = 604800                 # 7 days (match backup/CDC SLA)
sync_binlog                = 1                      # Crash-safe binlog (pair with flush_log=1)
gtid_mode                  = ON
enforce_gtid_consistency   = ON

# Observability & Safety
slow_query_log             = ON
long_query_time            = 0.25
log_queries_not_using_indexes = OFF                 # Too noisy on tiny lookup tables
max_execution_time         = 30000                  # 30s SELECT timeout (ms)
require_secure_transport   = ON                     # Enforce TLS
local_infile               = OFF                    # Block client arbitrary file read
```

---

## 2. InnoDB Rules & Schema Idioms

### Primary Keys & Clustered Index
- Every table **must** have an explicit `PRIMARY KEY`. Without one, InnoDB silently creates a hidden 6-byte global mutex-contended `DB_ROW_ID`, tanking write concurrency.
- Keep PK narrow:
  - `BIGINT UNSIGNED AUTO_INCREMENT` (8 bytes) for internal/append tables.
  - `BINARY(16)` storing `UUID_TO_BIN(uuid, 1)` (swap flag moves timestamp bits first for UUIDv1) or app-generated **UUIDv7** bytes in big-endian order for random-write elimination.
- **Never** use `CHAR(36)` UUID PKs—every secondary index appends the PK value!

### Strings, Collations & Booleans
- Always `utf8mb4` (never legacy `utf8` which is 3-byte `utf8mb3` and crashes on emoji/4-byte CJK).
- `utf8mb4_0900_ai_ci` is accent-insensitive and case-insensitive. For exact tokens/codes/API prefixes/IDs, specify `COLLATE utf8mb4_0900_bin` or `utf8mb4_bin` so `'abc' != 'ABC'`.
- `DATETIME(6)` (always UTC) instead of `TIMESTAMP` (32-bit epoch overflow in 2038!).
- `DECIMAL(20, 4)` or `BIGINT` minor units for currency—never `FLOAT`/`DOUBLE`.

### Table DDL Template
```sql
CREATE TABLE invoices (
  id              BINARY(16)    NOT NULL,
  tenant_id       BINARY(16)    NOT NULL,
  customer_id     BINARY(16)    NOT NULL,
  invoice_number  VARCHAR(64)   CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_bin NOT NULL,
  currency_code   CHAR(3)       CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  status          VARCHAR(32)   NOT NULL DEFAULT 'draft',
  subtotal_minor  BIGINT        NOT NULL DEFAULT 0,
  tax_minor       BIGINT        NOT NULL DEFAULT 0,
  total_minor     BIGINT        NOT NULL DEFAULT 0,
  due_date        DATE          NOT NULL,
  created_at      DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at      DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (id),
  UNIQUE KEY uq_invoices__tenant_id_id (tenant_id, id),
  UNIQUE KEY uq_invoices__tenant_id_number (tenant_id, invoice_number),
  KEY idx_invoices__tenant_status_due (tenant_id, status, due_date),
  CONSTRAINT fk_invoices__customer
    FOREIGN KEY (tenant_id, customer_id) REFERENCES customers (tenant_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT ck_invoices__status
    CHECK (status IN ('draft', 'issued', 'partially_paid', 'paid', 'void', 'uncollectible')),
  CONSTRAINT ck_invoices__total_math
    CHECK (total_minor = subtotal_minor + tax_minor AND total_minor >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
```
> **Reminder:** MySQL 8.0.16+ actually enforces `CHECK` constraints (earlier 5.7 versions silently parsed and ignored them).

---

## 3. Online DDL & Schema Change Algorithms

Always specify `ALGORITHM` and `LOCK` explicitly so MySQL **errors out immediately** rather than silently falling back to a table-locking `COPY`!

| Operation | MySQL 8.0.29+ / 8.4 | Syntax | Risk |
|---|---|---|---|
| Add/drop column (nullable or constant default) | `INSTANT` (metadata only!) | `ALGORITHM=INSTANT` | Max 64 instant row-version changes before rebuild needed |
| Add secondary index | `INPLACE, LOCK=NONE` | `ALGORITHM=INPLACE, LOCK=NONE` | Builds online; monitor replication lag |
| Drop secondary index | `INPLACE, LOCK=NONE` | `ALGORITHM=INPLACE, LOCK=NONE` | Test with `INVISIBLE` first |
| Rename column | `INSTANT` / `INPLACE` | `RENAME COLUMN old TO new` | App expand-contract still required! |
| Change column data type / `VARCHAR` across 255B length prefix | `COPY` (blocks writes!) | **Use `gh-ost` or `pt-online-schema-change`** | High outage risk if run natively |
| Add `NOT NULL` / `CHECK` / `FOREIGN KEY` on huge table | Rebuilds or locks | **`gh-ost`** (triggerless) preferred | Blocks concurrent DML if run natively |

### Crucial MySQL Gotcha: Implicit DDL Commits
MySQL **cannot roll back DDL**. Every `CREATE`, `ALTER`, `DROP`, or `TRUNCATE` implicitly issues `COMMIT` before and after execution. Design every migration step to be individually safe and idempotent.

### `gh-ost` Standard Pattern (Triggerless Online Schema Change)
```bash
gh-ost \
  --user="prod_migrator" \
  --ask-pass \
  --host="db-writer.internal" \
  --database="app_prod" \
  --table="orders" \
  --alter="ADD COLUMN tax_jurisdiction VARCHAR(32) NULL, ADD INDEX idx_orders__tax_jur (tenant_id, tax_jurisdiction)" \
  --throttle-control-replicas="db-replica-1.internal,db-replica-2.internal" \
  --max-lag-millis=1500 \
  --max-load="Threads_running=40" \
  --critical-load="Threads_running=120" \
  --cut-over=default \
  --exact-rowcount \
  --concurrent-rowcount \
  --execute
```

---

## 4. Locking, Gap Locks & Deadlocks

- **Default `REPEATABLE READ`** takes **next-key locks** (record + gap before record) on range queries and non-unique lookups with `FOR UPDATE` / `UPDATE` / `DELETE`. Two workers inserting distinct rows into the same gap can **deadlock**!
- **For high-concurrency SaaS OLTP:** consider setting `transaction_isolation = 'READ-COMMITTED'` (requires `binlog_format = ROW`, which is already default). Under `READ COMMITTED`, InnoDB releases non-matching row locks immediately and disables gap locking (except FK checks and duplicate-key checks).
- **Avoid `LOCK TABLES` / `FLUSH TABLES WITH READ LOCK`** on live primary nodes.
- **Inspect locks & waits:**
  ```sql
  SELECT * FROM performance_schema.data_lock_waits;
  SHOW ENGINE INNODB STATUS\G
  ```

---

## 5. JSON & Generated Columns

- MySQL `JSON` columns are stored in a compact binary format and support partial in-place updates via `JSON_SET`/`JSON_REPLACE`.
- You **cannot** directly B-tree index a `JSON` column—create a **functional index** or **VIRTUAL generated column** and index that:
  ```sql
  ALTER TABLE events
    ADD COLUMN event_type VARCHAR(64)
      GENERATED ALWAYS AS (JSON_UNQUOTE(JSON_EXTRACT(payload, '$.type'))) VIRTUAL,
    ADD INDEX idx_events__tenant_type (tenant_id, event_type),
    ALGORITHM=INPLACE, LOCK=NONE;
  ```
- Note: MySQL **does not** have Row-Level Security (RLS) like PostgreSQL. Enforce tenant isolation strictly via repository/ORM query scoping + views (`SQL SECURITY INVOKER`) where applicable, and composite `(tenant_id, id)` FKs.

---

## 6. Operational Traps to Avoid

- **`utf8mb4` + `VARCHAR(255)` index limits:** In `utf8mb4`, 1 char can be 4 bytes; InnoDB max single-column index prefix is 3,072 bytes (`768` chars). Never index unbounded `VARCHAR(1000)`.
- **Large `DELETE` transactions:** Deleting 5M rows in one statement bloats the undo log and causes massive replica lag. Delete in chunks of 1,000–5,000 rows by PK range with small sleeps, or use partitioned `DROP PARTITION`.
- **`ORDER BY RAND()`:** Full table sort; never use in production.
- **Unparameterized `LIMIT`/`OFFSET`:** Always enforce max page size and use keyset pagination `(created_at, id) < (?, ?)`.
- **Disabled strict mode or `ONLY_FULL_GROUP_BY`:** Allows silent data corruption and nondeterministic aggregate results.
- **Query Cache:** Removed in MySQL 8.0—use Redis for application caching.
