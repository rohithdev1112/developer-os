# Backup, Point-in-Time Recovery (PITR) & Disaster Recovery

> **Scope:** RPO/RTO targets, 3-2-1 backup architecture, PostgreSQL (`pgBackRest` / `WAL-G`), MySQL (`XtraBackup`), MongoDB, Redis, encryption, and automated restore drills.  
> **Rule:** **An untested backup does not exist.** Backups are only valid after an automated restore completes, passes checksum/integrity queries, and measures actual RTO against SLA.

---

## 1. Recovery Objectives by Tier

| Tier | Workload Examples | RPO (Max Data Loss) | RTO (Max Downtime) | Strategy |
|---|---|---|---|---|
| **Tier 0** | Billing ledger, payments, auth, core SaaS | **<= 1–5 min** (sync standby = 0s) | **<= 15–30 min** | Continuous WAL/binlog/oplog archiving + PITR + multi-AZ sync failover + cross-region backup copy |
| **Tier 1** | CRM/ERP non-payment data, webhooks, reporting | **<= 15 min** | **<= 1 hour** | Continuous WAL archiving + nightly physical full/diff + cross-region copy |
| **Tier 2** | Analytics warehouse, staging | **<= 24 hours** | **<= 4–8 hours** | Nightly snapshot/logical dump |
| **Tier 3** | Ephemeral Redis caches | N/A (rebuilt from DB) | Seconds | No backup needed (warm-up runbook only) |

---

## 2. The 3-2-1-1-0 Rule

- **3** copies of data (primary + primary backup + off-site/cross-region backup).
- **2** distinct storage systems/accounts (production account **isolated** from backup security account so ransomware/compromised prod IAM cannot delete backups!).
- **1** off-site / different cloud region copy.
- **1** **immutable / air-gapped copy** (S3 Object Lock Compliance Mode / GCP Bucket Lock).
- **0** unverified backup errors (automated restore drill + monitoring alerts).

---

## 3. PostgreSQL 16/17 — PITR with `pgBackRest` (Recommended)

Prefer **physical continuous archiving** (`pgBackRest` or `WAL-G`) over `pg_dump` for production databases > 10 GB. (`pg_dump` is point-in-time at snapshot start, slow to restore, and has no WAL replay for arbitrary timestamps.)

```ini
# /etc/pgbackrest/pgbackrest.conf
[global]
repo1-type=s3
repo1-s3-bucket=corp-pg-backups-prod-us
repo1-s3-region=us-east-1
repo1-path=/pgbackrest
repo1-retention-full=4             # 4 weekly full backups
repo1-retention-diff=14            # Daily differentials
repo1-cipher-type=aes-256-cbc      # Client-side encryption at rest (pass from vault/KMS!)
repo1-cipher-pass=${PGBACKREST_CIPHER_PASS}
compress-type=zst
archive-async=y
start-fast=y

# Cross-region DR repository (immutable bucket in separate AWS account!)
repo2-type=s3
repo2-s3-bucket=corp-pg-backups-dr-eu
repo2-s3-region=eu-central-1
repo2-retention-full=2

[app_prod]
pg1-path=/var/lib/postgresql/16/main
```

```ini
# postgresql.conf
archive_mode = on
archive_command = 'pgbackrest --stanza=app_prod archive-push %p'
archive_timeout = 60               # Force WAL segment switch every 60s -> bounds RPO <= 1 min!
```

### Exact PITR Restore Drill Command
```bash
# Restore database to exact timestamp (e.g., 2 minutes before accidental DROP/DELETE!)
pgbackrest --stanza=app_prod \
  --delta \
  --type=time \
  --target="2026-12-20 06:45:00+00" \
  --target-action=promote \
  restore
```
- **When to still use `pg_dump`:** Logical single-table/schema exports, cross-major-version upgrades (when not using `pg_upgrade`), dev anonymization pipelines, and pre-migration sanity exports for small (<5 GB) databases. Always use custom format `-Fc` for parallel `pg_restore -j 4`.

---

## 4. MySQL 8.x — PITR with Percona XtraBackup

- **Physical hot backup (non-blocking):** `xtrabackup --backup --target-dir=/backups/full`.
- **Prepare backup:** `xtrabackup --prepare --target-dir=/backups/full`.
- **Continuous binlog archiving:** Stream binary logs off-host every minute (`mysqlbinlog --read-from-remote-server --raw --stop-never`) to encrypted S3/GCS.
- **PITR replay:** Restore base XtraBackup, inspect GTID/positions, replay binlogs with `mysqlbinlog --stop-datetime="2026-12-20 06:45:00" | mysql`.
- For logical backups on small DBs, use `mysqldump --single-transaction --routines --triggers --set-gtid-purged=OFF` (or faster parallel `mydumper`/`myloader`).

---

## 5. MongoDB 7+ Backups

- Managed Atlas Continuous Cloud Backup (preferred for PITR via oplog replay) or Ops Manager / Percona Backup for MongoDB (`pbm`) with S3 storage.
- `mongodump --oplog` creates a consistent point-in-time snapshot on replica sets (suitable only for datasets < 100 GB; slow on TB scale).
- **Important:** Always verify **all shards + config server** snapshots are consistent together in sharded clusters (managed continuous backup handles balanced window consistency).

---

## 6. Redis 7+ Backups

- Pure cache: **no backups required**.
- Persistent Streams/sessions: copy RDB/AOF snapshots off-host periodically via object storage; test startup load duration (remember: huge RDB/AOF loads can delay failover recovery!).

---

## 7. Security & Key Management

- **Encrypt every backup** at rest using KMS/AES-256 **separate from the DB volume key**.
- **Separate IAM blast radius:** Production DB hosts have **`PutObject` / append-only** credentials to the backup bucket — **never `DeleteObject` or `DeleteBucket`**. Lifecycle expiration runs via bucket policy inside the isolated Security/Backup account.
- **Never** restore unmasked production backups directly into developer laptops or lower environments—pass through a PII anonymization pipeline first!

---

## 8. Mandatory Automated Restore Drills & Alerts

| Check | Frequency | Pass Criteria |
|---|---|---|
| WAL / binlog archive lag alert | Continuous | Alert if `last_archived_time` > **5 min** (Tier 0) or `archive_failed_count` increases |
| Full backup freshness alert | Daily | Alert if no successful full/diff in > **26 hours** |
| **Automated restore + integrity verify** | **Weekly** (ephemeral CI/DR VM) | Restores latest full + WAL replay, runs `SELECT count(*)` on core tables, checks ledger reconciliation == 0, runs `pg_checksums --check` (PG) / `mysqlcheck` (MySQL), records actual RTO |
| Cross-region DR full game-day | **Quarterly** | Promote DR replica / restore from `repo2` in secondary region; run smoke tests |
| Pre-destructive-migration snapshot | Every contract/destructive change | Confirmed snapshot ID logged inside deployment ticket |
