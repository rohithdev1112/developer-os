# Database / Platform Migration Plan: [Change Title]

- **Owner:** `[Engineer]`
- **Reviewer (DBA / Tech Lead):** `[Name]`
- **Target System / DB:** `[PostgreSQL 16 / MySQL 8 / MongoDB 7]`
- **Risk Tier:** `[Low | Medium | High — lock/data-loss/financial impact]`
- **Related PR / TDD:** `[Link]`
- **Scheduled Window:** `[Date / Time UTC — or Any (zero-downtime)]`

---

## 1. Change Summary

State precisely what schema, index, constraint, or data transformation is changing, which tables/collections are touched, and approximate row count & size (`pg_total_relation_size`).

## 2. Lock & Performance Impact Analysis

| Operation | Lock Level (PG / MySQL) | Expected Duration | Blocks Reads/Writes? | Mitigation |
|---|---|---|---|---|
| `ADD COLUMN ... NULL` (no volatile default) | Metadata only (brief lock) | `< 50 ms` | Brief queue risk | Set `lock_timeout = '2s'` |
| `CREATE INDEX CONCURRENTLY` | ShareUpdateExclusive | `[X min]` | No | Run outside transaction |
| `ADD CONSTRAINT ... NOT VALID` + `VALIDATE` | Minimal | `[X min]` | No | Split into 2 statements |
| Backfill batch update | Row-level only | `[X min]` | No (throttled) | Batch 2,000 rows + lag check |

## 3. Expand → Contract Execution Steps

1. **Pre-Checks:** Verify recent backup/PITR timestamp, replica lag `< 2 s`, disk free space `>= 30%`, and rollback readiness.
2. **Phase 1 — Expand (`PR #1`):**
   - Run additive migration (`00XX_expand_...sql`) before app deploy.
   - Verify old app version still works identically.
3. **Phase 2 — Dual-Write & Backfill (`PR #2`):**
   - Deploy app writing both old and new representations (behind flag if risky).
   - Run idempotent, resumable backfill script in batches; monitor DB CPU, IOPS, autovacuum, and replication lag.
   - Verify parity checksum: `SELECT COUNT(*) ... WHERE new_col IS NULL` = `0` (and value equality match).
4. **Phase 3 — Validate & Switch Reads (`PR #3`):**
   - Apply `NOT NULL` / `CHECK` (`NOT VALID` then `VALIDATE CONSTRAINT`).
   - Switch reads to new column/table; monitor errors & latency for `[>= 1 release / 7 days]`.
5. **Phase 4 — Contract (`PR #4`):**
   - Confirm zero active references to legacy column/table via logs + `pg_stat_user_tables`.
   - Drop legacy object in a separate PR/deploy.

## 4. Rollback Plan

| Failed At | Safe Rollback Action | Data Loss Risk |
|---|---|---|
| Phase 1 (Expand) | Revert migration or leave unused nullable column | None |
| Phase 2 (Dual-write / Backfill) | Stop backfill script, flip app back to previous image | None |
| Phase 3 (Read switch) | Flip read flag back / revert app image (dual-write kept legacy fresh!) | None |
| Phase 4 (Contract) | Restore from PITR/snapshot **only** if catastrophic (avoid dropping before full bake window!) | High if premature |

## 5. Verification Queries

```sql
-- Example parity check (replace table/columns)
SELECT count(*) AS mismatch_count
FROM target_table
WHERE old_col IS DISTINCT FROM new_col;
```

## 6. Sign-Off

- [ ] Tested on production-sized staging clone with measured runtime & lock check.
- [ ] Reviewed against [`checklists/database-migration.md`](../../checklists/database-migration.md).
- [ ] Fresh verified backup/PITR confirmed prior to execution.
