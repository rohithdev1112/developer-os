# Database & Migration Review Rubric

> **Purpose:** Prevent data loss, lock-induced outages, cross-tenant leakage, ledger corruption, and slow unindexed queries across PostgreSQL 16/17, MySQL 8, MongoDB 7+, and Redis 7+.  
> **Enforced by:** [../agents/database.md](../agents/database.md) and [../agents/reviewer.md](../agents/reviewer.md).

---

## 1. Zero-Downtime Migration & Lock Safety

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Destructive single-deploy `DROP TABLE`, `DROP COLUMN`, column rename, or type narrowing on live table (`D5`) | Require 4-phase Expand-Contract across separate deploys |
| `BLOCKER` | Non-concurrent index creation on large live Postgres table (`CREATE INDEX` instead of `CREATE INDEX CONCURRENTLY`) | Verify `CONCURRENTLY` (outside transaction block) / MySQL `ALGORITHM=INPLACE, LOCK=NONE` |
| `BLOCKER` | Full-table rewrite / long `ACCESS EXCLUSIVE` lock without `SET lock_timeout` + `SET statement_timeout` | Confirm lock/statement timeouts and safe retry behavior |
| `HIGH` | Adding `NOT NULL` constraint or `FOREIGN KEY`/`CHECK` directly without `NOT VALID` → backfill → `VALIDATE CONSTRAINT` (Postgres) | Verify zero long write-blocking validation scan |
| `HIGH` | Irreversible migration or untested down/rollback path against active traffic | Test migrate up → seed → rollback/forward-fix locally |
| `HIGH` | Unbatched mass backfill inside migration script (causes WAL explosion, replication lag, deadlock) | Move large backfills to throttled resumable worker job (`1k–5k` rows/batch) |
| `MEDIUM` | Missing pre-migration snapshot/backup note for high-risk data transform | Confirm rollback/PITR gate in PR description |

---

## 2. Schema Integrity, Multi-Tenancy & Financial Precision

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Money, tax, discount, or balance stored as `FLOAT`, `DOUBLE`, `REAL`, or untyped JS number (`D1`) | Require `BIGINT` minor units or `NUMERIC(19, 4)` + currency ISO code (`CHAR(3)`) |
| `BLOCKER` | Missing `tenant_id NOT NULL` on tenant-owned table or nullable unique constraint permitting cross-tenant hijack/link | Verify `tenant_id NOT NULL`, composite FK `(tenant_id, target_id)`, and `UNIQUE(tenant_id, ...)` |
| `BLOCKER` | Mutable/deletable posted double-entry ledger rows or missing balanced-posting invariant (`D2`–`D3`) | Verify append-only permissions/triggers, reversal pattern, and atomic balance check |
| `BLOCKER` | Missing RLS policy or missing `FORCE ROW LEVEL SECURITY` / session leak across pooled connections | Verify `SET LOCAL app.tenant_id` inside transaction; test cross-tenant query returns 0 rows |
| `HIGH` | Integrity enforced only in app code — missing DB `NOT NULL`, `UNIQUE`, `FOREIGN KEY`, or `CHECK` constraints | Inspect DDL for explicit constraints (e.g., `CHECK (amount_minor > 0)`, enum/status checks) |
| `HIGH` | Timestamp without timezone (`TIMESTAMP` instead of `TIMESTAMPTZ` / UTC `DATETIME(6)`) | Confirm UTC instant storage vs business `DATE` |
| `MEDIUM` | Soft-delete `UNIQUE` constraint blocks re-creating deleted record | Use partial unique index `WHERE deleted_at IS NULL` |
| `MEDIUM` | Storing binary blobs/attachments inside relational rows | Store in object storage; keep metadata + checksum + key in DB |
| `LOW` | Inconsistent naming (`camelCase` vs `snake_case`, singular vs plural) | Align with [../database/naming.md](../database/naming.md) |
| `NIT` | Minor column ordering / comment clarification | Non-blocking |

---

## 3. Indexing, Queries & Redis Safety

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Dynamic SQL / identifier interpolation without strict allowlist (`S1`) | Verify bound parameters exclusively |
| `HIGH` | Missing index on foreign key, `tenant_id` predicate, join key, or cursor sort column | Match every query in PR to an index in DDL |
| `HIGH` | Using Redis as sole durable store for financial/order/auth state or unprefixed multi-tenant keys | Verify durability boundary and `tenant:{id}:...` key prefix + TTL |
| `MEDIUM` | Duplicate/redundant index (e.g., `(tenant_id)` when `(tenant_id, created_at)` exists) | Audit existing table indexes before adding |
| `MEDIUM` | Missing `EXPLAIN (ANALYZE, BUFFERS)` evidence for new non-trivial query | Require plan capture on realistic dataset |
| `LOW` | Using `SELECT *` on wide tables when only 3–4 columns are needed | Project explicit columns |

---

## 4. Required Verification Evidence

- [ ] Tested on **real target DB engine** (PostgreSQL / MySQL / MongoDB — never SQLite).
- [ ] Up migration, constraint violation rejection, and rollback/forward-fix verified.
- [ ] Cross-tenant FK/read/write denial verified (including RLS under pooled connection simulation).
- [ ] `EXPLAIN (ANALYZE, BUFFERS)` attached for new high-cardinality queries.
