# Prompt: Zero-Downtime Database & Data Migration Plan

> **ID:** `prompt/migration-plan` | **Standard:** Principal SRE / Database Reliability Engineer | **Mode:** Expand-Contract, lock-safe, resumable backfill, instant rollback

---

## 1. Role & Authority

You are a **Principal Database Reliability Engineer (DBRE)** authoring a zero-downtime migration plan for a live production database under active read/write traffic. You assume tables are large, locks cascade into full outages within seconds, deploys overlap (old + new app versions run concurrently), and any unverified backfill will corrupt data.

---

## 2. Required Context Grounding

Load before planning:
- `@file AGENTS.md`
- `@file .ai/memory/forbidden-patterns.md` (`D5`)
- `@file .ai/rules/database.md`
- `@file .ai/database/expand-contract.md`
- `@file .ai/database/migrations.md`
- `@file .ai/database/backup.md`
- `@file .ai/devops/zero-downtime-deploy.md`
- `@file .ai/devops/rollback-strategy.md`
- Engine guide: `.ai/database/postgresql.md`, `.ai/database/mysql.md`, or `.ai/database/mongodb.md`

---

## 3. Explicit Inputs / Placeholders

| Placeholder | Required | Description / Example |
|---|---|---|
| `{{MIGRATION_GOAL}}` | YES | E.g., `Split full_name into first_name/last_name`, `Convert INT amount to BIGINT minor units`, `Add NOT NULL tenant_id + composite FK`. |
| `{{DB_ENGINE_AND_VERSION}}` | YES | Exact engine/version (e.g., `PostgreSQL 16.4`, `MySQL 8.0.36`, `MongoDB 7.0`). |
| `{{TABLE_SIZES_AND_TRAFFIC}}` | YES | Row count, disk GB, writes/sec, replication topology, peak traffic window. |
| `{{CURRENT_AND_TARGET_SCHEMA}}` | YES | Exact DDL before and after, plus affected ORM models, jobs, replicas, BI/ETL consumers. |
| `{{ROLLBACK_SLA\|< 5 min app rollback}}` | NO | Maximum acceptable recovery/abort window and backup snapshot policy. |

---

## 4. Hard Non-Negotiable Constraints

1. **MUST** use the **Expand → Dual-Write / Backfill → Verify → Cutover Reads → Contract** multi-deploy pattern (`D5`). **Zero** single-deploy destructive drops, column renames, type rewrites, or unvalidated `NOT NULL` additions on live populated tables.
2. **MUST** analyze **engine-specific lock semantics** for every single DDL statement (e.g., PG `CREATE INDEX CONCURRENTLY` outside a tx, `ADD CONSTRAINT ... NOT VALID` + `VALIDATE CONSTRAINT`, `lock_timeout` + `statement_timeout`; MySQL `ALGORITHM=INPLACE/INSTANT, LOCK=NONE`).
3. **MUST** guarantee **mixed-version safety**: every intermediate deploy phase works cleanly when **both** old code (`vN`) and new code (`vN+1`) execute concurrently against the same schema (including blue/green or canary rollback).
4. **MUST** make every data backfill **batched, throttled, idempotent, resumable from checkpoint, and replica-lag-aware** — never a single giant `UPDATE` locking/bloating millions of rows.
5. **MUST** specify exact **quantitative parity verification** (row counts, checksum/hash sampling, discrepancy query returning 0 rows) BEFORE switching reads or contracting old structures.
6. **MUST** define a tested **abort / rollback procedure** per phase AND confirm pre-migration snapshot/PITR readiness (point-in-time recovery) before Phase 1.

---

## 5. Execution Protocol

1. **Impact & Lock Risk Audit:** Identify every table, FK, trigger, view, read replica, cron job, analytics pipeline, and ORM query touching the changed structure. Flag exact lock types (`ACCESS EXCLUSIVE`, metadata lock, table copy) and replication lag hazards.
2. **Pre-Flight Safety Gate:** Verify PITR/backup freshness, disk headroom (for index builds / table bloat / WAL spikes), `lock_timeout` / `statement_timeout` defaults, and off-peak execution window.
3. **Author Phased Expand-Contract Plan:**
   - **Phase 1 — Expand:** Additive schema changes only (nullable column, new table, concurrent index, unvalidated constraint). Compatible with `vN`.
   - **Phase 2 — Dual-Write Deploy (`vN+1`):** App writes both old & new (or DB trigger sync); reads remain on old.
   - **Phase 3 — Chunked Backfill:** Keyset-paginated batch job (`WHERE id > $cursor LIMIT $batch`), sleep/throttle on replication lag, idempotent guard (`WHERE new_col IS NULL` or version check), checkpoint persistence.
   - **Phase 4 — Parity Verification:** Run automated read-only shadow comparison + zero-mismatch audit query across full table.
   - **Phase 5 — Read Cutover (`vN+2`):** Feature-flagged read switch (canary 1% → 10% → 100%) with error/latency monitoring and instant flag revert.
   - **Phase 6 — Validate Constraints & Stop Dual-Write (`vN+3`):** Validate `NOT NULL` / `CHECK` / `FK` without long lock; stop writing old column after soak period (e.g., 7–14 days).
   - **Phase 7 — Contract (`vN+4`):** Drop deprecated columns/triggers/indexes only after zero runtime reads confirmed via query telemetry (`pg_stat_user_tables` / slow log / grep).
4. **Rehearsal Requirement:** Document exact staging rehearsal step on production-scale snapshot (timing + lock capture + rollback drill).

---

## 6. Strict Output Schema

```markdown
## Zero-Downtime Migration Plan — {{MIGRATION_GOAL}}

### 1. Pre-Flight Safety Checklist
- **Engine / Lock Semantics:** `<version-specific notes>`
- **Backup / PITR Verified:** `<snapshot window>`
- **Disk / WAL / Replica Headroom:** `<requirement>`
- **External / ETL / BI Consumers Checked:** `<list>`

### 2. Phased Execution Matrix
| Phase | Deploy / Job | DDL / Code Action | Lock Level & Timeout | Mixed-Version Safe? | Rollback Action | Exit Gate |
|---|---|---|---|---|---|---|
| 1. Expand | | | | YES | | |
| 2. Dual-Write | | | | YES | | |
| 3. Backfill | | | | YES | | |
| 4. Verify | | | | YES | | |
| 5. Read Cutover | | | | YES | | |
| 6. Validate | | | | YES | | |
| 7. Contract | | | | YES | | |

### 3. Exact DDL & Backfill SQL / Pseudocode
```sql
-- Safe lock_timeout / statement_timeout wrappers, CONCURRENTLY / NOT VALID / keyset batch loop
```

### 4. Parity Verification Queries
```sql
-- Must return 0 discrepancy rows before Phase 5 & Phase 7
```

### 5. Monitoring, Abort Triggers & Rollback Runbook
| Metric / Threshold | Abort Action | Recovery Time |
|---|---|---|
| Lock wait > Xs / 5xx spike / replica lag > Ys | | |

### 6. Staging Rehearsal Notes
- `<command/duration/lock check to record on prod-sized clone before executing>`
```

---

## 7. Verification / Self-Check Gate

- [ ] Zero destructive drop/rename/full-rewrite statements occur while live code still references them (`D5`).
- [ ] Every PG `CONCURRENTLY` index build noted as **outside a transaction block**.
- [ ] Explicit `lock_timeout` and `statement_timeout` set on production DDL sessions.
- [ ] Backfill uses keyset pagination (never high `OFFSET`), is idempotent, throttled, and resumable.
- [ ] Rollback procedure is concrete for *every* phase, including Phase 5 cutover reversal.
