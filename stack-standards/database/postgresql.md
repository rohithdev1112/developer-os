# PostgreSQL Stack Standard

> **Authority:** Inherits [base-contract.md](../../.ai/standards/base-contract.md), [Standards Index](../../.ai/standards/README.md), and [AGENTS.md](../../AGENTS.md).  
> **Scope:** PostgreSQL 16 / 17 production OLTP system of record for multi-tenant SaaS, CRM, ERP, and billing workloads.  
> **Canonical Refs:** [postgresql.md](../../.ai/database/postgresql.md) · [database-standards.md](../../.ai/standards/database-standards.md) · [multi-tenancy-rls.md](../../.ai/database/multi-tenancy-rls.md) · [schema-design.md](../../.ai/database/schema-design.md) · [indexing.md](../../.ai/database/indexing.md) · [expand-contract.md](../../.ai/database/expand-contract.md) · [database rule](../../.ai/rules/database.md)

---

## 1. Folder Structure

```text
database/
├── config/
│   ├── postgresql.conf.prod            # Baseline OLTP config template (WAL, timeouts, stats)
│   ├── pg_hba.conf.template            # TLS + SCRAM-SHA-256 auth policy
│   └── pgbouncer.ini.template          # Transaction pooling config
├── roles/
│   └── 000_roles_and_schemas.sql       # Bounded schemas + migrator/runtime/readonly roles
├── migrations/
│   ├── 202601010001__core_tenants.sql
│   ├── 202601010002__billing_invoices.sql
│   └── 202601020001__idx_invoices_concurrent.sql
├── policies/
│   └── rls/                            # Declarative tenant Row-Level Security policies
├── views/                              # security_invoker = true reporting views
├── seeds/
│   ├── reference/                      # Idempotent static reference data
│   └── dev/                            # Non-production synthetic fixtures ONLY
├── scripts/
│   ├── explain-check/                  # Critical query plan regression definitions
│   └── backfill/                       # Resumable batched backfill scripts
└── docs/
    ├── erd.md                          # Schema & bounded-context ownership map
    └── retention-policy.md             # Partitioning, archival & GDPR erasure rules
```

- Database objects `MUST` be grouped into bounded domain schemas (`core`, `billing`, `audit`) rather than dumping all tables into `public`.
- Migrations `MUST` be immutable once merged, numbered sequentially with timestamp prefixes, and run non-blocking operations outside multi-statement DDL transactions where PostgreSQL requires it (e.g., `CREATE INDEX CONCURRENTLY`).

---

## 2. Naming Convention

| Object | Convention | Example Pattern |
|---|---|---|
| Schemas | Singular lowercase domain noun | `core`, `billing`, `audit` |
| Tables | `snake_case`, plural nouns | `billing.invoice_lines` |
| Columns | `snake_case`, singular, explicit units | `total_minor`, `issued_at`, `is_active` |
| Roles | `<app>_<purpose>` | `app_migrator`, `app_runtime`, `app_readonly` |
| Primary / Foreign keys | `pk_<table>`, `fk_<table>__<ref>` | `fk_invoices__customer` |
| Unique / Secondary indexes | `uq_<table>__<cols>`, `idx_<table>__<cols>` | `idx_invoices__tenant_status_due` |
| Check constraints | `ck_<table>__<rule>` | `ck_invoices__total_math` |
| RLS policies | `pol_<table>__<scope>_<op>` | `pol_invoices__tenant_isolation` |
| Views | `v_<purpose>` | `billing.v_open_invoices` |

- Identifiers `MUST` stay ASCII lowercase `snake_case`, <= 63 bytes (PostgreSQL truncation limit), and never require double-quoting (see [naming.md](../../.ai/database/naming.md)).

---

## 3. Architecture

- **Schema & role separation:** Lock down `public` (`REVOKE CREATE` / `ALL` from `PUBLIC`). Separate `app_migrator` (owns schema/runs DDL in CI), `app_runtime` (`NOBYPASSRLS`, DML only), and `app_readonly` (BI/analytics). Application traffic `MUST NEVER` connect as superuser or table owner.
- **Row-Level Security (RLS):** Every multi-tenant table `MUST` enable and force RLS, scoping rows via transaction-local session context (`SET LOCAL`) inside explicit transactions so PgBouncer transaction pooling cannot leak tenant state across requests per [multi-tenancy-rls.md](../../.ai/database/multi-tenancy-rls.md).
- **Safe views:** Views (PG 15+) `MUST` set `security_invoker = true` so callers do not silently inherit the view owner's privileges and bypass RLS.
- **Keys & types:** Prefer UUIDv7 or `BIGINT GENERATED ALWAYS AS IDENTITY` PKs; `TIMESTAMPTZ` (UTC) everywhere (never naive `TIMESTAMP`); `TEXT` over arbitrary `VARCHAR(N)` unless a strict domain check is required (with `CHECK (length(...) <= N)`); `BIGINT` minor units or `NUMERIC` for currency (never `REAL`/`DOUBLE PRECISION`).
- **Database constraints:** Enforce `NOT NULL`, `UNIQUE`, `FOREIGN KEY` (composite `(tenant_id, id)` on multi-tenant graphs), and `CHECK` constraints at the database layer.
- **Zero-downtime migrations:** Always execute expand-contract rollouts per [expand-contract.md](../../.ai/database/expand-contract.md): build indexes `CONCURRENTLY`, add constraints/FKs as `NOT VALID` then `VALIDATE CONSTRAINT` in a separate step, and keep `lock_timeout` short (e.g., 2-5 s) so queued DDL cannot stall production reads/writes.
- **WAL & durability:** Keep `synchronous_commit = on` for all billing/financial/ledger writes; use `wal_compression = zstd`, `wal_level = replica` (or `logical` for CDC), and explicit `checkpoint_completion_target`.
- **Append-only audit & ledger:** Grant `app_runtime` only `INSERT, SELECT` on `audit.*` and posted double-entry ledger tables; enforce immutability via permissions and triggers per [double-entry-ledger.md](../../.ai/database/double-entry-ledger.md) and [auditing.md](../../.ai/database/auditing.md).

Cross-references: [migrations.md](../../.ai/database/migrations.md) · [transactions.md](../../.ai/database/transactions.md) · [replication-ha.md](../../.ai/database/replication-ha.md) · [data-retention-gdpr.md](../../.ai/database/data-retention-gdpr.md)

---

## 4. Security Rules

- **Authentication & transport:** Require TLS (`ssl = on`) and `scram-sha-256` in `pg_hba.conf`; `trust` and `md5` auth are forbidden outside ephemeral local dev containers.
- **No superuser / `BYPASSRLS` at runtime:** Runtime roles `MUST` carry `NOBYPASSRLS`, `NOSUPERUSER`, `NOCREATEDB`, `NOCREATEROLE`, and zero DDL rights.
- **Parameterized queries only:** Bind every external value; never interpolate identifiers or SQL fragments without strict server-side allow-listing per [sql-injection.md](../../.ai/security/sql-injection.md).
- **Safe `SECURITY DEFINER`:** Avoid `SECURITY DEFINER` functions; when unavoidable, pin an explicit safe `search_path`, revoke `EXECUTE` from `PUBLIC`, and review as privileged security code.
- **Audit logging:** Preload `pgaudit` for DDL, role changes, and sensitive table access; redact PII/secrets before exporting logs per [security.md](../../.ai/database/security.md).
- **Network & encryption:** Restrict PostgreSQL to private networks only; encrypt volumes, WAL archives, and backups at rest with managed KMS keys.
- **Extensions allow-list:** Install only reviewed, pinned extensions required by the workload; forbid untrusted dynamic extension loads.

---

## 5. Performance Rules

- **Connection pooling:** Place PgBouncer (transaction mode) or managed equivalent in front of PostgreSQL so high replica counts never exhaust backend processes or blow up `work_mem` memory usage per [connection-pooling.md](../../.ai/database/connection-pooling.md).
- **Session safety timeouts:** Configure `lock_timeout`, `idle_in_transaction_session_timeout`, `statement_timeout`, and (PG 17+) `transaction_timeout` globally, raising limits only on dedicated migrator/analytics roles.
- **OLTP tuning:** Set `shared_buffers` (~25% RAM, capped pragmatically), `effective_cache_size` (~75% RAM), conservative per-node `work_mem`, NVMe-appropriate `random_page_cost` (e.g., 1.1), and disable `jit` globally for short OLTP queries.
- **MVCC & autovacuum hygiene:** Tune per-table autovacuum scale factors and thresholds downward on high-churn tables (queues, sessions, balances); monitor dead tuples, table bloat, and wraparound XID age (`pg_stat_user_tables`).
- **Index discipline:** Index every foreign key, lead multi-tenant composites with `tenant_id`, use partial indexes for sparse hot subsets (e.g., active/pending rows), and use GIN indexes for `JSONB`/full-text filters (avoid over-indexing write-heavy tables).
- **Observability:** Enable `pg_stat_statements`, `log_min_duration_statement`, `log_lock_waits`, `log_checkpoints`, `log_temp_files`, and `log_autovacuum_min_duration`.
- **Pagination & batches:** Use keyset pagination over deep `OFFSET`; chunk bulk updates/deletes to avoid massive WAL spikes and autovacuum starvation; partition time-series/audit tables by range for fast drops.

Cross-references: [query-optimization.md](../../.ai/database/query-optimization.md) · [indexing.md](../../.ai/database/indexing.md)

---

## 6. Testing Rules

- Migrations `MUST` apply cleanly from scratch and upgrade from the previous production snapshot on real PostgreSQL 16/17 containers with `app_runtime` (`NOBYPASSRLS`) role semantics tested.
- RLS isolation suites `MUST` execute Tenant A vs Tenant B read, insert, update, delete, and missing-context queries confirming zero rows leak and cross-tenant writes fail.
- Critical queries `MUST` pass `EXPLAIN (ANALYZE, BUFFERS)` verification confirming expected index scans, low buffer hits, and absence of unintended sequential scans or temp-file spills.
- Backup/PITR drills `MUST` periodically replay WAL archives into an isolated target verifying RPO/RTO compliance per [backup.md](../../.ai/database/backup.md).
- Lock-timeout and invalid/concurrent index failure paths `SHOULD` be exercised in staging before large-table migrations.

Cross-references: [checklist.md](../../.ai/database/checklist.md) · [testing-standards.md](../../.ai/standards/testing-standards.md)

---

## 7. Code Review Checklist

- [ ] Objects placed in bounded domain schema (`core`, `billing`, `audit`), not `public`.
- [ ] `ENABLE` + `FORCE ROW LEVEL SECURITY` with explicit policy defined on every multi-tenant table.
- [ ] Views declare `security_invoker = true`; no accidental owner-privilege RLS bypass.
- [ ] `TIMESTAMPTZ` used for timestamps; `BIGINT` minor units or `NUMERIC` for money; explicit `NOT NULL`/`UNIQUE`/`FK`/`CHECK` constraints.
- [ ] Every foreign key indexed; multi-tenant composite indexes lead with `tenant_id`; large-table indexes built `CONCURRENTLY`.
- [ ] Constraints/FKs on existing large tables added `NOT VALID`, validated separately under bounded `lock_timeout`.
- [ ] Tenant context applied strictly with `SET LOCAL` inside transaction (PgBouncer safe).
- [ ] `EXPLAIN (ANALYZE, BUFFERS)` plan reviewed for new/modified hot queries.

---

## 8. Common Mistakes

| Mistake | Impact | Required Prevention |
|---|---|---|
| Using `SET` instead of `SET LOCAL` with PgBouncer | Tenant context bleeds onto next pooled client request | Always scope session GUCs with `SET LOCAL` inside a transaction |
| Omitting `security_invoker = true` on views | View runs as owner and silently bypasses caller RLS | Always specify `security_invoker = true` on PG 15+ views |
| Connecting app as table owner or `BYPASSRLS` role | RLS policies silently skipped on every query | Separate `app_migrator` from `NOBYPASSRLS` `app_runtime` |
| Adding `NOT NULL` / `CHECK` / index blocking locks | DDL waits pile up and stall all traffic behind lock queue | Use `CONCURRENTLY`, `NOT VALID` + `VALIDATE`, short `lock_timeout` |
| Leaving `jit = on` for pure OLTP | Compilation overhead adds tens of ms to fast queries | Disable `jit` globally; enable per analytics session only |
| Unbounded `work_mem` with high `max_connections` | Multi-sort queries trigger Linux OOM killer | Deploy PgBouncer and size `work_mem` conservatively |
| Leaving `idle in transaction` sessions open | Blocks autovacuum, bloats tables, risks XID wraparound | Set `idle_in_transaction_session_timeout` + PG 17 `transaction_timeout` |

---

## 9. AI Instructions

1. `MUST` inspect existing schemas, RLS policies, `../../.ai/database/postgresql.md`, and `../../.ai/database/multi-tenancy-rls.md` before writing DDL or queries.
2. `MUST` target PostgreSQL 16/17 conventions (`TIMESTAMPTZ`, `IDENTITY`/UUIDv7, `BIGINT`/`NUMERIC` money, `security_invoker = true`, `NOBYPASSRLS` runtime role).
3. `MUST NOT` propose superuser runtime grants, `SECURITY DEFINER` without pinned `search_path`, naive `TIMESTAMP`, `FLOAT` currency, or blocking table rewrites on large tables.
4. `MUST` ensure every multi-tenant table includes `tenant_id`, composite FKs, RLS policies, and `SET LOCAL` transaction guidance.
5. `MUST` split breaking schema changes into expand-contract steps using `CONCURRENTLY`, `NOT VALID`, and explicit `lock_timeout`.
6. `MUST` include `EXPLAIN (ANALYZE, BUFFERS)` verification steps and cross-tenant RLS test cases with every schema/query change.

---

## 10. Production Checklist

- [ ] TLS enforced, `scram-sha-256` active, `public` schema locked down, and role separation (`migrator` / `runtime` / `readonly`) verified.
- [ ] `FORCE ROW LEVEL SECURITY` confirmed on every multi-tenant table and tested with `NOBYPASSRLS` role.
- [ ] PgBouncer (or equivalent) configured in transaction mode; app uses `SET LOCAL` inside transactions.
- [ ] `lock_timeout`, `statement_timeout`, `idle_in_transaction_session_timeout`, and (PG 17+) `transaction_timeout` configured.
- [ ] `pg_stat_statements`, `pgaudit`, slow-query logs, lock-wait alerts, replication lag, dead-tuple, and XID wraparound alerts live.
- [ ] `synchronous_commit = on` confirmed for billing/financial primaries; `jit = off` for OLTP.
- [ ] Continuous WAL archiving + automated encrypted backups verified via recent PITR restore drill.
- [ ] Autovacuum thresholds tuned for top high-churn tables and verified under load.
