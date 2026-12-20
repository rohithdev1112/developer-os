# Replication, High Availability & Read Scaling

> **Scope:** Primary/standby topology, synchronous vs. asynchronous replication, automatic failover (split-brain prevention), replication lag handling, read-your-writes consistency, and upgrade patterns.  
> **Core Principle:** High Availability (HA) protects against hardware/AZ failure. **HA does NOT protect against accidental `DROP TABLE` or bad migrations** — that is what PITR backups ([backup.md](./backup.md)) are for.

---

## 1. Replication Modes & Tradeoffs

| Mode | Data Loss on Primary Crash | Write Latency Penalty | Availability if Standby Dies | Use Case |
|---|---|---|---|---|
| **Asynchronous** | Small (ms–seconds of uncommitted/unshipped WAL) | Zero | Unaffected | Cross-region DR, analytics/BI read replicas |
| **Synchronous (1 standby in-region)** | **Zero (RPO = 0)** | +1 intra-AZ/cross-AZ RTT (~0.5–3 ms) | **Blocks writes** unless quorum/fallback (`ANY 1 (s1, s2)`!) | **Mandatory for Tier 0 billing/ledger/auth** |
| **Quorum Sync (`ANY 1 (standby1, standby2)`)** | **Zero (RPO = 0)** | Lowest RTT of the 2 standbys | Writes continue if 1 standby dies! | **Recommended 3-node HA topology** |

### PostgreSQL 16/17 Synchronous Quorum Setting
```ini
synchronous_standby_names = 'ANY 1 (pg_standby_az2, pg_standby_az3)'
synchronous_commit = on        # 'remote_apply' ONLY if read-after-write on standbys is strictly required
```

---

## 2. Production HA Topologies

### PostgreSQL 16/17: Patroni + etcd/Consul + HAProxy (Self-Hosted)
- **3-node minimum** across 3 Availability Zones (AZs) to prevent split-brain.
- Consensus DCS (`etcd` or `Consul`, 3 or 5 nodes) holds the leader lease; if the old primary loses network to DCS, it **demotes/fences itself immediately** before a new primary promotes.
- HAProxy (or Kubernetes Service selector updated by Patroni) routes port `5432` to the single current leader and read-only port `5433` to healthy replicas within lag threshold.
- **Managed Cloud equivalents:** AWS Aurora PostgreSQL (multi-AZ), RDS Multi-AZ DB Cluster (2 readable standbys), Cloud SQL HA, Neon/Supabase HA.

### MySQL 8.x: InnoDB Cluster / Group Replication + MySQL Router
- Minimum **3 nodes** across 3 AZs (Paxos-based consensus; automatic primary election, GTID enforced).
- Managed: Aurora MySQL, RDS Multi-AZ Cluster, Vitess (for horizontal sharding).

### MongoDB 7+: Replica Set
- Odd number of voting members (minimum **3 data-bearing nodes**; avoid PSA arbiter-only configs in production because `w: "majority"` degrades badly when a data node goes down!).

---

## 3. Handling Read Replicas & Replication Lag

**Never send all reads blindly to replicas.** Replication lag is normally < 50 ms, but spikes to **seconds or minutes** during large backfills, `CREATE INDEX`, long analytics queries, or heavy write bursts.

### Routing Rules
| Read Operation | Route To | Why |
|---|---|---|
| Auth, session checks, RBAC, billing balances, checkout | **Primary** | Zero staleness tolerance |
| Immediate redirect after `POST`/`PUT` (**Read-Your-Writes**) | **Primary** (sticky session window 2–5s, or return mutated object from write API!) | Prevents "I just saved it and it disappeared!" bugs |
| Heavy dashboards, CSV exports, BI/dbt, admin search | **Read Replica** | Protects primary CPU/IO from noisy scans |
| Background reconciliation / non-critical feeds | **Read Replica** | Tolerates slight lag |

### PostgreSQL Standby Query Cancellation Trap
By default, long-running `SELECT` queries on a hot standby conflict with replayed `VACUUM` cleanup on the primary and get killed with `ERROR: canceling statement due to conflict with recovery` (or stall replication if `hot_standby_feedback = on`!).
- **Analytics replica:** set `max_standby_streaming_delay = 300s` (accept temporary lag during big reports) and keep `hot_standby_feedback = off` if you cannot risk bloating the primary.
- **Dedicated OLTP failover standby:** keep it **free of ad-hoc BI queries** so it never lags behind!

---

## 4. Monitoring Replication Health

| Metric | PostgreSQL Query / Source | Warning | Critical |
|---|---|---|---|
| Replay lag (bytes) | `pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn)` | > 16 MB | > 256 MB |
| Replay lag (time) | `EXTRACT(EPOCH FROM now() - pg_last_xact_replay_timestamp())` on replica | > 2 s | > 15 s |
| Inactive replication slot | `pg_replication_slots WHERE NOT active` | Any inactive > 10m | Retained WAL > 10 GB |
| MySQL replica lag | `SHOW REPLICA STATUS` (`Seconds_Behind_Source`) | > 2 s | > 15 s |
| MongoDB optime lag | `rs.status()` / `rs.printSecondaryReplicationInfo()` | > 2 s | > 10 s |

> **Alerting rule:** Note that on an *idle* PostgreSQL primary, `now() - pg_last_xact_replay_timestamp()` grows even when lag is 0 bytes! Always pair time lag with byte lag (`replay_lsn < pg_current_wal_lsn()`).

---

## 5. Logical Replication & CDC (Debezium / Outbox / Zero-Downtime Upgrades)

Use PostgreSQL **Logical Replication** (`wal_level = logical`) for:
1. **Zero-downtime major-version upgrades** (e.g., PG 16 -> PG 17 when `pg_upgrade` downtime isn't acceptable).
2. **CDC pipelines** to Kafka/ClickHouse/Snowflake/Elasticsearch without hammering the primary with polling queries.
3. **Critical caveats:**
   - DDL does **not** replicate automatically—apply schema changes manually in sync (expand on target first, wait, then source).
   - Sequences do **not** replicate automatically—advance sequences on target before cutover!
   - Tables without a `PRIMARY KEY` (or `REPLICA IDENTITY FULL`) break `UPDATE`/`DELETE` replication.
   - Always set **`max_slot_wal_keep_size = 50GB`** so a broken consumer can never fill the primary's disk!

---

## 6. Failover Readiness Rules

- **DNS TTL:** Keep internal DB endpoint DNS TTL short (<= 5–10s) and configure app connection pool `maxLifetimeSeconds` (e.g., 30 min) + aggressive error eviction so stale TCP connections to a demoted primary don't hang.
- **No hardcoded IP addresses** in app configs—always connect via cluster writer/reader VIP/DNS endpoints.
- **Application resilience:** Retry **read-only idempotent** queries and **connection reset** errors during failover windows (~5–20s blip) with jittered backoff.
- **Split-brain prevention:** Never manually promote a standby while the old primary might still accept writes without first fencing/stopping the old primary (STONITH / network revoke / read-only).
