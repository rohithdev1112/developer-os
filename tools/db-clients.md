# Database Clients, Migration Tools & Query Diagnostics

Approved CLI and GUI tooling for **PostgreSQL 16/17, MySQL 8.x, MongoDB 7+, and Redis**, with strict read-only safety practices for non-local environments.

---

## 1. CLI & GUI Client Matrix

| Database | Primary CLI | Recommended GUI / IDE Client | Safe Default Role |
|---|---|---|---|
| **PostgreSQL 16/17** | `psql` | **DBeaver** / **pgAdmin 4** / VS Code **SQLTools (PG)** | Read-only + `default_transaction_read_only = on` |
| **MySQL 8.x** | `mysql` / `mysqlsh` | **DBeaver** / **MySQL Workbench** / **TablePlus** | `SELECT`-only account for inspection |
| **MongoDB 7+** | `mongosh` | **MongoDB Compass** / VS Code **MongoDB Extension** | `read` role on target DB only |
| **Redis** | `redis-cli` | **Redis Insight** | Dedicated ACL user (disable `FLUSHALL`/`CONFIG`) |

> **Production Safety Rule:** Configure GUI connections to staging/prod replicas with distinct color banners (e.g., red border in DBeaver/TablePlus), **manual commit mode** (auto-commit OFF), and read-only transaction mode. Never store production credentials in unencrypted workspace files.

---

## 2. Diagnostic Queries (Copy-Paste Reference)

### PostgreSQL
```sql
-- Inspect query plan and actual row counts/buffers (use SELECT only on prod!)
EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
SELECT id, status, created_at
FROM invoices
WHERE tenant_id = '<TENANT_UUID>'
ORDER BY created_at DESC
LIMIT 25;

-- Check active slow/blocked queries
SELECT pid, now() - query_start AS duration, state, wait_event_type, left(query, 120) AS query
FROM pg_stat_activity
WHERE state <> 'idle'
ORDER BY duration DESC;

-- Check unused indexes (candidates for careful review)
SELECT schemaname, relname AS table_name, indexrelname AS index_name, idx_scan,
       pg_size_pretty(pg_relation_size(indexrelid)) AS index_size
FROM pg_stat_user_indexes
WHERE idx_scan = 0
ORDER BY pg_relation_size(indexrelid) DESC;
```

### MySQL 8.x
```sql
-- Inspect execution plan
EXPLAIN ANALYZE
SELECT id, status, created_at
FROM invoices
WHERE tenant_id = '<TENANT_UUID>'
ORDER BY created_at DESC
LIMIT 25;

-- Inspect active queries
SELECT id, user, host, db, time, state, left(info, 120) AS query
FROM information_schema.processlist
WHERE command <> 'Sleep'
ORDER BY time DESC;
```

### MongoDB 7+
```javascript
// Verify index usage (look for IXSCAN, avoid unexpected COLLSCAN)
db.invoices.find({ tenantId: "<TENANT_UUID>", status: "open" })
  .sort({ createdAt: -1 })
  .limit(25)
  .explain("executionStats");

// Check existing indexes
db.invoices.getIndexes();
```

### Redis
```bash
# Non-blocking key scanning (NEVER run KEYS * in production)
redis-cli --scan --pattern "session:*" | head -n 50

# Memory usage & latency diagnostics
redis-cli --stat
redis-cli --bigkeys
```

---

## 3. Schema Migration & Seeding Tools

| Stack | Recommended Tool | Zero-Downtime Discipline |
|---|---|---|
| **Node / TS (Postgres/MySQL)** | **Drizzle Kit** or **Prisma Migrate** | Expand-and-contract; review generated SQL before merging |
| **Raw SQL / Polyglot** | **Flyway**, **Liquibase**, or **dbmate** | Versioned, reversible migrations committed to Git |
| **PHP / Laravel** | **Laravel Migrations** + **Factories/Seeders** | Never modify already-released migrations; seed realistic anonymized data |
| **MongoDB** | `migrate-mongo` | Versioned collection/index migrations with idempotent `up`/`down` |

### Safe Migration Rules
- Run `squawk` (Postgres) on migration SQL to catch `ACCESS EXCLUSIVE` table locks, missing `CONCURRENTLY` index builds, and unsafe default rewrites.
- Always test both `up` and `down` (or forward rollback strategy) against a seeded copy before staging deployment.
- Keep schema migrations separate from destructive data backfills/column drops across releases.

---

## 4. Backup & Anonymization Hygiene

- **Automated verification:** A backup is untested until restored into an isolated instance.
- **No raw production PII on laptops:** Always run an anonymization/masking script when exporting staging/dev snapshots (strip emails, phones, tokens, tax IDs, payment refs).
- **Encrypt dumps at rest:** Never leave plaintext `.sql` or `.archive` dumps inside a Git workspace or synced cloud folder.
