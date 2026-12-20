# Database Production Readiness & PR Review Checklist

> **Usage:** Gate every schema PR, migration, query optimization, and production database launch against this checklist. Any unchecked **`[BLOCKER]`** item blocks merge or release.

---

## 1. Schema & Naming Review

- [ ] **`[BLOCKER]`** All identifiers follow [naming.md](./naming.md) (lowercase ASCII `snake_case`, <= 63 chars, no reserved words, no quoting required, explicit constraint/index names).
- [ ] **`[BLOCKER]`** Correct types used: `TIMESTAMPTZ` (UTC), `BIGINT` minor units or `NUMERIC`/`DECIMAL` for money (zero floats!), `JSONB` (PG), `utf8mb4` + `DATETIME(6)` + `BINARY(16)` UUID PKs (MySQL).
- [ ] **`[BLOCKER]`** Database-layer invariants declared: `NOT NULL`, `PRIMARY KEY`, `UNIQUE`, `CHECK` (status enums, non-negative quantities, currency ISO regex), `FOREIGN KEY` with explicit `ON DELETE` rule.
- [ ] **`[BLOCKER]`** Multi-tenant tables enforce **composite `(tenant_id, id)` UNIQUE & composite foreign keys** so cross-tenant linking is impossible.
- [ ] Soft-delete (`deleted_at TIMESTAMPTZ`) used **only** where Trash/Undo is required (not on join tables, ephemeral records, or immutable ledgers); partial unique index (`WHERE deleted_at IS NULL` in PG / virtual marker in MySQL) prevents active duplicates.
- [ ] Volatile/high-churn columns separated from wide core entity tables where MVCC bloat risk exists.
- [ ] Partitioning evaluated for tables expected to exceed 100M rows or requiring fast retention drops.

---

## 2. Multi-Tenancy, RLS & Financial Integrity

- [ ] **`[BLOCKER]`** PostgreSQL: Every table containing `tenant_id` has **`ENABLE ROW LEVEL SECURITY`**, **`FORCE ROW LEVEL SECURITY`**, `AS RESTRICTIVE` tenant policy using `NULLIF(current_setting('app.current_tenant_id', true), '')::uuid` wrapped in `(SELECT ...)`, and `app_runtime` role has `NOBYPASSRLS`.
- [ ] **`[BLOCKER]`** Tenant context is set via parameterized **`set_config('app.current_tenant_id', $1, true)`** inside an explicit transaction (PgBouncer-safe; never bare `SET`).
- [ ] **`[BLOCKER]`** Views declare **`WITH (security_invoker = true)`** (PG 15+).
- [ ] **`[BLOCKER]`** Automated CI tests verify unset context = 0 rows, cross-tenant read = 0 rows, cross-tenant insert/FK = rejected.
- [ ] **`[BLOCKER]`** Financial/ledger tables follow [double-entry-ledger.md](./double-entry-ledger.md): append-only (no `UPDATE`/`DELETE`/`TRUNCATE`), deferred balance check = 0 per currency, reversal-only corrections, idempotency key unique constraint, daily reconciliation alert wired.

---

## 3. Indexing & Query Performance

- [ ] **`[BLOCKER]`** **Every foreign key referencing column is indexed** (PostgreSQL does not auto-index FKs).
- [ ] Composite indexes follow **ESR** (Equality -> Sort -> Range), leading with `tenant_id` on multi-tenant tables.
- [ ] New/changed critical queries verified with **`EXPLAIN (ANALYZE, BUFFERS)`** (PG), `EXPLAIN ANALYZE` / `FORMAT=TREE` (MySQL), or `.explain("executionStats")` (MongoDB) against realistic cardinality — no unexpected `Seq Scan`/`COLLSCAN`, disk spills, or giant `Rows Removed by Filter`.
- [ ] Keyset/cursor pagination used for lists (no unbounded `OFFSET` or `SELECT *`).
- [ ] No N+1 queries inside loops; bulk writes batched (`COPY` / `unnest` / multi-row insert).
- [ ] JSONB containment indexed with `jsonb_path_ops` GIN; substring `LIKE '%x%'` uses `pg_trgm` or full-text search.

---

## 4. Migrations & Zero-Downtime Safety

- [ ] **`[BLOCKER]`** Backward-compatible with currently deployed application version (breaking renames/drops/type changes use 4-phase [expand-contract.md](./expand-contract.md)).
- [ ] **`[BLOCKER]`** PostgreSQL: `SET lock_timeout = '3s';` and `SET statement_timeout = '30s';` set; indexes built with **`CONCURRENTLY`** (outside transaction, followed by `indisvalid = true` check).
- [ ] **`[BLOCKER]`** New `CHECK` / `FOREIGN KEY` constraints added **`NOT VALID`** first, then validated in a separate statement; `NOT NULL` uses PG 12+ checked-constraint pattern.
- [ ] MySQL 8.x: explicit `ALGORITHM=INSTANT` or `ALGORITHM=INPLACE, LOCK=NONE` specified; table-rebuilding changes use `gh-ost` / `pt-online-schema-change`.
- [ ] Data backfills run outside migration transactions in throttled, resumable batches (500–2,000 rows) monitoring replica lag.
- [ ] SQL linter (`squawk`) and fresh-DB replay pass in CI; destructive contract drops have verified recent backup/PITR snapshot.

---

## 5. Transactions, Pooling & Resilience

- [ ] **`[BLOCKER]`** No external network calls (HTTP, payment API, email, PDF generation) executed inside open DB transactions.
- [ ] Lock acquisition order is canonical (`ORDER BY id ASC`) to prevent deadlocks; retry logic handles `40001`/`40P01`/`55P03` (PG) and `1213`/`1205` (MySQL).
- [ ] Job/outbox consumers use `FOR UPDATE SKIP LOCKED` with stale-lock reaper.
- [ ] App connects through PgBouncer / ProxySQL / RDS Proxy with `application_name` set and tight `connectionTimeoutMillis` (2–5s); migrator bypasses transaction pooler.
- [ ] Session-scoped state (`SET`, session advisory locks, temp tables, `LISTEN/NOTIFY`) avoided on transaction-pooled connections.

---

## 6. Security, Auditing, Backups & GDPR

- [ ] **`[BLOCKER]`** Zero string-interpolated SQL, zero raw `req.body` passed to MongoDB operators, zero `KEYS *`/`FLUSHALL` in Redis.
- [ ] **`[BLOCKER]`** TLS enforced (`sslmode=verify-full` / `require_secure_transport` / `requireTLS` / `rediss://`); no public DB endpoints; credentials from vault/IAM/env only.
- [ ] Least-privilege role separation (`app_migrator`, `app_runtime`, `app_readonly`); `SECURITY DEFINER` functions pin `search_path`.
- [ ] High-risk mutations write redacted entries to append-only `audit.events` (no passwords, tokens, raw PAN, or SSNs).
- [ ] PII columns classified with retention SLA; GDPR erasure/export paths handle primary DB, search indexes, object storage, and immutable ledgers/backups (crypto-shredding or pseudonymization).
- [ ] Continuous PITR backup (`pgBackRest` / `WAL-G` / `XtraBackup` / Atlas) enabled to isolated immutable off-site storage; **automated restore drill passing** with alert monitoring lag & backup age.
- [ ] Monitoring alerts active for replication lag, dead tuples/XID wraparound (PG), slow queries, pooler wait queue, disk headroom (>75% warn / >85% crit), and inactive replication slots.
