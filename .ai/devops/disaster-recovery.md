# Disaster Recovery, Backups & Restore Drills

> **Scope:** RPO/RTO tiering, immutable 3-2-1-1-0 backups, database PITR pipelines, automated restore verification drills, multi-AZ/multi-region failover, and split-brain prevention.

---

## 1. RPO / RTO Tiering Matrix

Define Recovery Point Objective (**RPO** = max acceptable data loss) and Recovery Time Objective (**RTO** = max acceptable downtime) explicitly with business leadership before selecting infrastructure:

| Tier | Workload Examples | RPO | RTO | Architecture |
|---|---|---|---|---|
| **Tier 0 (Mission Critical)** | Billing ledger, auth, payments, core SaaS API | `< 1–5 min` | `< 15–30 min` | Multi-AZ HA primary+sync/semi-sync standby, continuous WAL/binlog archive, warm-standby region |
| **Tier 1 (Business Essential)** | CRM/ERP operational workflows, webhooks, uploads | `< 15 min` | `< 1–2 hr` | Multi-AZ HA, continuous PITR, cross-region replicated encrypted backups, IaC rebuild |
| **Tier 2 (Internal / Analytics)** | BI warehouses, internal tools, staging artifacts | `< 24 hr` | `< 8–24 hr` | Daily encrypted snapshots + cross-region object copy |

---

## 2. The 3-2-1-1-0 Backup Rule

Every critical dataset satisfies:
- **3** copies of data (production + 2 backups)
- **2** distinct storage media/systems (e.g., managed DB snapshots + object storage archives)
- **1** off-site / cross-region copy (isolated blast radius from regional cloud outage)
- **1** **immutable / air-gapped copy** (S3 Object Lock Compliance Mode / separate backup AWS account with deny-delete SCP — protects against ransomware and compromised prod admin credentials!)
- **0** unverified backup errors (automated integrity checks + scheduled live restore drills)

Encrypt all backups at rest with a dedicated KMS key isolated from runtime write permissions where supported.

---

## 3. Data-Store Backup Specifications

| Store | Required Strategy | Verification |
|---|---|---|
| **PostgreSQL** | Continuous WAL archiving + scheduled full/differential base backups (`pgBackRest` / `WAL-G` / managed RDS/CloudSQL PITR), 30+ day retention + monthly archive | Automated restore to isolated sandbox + checksum + row-count/app-smoke test |
| **MySQL / MariaDB** | Physical hot backups (`Percona XtraBackup` / managed PITR) + continuous binlog shipping | Restored instance `mysqlcheck` + app read/write smoke |
| **Redis** | Ephemeral cache: rebuildable (no backup required). Persistent queues/state: AOF (`appendfsync everysec`) + RDB snapshots (never primary source of truth—DB outbox holds durable state) | Re-provision test from IaC |
| **Object Storage (S3/R2/GCS)** | Versioning enabled + Object Lock on backups/audit logs + cross-region replication (CRR) | Periodic random object hash verification |
| **Secrets & IaC** | Encrypted offline/vault snapshot of root keys/unseal shards (split custody) + Terraform/OpenTofu/Ansible in Git + encrypted state versioning | Cold-start environment rebuild drill |

Remember: **backups stored inside the same compromised account without immutability can be deleted in seconds by an attacker.** Use separate backup accounts with append-only IAM policies.

---

## 4. Automated Restore Drills & Game Days

An untested backup is merely hope.
- **Automated weekly/monthly verification:** Provision an ephemeral isolated DB instance, restore the latest backup/PITR target, run schema/integrity queries + read-only app smoke test, record actual **restore duration vs. RTO target**, alert immediately on any failure, then destroy sandbox safely.
- **Quarterly live Game Day:** Practice a realistic failure scenario with rotating on-call engineers (AZ loss, DB primary failover, bad region outage, secret manager restore). Verify runbooks are accurate and credentials/break-glass access actually work under pressure!
- Maintain backup-health monitoring alerting on: backup age > threshold, failed WAL/binlog shipping, replication lag spike, or failed verification drill.

---

## 5. Multi-AZ vs. Multi-Region Failover Topologies

| Topology | Cost | Failover Speed | Trade-Offs |
|---|---|---|---|
| **Backup & Restore (Pilot/Cold)** | Lowest | Hours | Re-provisions compute from IaC on demand; cheapest for Tier 2 |
| **Pilot Light** | Low–Med | `15–45 min` | DB replica hot cross-region; app nodes scaled from 0/min on failover |
| **Warm Standby** | Med–High | `5–15 min` | Scaled-down live stack in secondary region; scale up + DNS shift |
| **Active-Active Multi-Region** | Very High | `< 1 min` | Dual writes require conflict resolution/regional cell sharding (complex!) |

---

## 6. Failover & Split-Brain Prevention Checklist

1. **Lower DNS TTLs** (`60s`–`300s`) on critical endpoints ahead of disasters (clients/ISPs still cache slightly longer—plan margin).
2. **Prevent split-brain:** Before promoting a standby database to writable primary, **fence/STONITH** the old primary (revoke network routing/VIP/security group or confirm dead) so two masters never accept diverging writes simultaneously!
3. **Verify external dependencies:** Ensure secondary region has matching KMS keys, secrets, webhook IP allowlists, email/SMS provider quotas, and TLS certificates pre-provisioned (never wait for an outage to hit cloud quota limits!).
4. **Post-failover reconciliation:** Re-sync failed/in-flight webhook events and outbox tables; communicate read-only or degraded windows explicitly.
5. **Failback choreography:** Never switch back to the recovered primary hastily—rebuild it as a replica of the new primary, confirm zero replication lag, schedule a planned maintenance/blue-green cutback with fresh rollback criteria.
