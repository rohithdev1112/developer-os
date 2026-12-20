# Database Migration Checklist

Run before merging or executing **any** schema, index, constraint, or data backfill migration on production PostgreSQL, MySQL, or MongoDB systems.

---

## Zero-Downtime Expand → Contract `[BLOCKER]`

- [ ] Migration is **backward-compatible** with the currently running production app version (no same-release column renames, column drops, type shrinkages, or table drops).
- [ ] Destructive cleanup (**contract** step) lives in a separate follow-up PR after code stops referencing the legacy object and bake window clears.
- [ ] New `NOT NULL` columns either have a safe constant default (PG 11+ metadata-only) or are added nullable first → backfilled → validated via `NOT VALID` + `VALIDATE CONSTRAINT`.
- [ ] Rollback path documented and tested (see [Migration Plan Template](../docs/templates/migration-plan.md)).

## Locking & Performance Safety `[BLOCKER]`

- [ ] PostgreSQL indexes created with `CREATE INDEX CONCURRENTLY` **outside** a transaction block (verify no invalid indexes left behind on retry).
- [ ] MySQL DDL specifies `ALGORITHM=INPLACE, LOCK=NONE` where supported and validated against engine version.
- [ ] Explicit `lock_timeout` (`2–5 s`) and `statement_timeout` set so a blocked migration fails cleanly instead of piling up app queries and causing a site outage.
- [ ] Table size and row count checked; runtime and lock level verified against a **production-sized staging clone**.
- [ ] Data backfills run in idempotent, resumable throttled batches (`1,000–5,000` rows) monitoring replication lag, autovacuum, CPU, and disk space.

## Integrity, Multi-Tenancy & Constraints `[HIGH]`

- [ ] Explicit DB constraints declared (`NOT NULL`, `FOREIGN KEY`, `UNIQUE`, `CHECK`)—not enforced solely in app code.
- [ ] Foreign keys explicitly indexed (PostgreSQL does not auto-index FKs).
- [ ] New tenant-owned tables include `tenant_id NOT NULL`, composite FKs `(tenant_id, parent_id)`, leading `tenant_id` composite indexes, and `FORCE ROW LEVEL SECURITY` policies.
- [ ] Financial/quantity columns use `BIGINT` minor units or `NUMERIC` (never `FLOAT`/`DOUBLE`).
- [ ] Runtime app DB role retains least privilege (`UPDATE`/`DELETE` revoked on append-only ledger/audit tables).

## Verification & Backups `[BLOCKER]`

- [ ] Fresh verified backup / PITR checkpoint confirmed prior to production execution.
- [ ] Migrations executed by a single dedicated CI/deploy job (`app_migrator` role), **never** concurrently inside app pod startup hooks.
- [ ] Parity checksum / row-count verification query prepared for any data transformation.
- [ ] `EXPLAIN (ANALYZE, BUFFERS)` verified for queries relying on newly added or altered indexes.
