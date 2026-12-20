# Connection Pooling & Sizing Standards

> **Scope:** Connection pool sizing math, PgBouncer (PostgreSQL), ProxySQL / RDS Proxy (MySQL), and client-side pool safety for serverless, containerized, and monolithic workloads.  
> **Core Problem:** Every PostgreSQL backend process consumes ~5–15 MB RAM plus OS scheduling/snapshot overhead. Opening 1,000+ active connections directly to Postgres destroys throughput via lock/context-switch thrashing.

---

## 1. The Pool Sizing Formula

Optimal **active DB connections** (not idle pooler clients!) is far smaller than most teams assume:

$$\text{Optimal DB Connections} \approx (2 \times \text{vCPU cores}) + \text{effective\_spindle\_count}$$

For modern cloud NVMe/SSD OLTP databases:
- **8 vCPU primary:** ~20–40 active DB connections (hard ceiling ~100–200).
- **16 vCPU primary:** ~40–80 active DB connections.
- **32 vCPU primary:** ~80–120 active DB connections.

**Do NOT blindly set `max_connections = 2000`.** Instead, put a connection multiplexer (**PgBouncer** / **RDS Proxy** / **ProxySQL**) in front of the database to absorb 5,000–20,000 app/serverless connections onto ~40–80 real server connections.

### Per-Instance App Pool Math
```text
total_app_connections = num_pods * pool_max_per_pod
```
- Example: 20 Kubernetes pods × 10 pool max = 200 app connections -> **must** connect through PgBouncer (`default_pool_size = 40`), NOT straight to Postgres!
- Account for **blue/green & rolling deploys** doubling pod counts temporarily (`2 × num_pods`).
- Reserve **5–10%** of `max_connections` (`superuser_reserved_connections` in PG) for emergency DBA access, migrations, and replication.

---

## 2. PgBouncer (PostgreSQL) — Production Config

```ini
[databases]
app_prod = host=pg-primary.internal port=5432 dbname=app_prod pool_size=40 reserve_pool=10

[pgbouncer]
listen_addr = 0.0.0.0
listen_port = 6432
auth_type = scram-sha-256
auth_file = /etc/pgbouncer/userlist.txt

# Transaction pooling is mandatory for massive multiplexing / serverless
pool_mode = transaction
max_client_conn = 5000
default_pool_size = 40
min_pool_size = 10
reserve_pool_size = 10
reserve_pool_timeout = 3
max_db_connections = 80                # Hard cap against runaway misconfig

# Prepared statements (PgBouncer 1.21+!)
max_prepared_statements = 200          # Enables Prisma/pgx/JDBC prepared statements in txn mode

# Timeouts (fail fast instead of hanging threads)
query_wait_timeout = 10
server_idle_timeout = 300
server_lifetime = 3600
client_idle_timeout = 60
server_reset_query = DISCARD ALL       # Only used in session mode; transaction mode resets automatically via app `SET LOCAL`

# Observability
stats_users = pgbouncer_stats
log_connections = 0                    # Too noisy at scale
log_disconnections = 0
```

### Transaction Mode Safety Matrix (CRITICAL)

Because PgBouncer returns the server connection to the pool immediately after `COMMIT`/`ROLLBACK`, **session-scoped state leaks between unrelated clients/tenants!**

| Feature | Safe in `transaction` mode? | Safe Alternative / Rule |
|---|---|---|
| `SET LOCAL app.current_tenant_id = ...` | **YES** (scoped to txn) | **Always** wrap in explicit `BEGIN ... COMMIT` |
| `SET app.current_tenant_id = ...` (session!) | **NO — CATASTROPHIC TENANT LEAK!** | **NEVER** use bare `SET`! |
| `pg_advisory_xact_lock(...)` | **YES** | Auto-released at txn end |
| `pg_advisory_lock(...)` (session!) | **NO** | Locks stick on shared backend forever |
| `LISTEN` / `NOTIFY` | **NO** | Use dedicated **session-mode** port/pool or direct connection |
| `TEMP TABLE` | **NO** | Use CTEs or `ON COMMIT DROP` inside a single txn |
| `DECLARE CURSOR ... WITH HOLD` | **NO** | Use keyset pagination |
| Prepared statements (named) | **YES on PgBouncer 1.21+** with `max_prepared_statements > 0` | Otherwise disable prepared statements in driver (`?pgbouncer=true` / `prepare: false`) |
| `CREATE INDEX CONCURRENTLY` / migrations | **NO** (requires session & no txn wrapper) | Always connect **migrator directly** (bypass pooler) or to a dedicated session-mode pool |

### Separate Pools by Workload Class
Never let a slow analytics/export query starve OLTP auth/checkout requests:
- `app_oltp` (transaction mode, `statement_timeout = 5s`, `pool_size = 40`).
- `app_workers` (transaction mode, `statement_timeout = 30s`, `pool_size = 15`).
- `app_migrator` (direct or session mode, bypasses pooler).
- `app_analytics` (routes to **read replica**!).

---

## 3. Serverless / Lambda / Edge Environments

- AWS Lambda / Vercel / Cloud Functions scale from 0 -> 1,000 instances in seconds; standard per-process pools (`poolSize: 10`) instantaneously open 10,000 connections and crash the DB.
- **Required mitigations:**
  1. **Always** sit behind PgBouncer / RDS Proxy / Supabase Supavisor / Neon HTTP pooler.
  2. Set client pool `max = 1` (or `2`) per serverless isolate, instantiate pool **outside** the handler (reuse warm containers), and set short `connectionTimeoutMillis` (2–3s).
  3. Consider HTTP/WebSocket serverless DB proxies where supported for short-lived Edge isolates.

---

## 4. MySQL 8.x Pooling (ProxySQL / RDS Proxy)

- **ProxySQL** enables connection multiplexing (similar to PgBouncer transaction mode) plus automatic read/write splitting based on regex query rules (`SELECT ...` -> reader hostgroup, `SELECT ... FOR UPDATE` and writes -> writer hostgroup).
- Note: ProxySQL disables multiplexing for a connection automatically if it detects `LAST_INSERT_ID()`, user variables (`@var`), temporary tables, or `GET_LOCK()`.
- Tune `thread_handling` (MySQL Enterprise / Percona thread pool) when exceeding ~200 concurrent active queries.

---

## 5. Application Client Pool Best Practices

```typescript
// Example node-postgres (`pg`) production settings
const pool = new Pool({
  connectionString: process.env.DATABASE_URL, // Points to PgBouncer :6432
  max: 10,                          // Keep small per container!
  min: 2,
  idleTimeoutMillis: 30_000,
  connectionTimeoutMillis: 3_000,   // Fail fast under saturation (don't hang for 60s)
  maxLifetimeSeconds: 1800,         // Recycle cleanly across DNS/failover rotations
  application_name: "billing-api",  // CRITICAL for pg_stat_activity debugging!
});

pool.on("error", (err) => {
  logger.error({ err }, "Unexpected idle pg client error");
});
```

**Always set:**
1. **`application_name`** on every service/worker pool so DBAs can identify offenders instantly in `pg_stat_activity` / `performance_schema`.
2. **Short `connectionTimeoutMillis` (2–5s)** + circuit breaker so pool exhaustion returns `503 Service Unavailable` rapidly instead of cascading timeouts.
3. **Graceful shutdown:** On `SIGTERM`, stop accepting HTTP traffic, wait for in-flight requests, then call `pool.end()` cleanly.
4. **Always release clients in `finally`** — leaked checked-out clients exhaust the pool permanently.

---

## 6. Key Monitoring Metrics & Alerts

| Metric | Warning | Critical | Action |
|---|---|---|---|
| PgBouncer `cl_waiting` | > 10 for 30s | > 50 or `maxwait > 1s` | Slow queries holding txns? Or bump `pool_size` if DB CPU < 60% |
| DB active connections (non-idle) | > 2 × vCPU sustained | > 4 × vCPU | Check lock waits / missing indexes / idle-in-txn |
| `idle in transaction` count | > 5 | > 20 or age > 30s | Buggy app holding txn across I/O |
| Total connections vs `max_connections` | > 75% | > 90% | Ensure all services route via pooler |
| App pool acquire latency p99 | > 25 ms | > 100 ms | Profile slow queries holding connections |
