# MySQL Stack Standard

> **Authority:** Inherits [base-contract.md](../../.ai/standards/base-contract.md), [Standards Index](../../.ai/standards/README.md), and [AGENTS.md](../../AGENTS.md).  
> **Scope:** MySQL 8.0 / 8.4 LTS production OLTP schemas, InnoDB tuning, online DDL, replication hygiene, and secure operations.  
> **Canonical Refs:** [mysql.md](../../.ai/database/mysql.md) · [database-standards.md](../../.ai/standards/database-standards.md) · [schema-design.md](../../.ai/database/schema-design.md) · [naming.md](../../.ai/database/naming.md) · [indexing.md](../../.ai/database/indexing.md) · [migrations.md](../../.ai/database/migrations.md) · [expand-contract.md](../../.ai/database/expand-contract.md) · [database rule](../../.ai/rules/database.md)

---

## 1. Folder Structure

```text
database/
├── config/
│   ├── my.cnf.prod                     # Baseline server config template (strict, InnoDB, GTID)
│   └── my.cnf.replica                  # Read-replica specific overrides
├── migrations/
│   ├── 202601010001__create_tenants.sql
│   ├── 202601010002__create_customers.sql
│   └── 202601020001__add_tax_jurisdiction_expand.sql
├── online-ddl/
│   └── gh-ost-runbooks/                # Triggerless alter specs & throttle thresholds
├── views/                              # SQL SECURITY INVOKER reporting views
├── seeds/
│   ├── reference/                      # Deterministic lookup data (ISO currencies, countries)
│   └── dev/                            # Non-production synthetic seed fixtures ONLY
├── scripts/
│   ├── explain-check/                  # Critical query plan regression specs
│   └── backfill/                       # Resumable PK-range chunked backfill scripts
└── docs/
    ├── erd.md                          # Bounded-context table ownership map
    └── retention-policy.md             # Archival, partitioning & GDPR erasure rules
```

- Every migration file `MUST` be ordered lexicographically with timestamp prefix, describe one cohesive schema step, and stay immutable once merged to main.
- Production credentials, dumps, and real customer exports `MUST NOT` be committed anywhere in `database/`.

---

## 2. Naming Convention

| Object | Convention | Example Pattern |
|---|---|---|
| Databases & tables | `snake_case`, plural table nouns | `app_prod`, `invoice_lines` |
| Columns | `snake_case`, singular nouns, unit/state suffix | `total_minor`, `due_date`, `is_active` |
| Primary key | `id` (explicit on every InnoDB table) | `id` |
| Foreign keys | `<referenced_singular>_id` + `fk_<table>__<ref>` | `fk_invoices__customer` |
| Unique indexes | `uq_<table>__<cols>` | `uq_invoices__tenant_id_number` |
| Secondary indexes | `idx_<table>__<cols>` | `idx_invoices__tenant_status_due` |
| Check constraints | `ck_<table>__<rule>` | `ck_invoices__total_math` |
| Views | `v_<purpose>` | `v_open_invoices` |
| Timestamps | UTC `DATETIME(6)` with `_at` suffix | `created_at`, `updated_at` |

- Identifiers `MUST` remain ASCII lowercase `snake_case`, <= 64 characters, and avoid MySQL reserved words (see [naming.md](../../.ai/database/naming.md)).

---

## 3. Architecture

- **Engine & strict mode:** All tables `MUST` use `InnoDB`. Server `sql_mode` `MUST` enforce `STRICT_TRANS_TABLES`, `NO_ZERO_IN_DATE`, `NO_ZERO_DATE`, `ERROR_FOR_DIVISION_BY_ZERO`, `NO_ENGINE_SUBSTITUTION`, and `ONLY_FULL_GROUP_BY`.
- **Charset & timezone:** Default server/table charset `MUST` be `utf8mb4` (never legacy 3-byte `utf8mb3`) with `utf8mb4_0900_ai_ci` for natural text and `utf8mb4_0900_bin` (or `ascii_bin`) for case-sensitive tokens, codes, and identifiers. Default server timezone `MUST` be `+00:00`.
- **Explicit narrow primary keys:** Every InnoDB table `MUST` declare a narrow explicit `PRIMARY KEY` (`BIGINT UNSIGNED AUTO_INCREMENT` or big-endian timestamp-ordered `BINARY(16)` UUIDv7). `CHAR(36)` UUID PKs are forbidden because every secondary index duplicates the PK.
- **Temporal & monetary types:** Use `DATETIME(6)` UTC (never 32-bit epoch `TIMESTAMP`, which overflows in 2038). Store money in `BIGINT` minor units or `DECIMAL(20, 4)`, never `FLOAT`/`DOUBLE`.
- **Database-enforced invariants:** Declare `NOT NULL`, `UNIQUE`, `FOREIGN KEY`, and `CHECK` (enforced in MySQL 8.0.16+) constraints directly in DDL, including composite `(tenant_id, id)` unique keys and FKs to prevent cross-tenant references.
- **No native RLS:** MySQL lacks Row-Level Security; tenant isolation `MUST` be enforced via mandatory repository tenant scoping, composite `(tenant_id, id)` keys, and `SQL SECURITY INVOKER` views where views exist.
- **Durability & HA:** Production primaries `MUST` run `ROW` binlog format, `FULL` row image, `sync_binlog = 1`, `innodb_flush_log_at_trx_commit = 1`, GTID mode enabled, and `enforce_gtid_consistency = ON`.
- **Zero-downtime DDL:** MySQL implicitly commits DDL before and after execution (cannot roll back). Always specify explicit `ALGORITHM` and `LOCK` (`INSTANT` or `INPLACE, LOCK=NONE`) so unsafe alters fail fast; use triggerless online schema change tooling (`gh-ost` / `pt-online-schema-change`) for rebuilds, type changes, or large-table constraints per [expand-contract.md](../../.ai/database/expand-contract.md).
- **Isolation level:** Prefer `READ-COMMITTED` (with `ROW` binlog) for high-concurrency OLTP to eliminate unnecessary gap-lock deadlocks unless repeatable snapshot reads are explicitly required.

Cross-references: [transactions.md](../../.ai/database/transactions.md) · [replication-ha.md](../../.ai/database/replication-ha.md) · [double-entry-ledger.md](../../.ai/database/double-entry-ledger.md) · [soft-delete.md](../../.ai/database/soft-delete.md)

---

## 4. Security Rules

- **Auth & transport:** Standardize on `caching_sha2_password` (mandatory baseline in MySQL 8.4 LTS where `mysql_native_password` is disabled by default), enforce `require_secure_transport = ON`, and disable `local_infile = OFF`.
- **Least-privilege roles:** Application runtime users `MUST NOT` hold `SUPER`, `DROP`, `ALTER`, `FILE`, `PROCESS`, or `GRANT` privileges. Separate `migrator`, `runtime`, and `readonly` accounts per [security.md](../../.ai/database/security.md).
- **Parameterized queries only:** Zero string interpolation in SQL; enforce prepared statements with emulated prepares disabled across all drivers per [sql-injection.md](../../.ai/security/sql-injection.md).
- **Encryption & backups:** Encrypt storage volumes, binlogs, and backups at rest with KMS-managed keys; restrict network access to private VPC/security groups with zero public database endpoints.
- **Audit & retention:** Log administrative access, DDL changes, and failed auth events; retain append-only financial/audit records and apply GDPR erasure/pseudonymization policies per [auditing.md](../../.ai/database/auditing.md) and [data-retention-gdpr.md](../../.ai/database/data-retention-gdpr.md).
- **Views safety:** Define views with explicit `SQL SECURITY INVOKER` unless a definer privilege escalation is intentionally reviewed and documented.

---

## 5. Performance Rules

- **Memory sizing:** Dedicated OLTP hosts `SHOULD` size `innodb_buffer_pool_size` to ~70% of RAM (with multiple instances when >= 8 GB), use `O_DIRECT` flush method, and configure `innodb_redo_log_capacity` to prevent checkpoint stalls.
- **Composite index order:** Lead composite indexes with equality predicates (`tenant_id` first in multi-tenant tables), followed by range/sort predicates; respect InnoDB's 3,072-byte single-column prefix limit under `utf8mb4`.
- **JSON indexing:** Never expect direct B-tree indexing on `JSON` columns; extract hot filter attributes via `VIRTUAL` generated columns or functional indexes and index those.
- **Lock & query guards:** Set `innodb_lock_wait_timeout` low (e.g., 5 s) and `max_execution_time` (e.g., 30 s) to fail fast instead of piling up worker threads. Enable `innodb_print_all_deadlocks = ON` and `slow_query_log = ON`.
- **Chunked mutations:** Bulk deletes/backfills `MUST` execute in bounded PK-range chunks (1,000-5,000 rows) with replica-lag throttling — or partition `DROP PARTITION` — never single multi-million-row transactions.
- **Keyset pagination:** Replace deep `OFFSET` scans with keyset seeks (`(created_at, id)` tuples); forbid `ORDER BY RAND()` and unbounded `SELECT *`.
- **Read offloading:** Route heavy analytics/BI queries to dedicated read replicas; cache hot read-heavy lookups in Redis (query cache was removed in MySQL 8.0).

Cross-references: [query-optimization.md](../../.ai/database/query-optimization.md) · [connection-pooling.md](../../.ai/database/connection-pooling.md) · [redis.md](../../.ai/database/redis.md)

---

## 6. Testing Rules

- Every migration `MUST` be tested forward against a production-shaped MySQL 8.0/8.4 container with strict SQL mode enabled matching prod `my.cnf`.
- Critical queries and new indexes `MUST` be verified via `EXPLAIN` / `EXPLAIN ANALYZE` asserting index usage, zero unexpected filesorts/full scans, and acceptable row estimates.
- Constraint tests `MUST` verify `CHECK`, `UNIQUE`, and composite tenant `FOREIGN KEY` violations fail closed at the DB layer.
- Backup/restore drills `MUST` periodically verify full + binlog Point-in-Time Recovery (PITR) into an isolated environment per [backup.md](../../.ai/database/backup.md).
- Deadlock and lock-wait concurrency tests `SHOULD` validate retry handling for high-contention writes (ledger, inventory, idempotency).

Cross-references: [checklist.md](../../.ai/database/checklist.md) · [testing-standards.md](../../.ai/standards/testing-standards.md)

---

## 7. Code Review Checklist

- [ ] Explicit narrow `PRIMARY KEY` (`BIGINT UNSIGNED` or `BINARY(16)` UUIDv7); no `CHAR(36)` PKs.
- [ ] `InnoDB`, `utf8mb4`, `DATETIME(6)` UTC (no `TIMESTAMP`), integer minor units or `DECIMAL` (no `FLOAT`/`DOUBLE`).
- [ ] Exact-match codes/tokens use binary collation (`utf8mb4_0900_bin` or `ascii_bin`).
- [ ] Composite `(tenant_id, id)` unique keys and foreign keys enforce tenant isolation at the schema layer.
- [ ] `ALTER TABLE` specifies explicit `ALGORITHM`/`LOCK`, or uses `gh-ost` for rebuilds/large tables; steps survive implicit DDL commit.
- [ ] Hot indexes prefixed by `tenant_id` and respect `utf8mb4` prefix limits; JSON filters use generated/functional indexes.
- [ ] Bulk deletes/backfills are chunked with lag throttling; queries use keyset pagination and explicit column lists.
- [ ] `EXPLAIN ANALYZE` evidence attached for new or modified hot-path queries.

---

## 8. Common Mistakes

| Mistake | Impact | Required Prevention |
|---|---|---|
| Using `CHAR(36)` UUID primary keys | Massive secondary-index bloat and random page splits | Store UUIDv7 as `BINARY(16)` or use `BIGINT UNSIGNED` |
| Assuming DDL is transactional | Partial failed migration leaves schema half-applied | Break migrations into idempotent single-step files |
| Running native `ALTER` without `ALGORITHM`/`LOCK` | Silent fallback to blocking table `COPY` outage | Require explicit `ALGORITHM`/`LOCK` or `gh-ost` |
| Using `TIMESTAMP` for future/due dates | 2038 overflow corrupts/rejects dates | Use `DATETIME(6)` normalized to UTC |
| Using legacy `utf8` (`utf8mb3`) | Fails on emoji and 4-byte CJK characters | Mandate `utf8mb4` server- and table-wide |
| Single giant `DELETE` / `UPDATE` batch | Undo-log bloat, row-lock storms, huge replica lag | Chunk by PK range (1k-5k rows) with lag throttling |
| Relying on `REPEATABLE READ` gap locks on OLTP | Surprise deadlocks on concurrent inserts | Evaluate `READ-COMMITTED` + retry logic |

---

## 9. AI Instructions

1. `MUST` inspect existing migrations, `../../.ai/database/mysql.md`, and `../../.ai/database/schema-design.md` before proposing DDL or queries.
2. `MUST` target MySQL 8.0/8.4 LTS InnoDB strict semantics (`utf8mb4`, `DATETIME(6)`, `CHECK` enforced, `caching_sha2_password`).
3. `MUST NOT` generate destructive drops, table-locking native alters on large tables, `CHAR(36)` PKs, `FLOAT` money columns, or unparameterized SQL.
4. `MUST` include composite `(tenant_id, id)` scoping, explicit constraint names, `ALGORITHM`/`LOCK` clauses, and keyset pagination guidance on every schema/query design.
5. `MUST` flag implicit DDL commit hazards and split breaking renames/removals into expand-contract deployment phases.
6. `MUST` state required `EXPLAIN ANALYZE` checks and replica-lag/rollback procedures when delivering migration plans.

---

## 10. Production Checklist

- [ ] Strict `sql_mode`, `utf8mb4`, UTC `+00:00`, `require_secure_transport = ON`, and `local_infile = OFF` verified live.
- [ ] Durability enabled (`sync_binlog = 1`, `innodb_flush_log_at_trx_commit = 1`, `binlog_format = ROW`, `binlog_row_image = FULL`, GTID on).
- [ ] Runtime DB user separated from migrator/admin; zero wildcard host grants or `mysql_native_password` accounts.
- [ ] Buffer pool, redo log capacity, lock-wait timeout, and `max_execution_time` tuned for instance class.
- [ ] Slow query log, deadlock logging, replication lag alerts, and disk/IOPS alerts wired to paging.
- [ ] Automated encrypted backups + binlog archiving active with recent verified PITR restore test.
- [ ] Connection pool caps aligned across all app replicas and background workers to stay well under `max_connections`.
- [ ] `gh-ost` throttle thresholds verified against healthy replica lag baselines prior to large DDL.
