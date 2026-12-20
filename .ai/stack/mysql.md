# Stack Blueprint: MySQL 8.x (InnoDB)

> **Purpose:** Production schema, transaction, indexing, and hardening standards for MySQL 8.x workloads (common with PHP/Laravel and legacy integrations).  
> **Rules:** [../rules/database.md](../rules/database.md) | **General SQL:** [sql.md](./sql.md).

---

## 1. Engine, Charset & Strict Mode (`MUST`)

- **Storage engine:** `InnoDB` exclusively (never `MyISAM`).
- **Charset / collation:** `utf8mb4` + `utf8mb4_0900_ai_ci` (full Unicode & emoji support; avoid legacy `utf8` which is 3-byte).
- **SQL mode:** Enable `STRICT_TRANS_TABLES,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION,ONLY_FULL_GROUP_BY` so invalid inserts/truncations fail loudly instead of silently corrupting data.
- **Session timezone:** Force `UTC` (`time_zone = '+00:00'`); store timestamps in `DATETIME(6)` (avoids `TIMESTAMP` Y2038 limit).

---

## 2. Canonical Table Design

```sql
CREATE TABLE invoices (
  id              BINARY(16) NOT NULL,                 -- UUIDv7 stored compactly (or CHAR(36) if required)
  tenant_id       BINARY(16) NOT NULL,
  customer_id     BINARY(16) NOT NULL,
  invoice_number  VARCHAR(64) NOT NULL,
  status          VARCHAR(24) NOT NULL,
  currency        CHAR(3) NOT NULL,
  subtotal_minor  BIGINT NOT NULL,
  tax_minor       BIGINT NOT NULL,
  total_minor     BIGINT NOT NULL,
  version         INT UNSIGNED NOT NULL DEFAULT 1,
  due_date        DATE NOT NULL,
  created_at      DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at      DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (id),
  UNIQUE KEY uq_invoices_tenant_number (tenant_id, invoice_number),
  KEY idx_invoices_tenant_status_created (tenant_id, status, created_at, id),
  CONSTRAINT ck_invoices_status CHECK (status IN ('draft', 'issued', 'partially_paid', 'paid', 'void')),
  CONSTRAINT ck_invoices_totals CHECK (subtotal_minor >= 0 AND tax_minor >= 0 AND total_minor = subtotal_minor + tax_minor),
  CONSTRAINT fk_invoices_customer FOREIGN KEY (tenant_id, customer_id) REFERENCES customers (tenant_id, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
```

---

## 3. MySQL 8.x Gotchas & Operational Rules

- **Implicit DDL commits:** Unlike PostgreSQL, DDL statements (`ALTER TABLE`, `CREATE TABLE`) auto-commit in MySQL — design migrations to be idempotent/resumable and use `ALGORITHM=INSTANT` / `ALGORITHM=INPLACE, LOCK=NONE` or `gh-ost` / `pt-online-schema-change` on hot large tables.
- **No `BOOLEAN` or `UUID` native types:** Use `TINYINT(1)` for booleans and `BINARY(16)` (`UUID_TO_BIN(uuid, 1)` for time-ordered swap) for compact B-tree-friendly UUID primary keys.
- **Clustered PK impact:** Every secondary index stores the primary key; keep PK narrow (`BINARY(16)` or `BIGINT UNSIGNED`) to avoid bloating indexes.
- **Isolation level:** Default `REPEATABLE READ` uses gap locks — keep transactions short, order locked rows consistently (`ORDER BY id`) to minimize deadlocks, and add retry logic for error `1213` (deadlock) / `1205` (lock wait timeout).
- **Explicit soft-delete uniqueness:** MySQL lacks partial indexes; use a generated virtual/stored column (`active_email VARCHAR(254) AS (IF(deleted_at IS NULL, email, NULL))`) with a `UNIQUE KEY`.
- **Diagnostics:** Use `EXPLAIN ANALYZE` (MySQL 8.0.18+) and `performance_schema` digest tables; enforce encrypted TLS connections and least-privilege app user (no `DROP`/`ALTER` grants at runtime).
