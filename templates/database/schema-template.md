# Database Schema Design Template: `<MODULE_OR_ENTITY_NAME>`

> **Status:** Draft | In Review | Approved | Migrated  
> **Owner:** `<TEAM_OR_ENGINEER>`  
> **Engine:** PostgreSQL 16+ | MySQL 8.x | MongoDB 7+  
> **Multi-Tenancy:** Shared DB + `tenant_id` (+ PostgreSQL RLS) | Schema-per-tenant | Single-tenant  
> **Migration Ticket:** `<TICKET_ID>`

---

## 1. Purpose & Domain Invariants

Summarize the business entities modeled and the invariants the **database itself** must enforce:
- Invariant 1: Every row belongs to an existing `tenant_id` (immutable after insert).
- Invariant 2: Monetary amounts use integer minor units (`BIGINT`) or `NUMERIC(19, 4)` — never IEEE-754 floats.
- Invariant 3: Soft-deleted rows remain excluded from unique active keys via partial unique indexes (or explicit `deleted_at` design).

---

## 2. Entity Specification

### Table / Collection: `<table_name>`

| Column / Field | Type | Null | Default | Constraints & Validation | PII / Classification |
|---|---|---|---|---|---|
| `id` | `UUID` | NO | `gen_random_uuid()` | `PRIMARY KEY` | Internal |
| `tenant_id` | `UUID` | NO | — | `FK -> tenants(id) ON DELETE RESTRICT` | Internal |
| `external_ref` | `VARCHAR(128)` | NO | — | `UNIQUE (tenant_id, external_ref)` | Internal |
| `status` | `VARCHAR(32)` | NO | `'draft'` | `CHECK (status IN ('draft','active','archived'))` | Internal |
| `amount_minor` | `BIGINT` | NO | `0` | `CHECK (amount_minor >= 0)` | Confidential |
| `currency` | `CHAR(3)` | NO | — | `CHECK (currency ~ '^[A-Z]{3}$')` | Internal |
| `version` | `INTEGER` | NO | `1` | `CHECK (version >= 1)` (optimistic lock) | Internal |
| `metadata` | `JSONB` | NO | `'{}'::jsonb` | `CHECK (jsonb_typeof(metadata) = 'object')` | Internal |
| `created_by` | `UUID` | NO | — | `FK -> users(id) ON DELETE RESTRICT` | Internal |
| `updated_by` | `UUID` | NO | — | `FK -> users(id) ON DELETE RESTRICT` | Internal |
| `created_at` | `TIMESTAMPTZ` | NO | `NOW()` | Immutable | Internal |
| `updated_at` | `TIMESTAMPTZ` | NO | `NOW()` | Auto-updated via trigger | Internal |
| `deleted_at` | `TIMESTAMPTZ` | YES | `NULL` | Soft delete marker | Internal |

---

## 3. Indexes & Access Patterns

| Index Name | Definition | Satisfies Query / Pattern | Cardinality / Notes |
|---|---|---|---|
| `pk_<table>` | `PRIMARY KEY (id)` | Point lookup by ID | Always paired with `tenant_id` in app SQL |
| `ux_<table>_tenant_ref` | `UNIQUE (tenant_id, external_ref) WHERE deleted_at IS NULL` | Idempotent lookup & uniqueness | Partial index keeps tombstones out |
| `idx_<table>_tenant_status_created` | `(tenant_id, status, created_at DESC, id DESC) WHERE deleted_at IS NULL` | Keyset-paginated list filtered by status | Eliminates filesort |
| `idx_<table>_created_by` | `(tenant_id, created_by)` | FK & audit lookup | Prevents sequential scan on FK checks |

### Query Verification Plan
- Run `EXPLAIN (ANALYZE, BUFFERS)` on top 3 production queries against representative row counts (`>= 100k` rows).
- Confirm zero sequential scans on tenant-filtered hot paths and index-only scans where practical.

---

## 4. Security, Isolation & Retention

- **Row-Level Security (PostgreSQL):** Enabled and forced (`ENABLE` + `FORCE ROW LEVEL SECURITY`) with fail-closed `tenant_id` policy using `current_setting('app.current_tenant_id', true)`.
- **Encryption:** Column-level encryption or tokenization required for secrets, government IDs, bank details, or API keys.
- **Auditability:** Mutations recorded in append-only `audit_logs` table (or immutable ledger for financial changes).
- **Retention & Erasure:** `<N days/years>`. Document GDPR/CCPA anonymization path (note: financial ledger entries are anonymized by subject metadata, never deleted).

---

## 5. Expand-Contract Migration & Rollback Plan

1. **Expand (Deploy N):** Add nullable columns / new tables / concurrent indexes (`CREATE INDEX CONCURRENTLY`). Zero blocking locks (`SET lock_timeout = '3s'`).
2. **Backfill (Out-of-band):** Batched idempotent worker (e.g., 5,000 rows/batch with sleep throttling).
3. **Switch (Deploy N+1):** Dual-write, validate parity, switch reads, add `NOT NULL` via `CHECK ... NOT VALID` -> `VALIDATE CONSTRAINT`.
4. **Contract (Deploy N+2):** Remove legacy columns/paths after rollback window closes.
5. **Rollback:** Document exact reversible SQL or forward-fix strategy if error rate or lock wait spikes.

---

## 6. Checklist Before Merge

- [ ] Every foreign key has a supporting index.
- [ ] Every tenant-owned table includes `tenant_id` and composite uniqueness scoped to `tenant_id`.
- [ ] No `FLOAT`/`DOUBLE` used for money, tax, rates, or balances.
- [ ] No unbounded `TEXT` without application max-length validation (and DB `CHECK` where critical).
- [ ] Migration tested up + down (or expand/backfill/verify) against a staging-sized snapshot.
- [ ] `lock_timeout` and `statement_timeout` set for DDL affecting hot tables.
