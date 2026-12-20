# Workflow: Zero-Downtime Database Migration (Expand-Contract)

> **Purpose:** Execute schema evolutions, backfills, constraints, and index changes safely against live multi-tenant production databases with zero lock outages and clean rollback at every phase.  
> **Owner:** [../agents/database.md](../agents/database.md) | **Rubric:** [../reviews/database-review.md](../reviews/database-review.md) | **Ref:** [../database/expand-contract.md](../database/expand-contract.md).

---

## Entry Criteria

- [ ] Real target DB engine version, approximate table row count, write QPS, and replica count documented.
- [ ] Pre-migration backup / PITR recovery window confirmed.
- [ ] Migration uses Expand-Contract (no destructive single-step rename/drop/type-narrowing on live traffic).

---

## Four-Phase Expand-Contract Playbook

```mermaid
flowchart LR
  E["Phase 1: Expand (additive nullable/concurrent)"] --> B["Phase 2: Backfill (batched + throttled + dual-write)"]
  B --> S["Phase 3: Switch (read new, validate constraints, verify)"]
  S --> C["Phase 4: Contract (next release: drop old column/index)"]
```

### Phase 1 — Expand (Deploy N)
- Add new nullable column / new table / new enum value.
- Create new indexes **non-blockingly**:
  - **PostgreSQL:** `CREATE INDEX CONCURRENTLY ...` (outside explicit transaction block).
  - **MySQL 8:** `ALTER TABLE ... ADD INDEX ..., ALGORITHM=INPLACE, LOCK=NONE;`.
- Always prepend safety timeouts (Postgres example):
  ```sql
  SET lock_timeout = '2s';
  SET statement_timeout = '60s';
  ```
- Add new `CHECK` / `FOREIGN KEY` constraints as **`NOT VALID`** (Postgres) so writes aren't blocked by full historical scan.
- **Gate:** App version `N-1` (old) and `N` (new) both run cleanly against the expanded schema.

### Phase 2 — Dual-Write & Throttled Backfill (Deploy N+1)
1. Application code writes both old & new representations consistently (reads still prefer old or fallback safely).
2. Run resumable, idempotent backfill job in bounded batches (`1,000–5,000` rows/tx) with throttling checking DB CPU, WAL generation, and replication lag between batches.
3. Run reconciliation check: assert `0` mismatched or unexpectedly `NULL` rows between old and new columns.

### Phase 3 — Validate & Switch Reads (Deploy N+2)
1. Run `ALTER TABLE ... VALIDATE CONSTRAINT ...;` (share-update-exclusive, non-blocking to reads/writes).
2. Flip read path behind a feature flag (`10% → 100%`) and verify error rate, query plan (`EXPLAIN ANALYZE`), and metrics.
3. Keep dual-write temporarily (or reverse trigger) until rollback confidence window closes.

### Phase 4 — Contract (Deploy N+3, Days/Weeks Later)
1. Verify via query logs / code search that **zero** readers or writers reference old column/table/index.
2. Take fresh snapshot/backup.
3. Drop unused index (`DROP INDEX CONCURRENTLY`) and old column/table safely with `lock_timeout`.

---

## Rollback Rules

- **Phase 1–2:** Simply roll back app code; leave additive nullable schema intact.
- **Phase 3:** Flip read feature flag back to old column (still dual-written).
- **Phase 4:** Irreversible once dropped — recover only from pre-drop snapshot/PITR. **Never** rush Phase 4.

---

## Verification Checklist (Mandatory Before Production)

- [ ] Tested migration up, constraint failure rejection, and rollback on **real target engine** (PG/MySQL/Mongo).
- [ ] Verified lock mode acquired and `lock_timeout` / `statement_timeout` present.
- [ ] Checked `tenant_id` NOT NULL, composite FKs, unique constraints, and RLS policies.
- [ ] Captured `EXPLAIN (ANALYZE, BUFFERS)` for new queries on realistic cardinality.
- [ ] Confirmed app runtime DB role still lacks DDL privileges.
