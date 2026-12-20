# Transactions, Isolation Levels & Locking

> **Scope:** Concurrency control, anomaly prevention, deadlock elimination, and queue/idempotency locking patterns for PostgreSQL 16/17 and MySQL 8.x.  
> **Rule:** Never hold a database transaction open across HTTP calls, payment gateway requests, email sends, or user think-time.

---

## 1. Isolation Levels & Engine Defaults

| Anomaly | Read Uncommitted | Read Committed | Repeatable Read | Serializable |
|---|---|---|---|---|
| Dirty Read | Possible (PG treats as RC) | Prevented | Prevented | Prevented |
| Non-Repeatable Read | Possible | Possible | Prevented | Prevented |
| Phantom Read | Possible | Possible | **Prevented in PG** (MVCC snapshot); **prevented in MySQL InnoDB** via gap/next-key locks | Prevented |
| Serialization Anomaly (Write Skew) | Possible | Possible | **Possible!** | **Prevented** (SSI in PG) |

### Crucial Engine Differences
- **PostgreSQL default:** `READ COMMITTED`.
  - `REPEATABLE READ` uses Snapshot Isolation (never takes gap locks; can throw `40001 serialization_failure` on concurrent row updates — **always retry**).
  - `SERIALIZABLE` uses **SSI** (Serializable Snapshot Isolation): readers never block writers, but conflicts raise `40001` and **require retry logic in the application**.
- **MySQL 8.x InnoDB default:** `REPEATABLE READ`.
  - Uses **next-key locks (record + gap locks)** on locking reads (`FOR UPDATE`, `UPDATE ... WHERE`) which dramatically increases deadlock probability compared to PG.
  - Many high-concurrency OLTP MySQL fleets explicitly run `READ COMMITTED` + `binlog_format = ROW` (disables gap locks on non-unique scans).

---

## 2. Preventing Lost Updates & Double Spends

Choose the right concurrency pattern for the exact invariant:

### Pattern A: Atomic Conditional Update (Preferred for counters / balance guards)
Single statement, zero extra round-trips, works safely under `READ COMMITTED`:
```sql
-- Fails safely (0 rows affected) if insufficient balance!
UPDATE billing.wallets
SET balance_minor = balance_minor - $1,
    updated_at    = now()
WHERE tenant_id = $2
  AND id = $3
  AND balance_minor >= $1
RETURNING id, balance_minor;
```
> **Never** read `balance` into application memory, check `if (balance >= amount)`, and issue `SET balance = newBalance`. That is a classic TOCTOU race condition.

### Pattern B: Optimistic Concurrency Control (Best for user-edited records: CRM deals, ERP drafts)
```sql
UPDATE crm.deals
SET stage      = $1,
    version    = version + 1,
    updated_at = now()
WHERE tenant_id = $2
  AND id = $3
  AND version = $4
RETURNING version;
-- If 0 rows returned -> return HTTP 409 Conflict (stale version)
```

### Pattern C: Pessimistic Row Locking (`FOR UPDATE` / `FOR NO KEY UPDATE`)
Use **only** for short transactions reading multiple rows before writing:
```sql
BEGIN;
SET LOCAL lock_timeout = '2s';
SET LOCAL statement_timeout = '5s';

-- PostgreSQL: prefer FOR NO KEY UPDATE when not modifying PK/UNIQUE columns
-- (does not block concurrent FK checks on child inserts!)
SELECT id, balance_minor
FROM billing.accounts
WHERE tenant_id = $1
  AND id = ANY($2::uuid[])
ORDER BY id ASC          -- <-- deterministic lock ordering prevents deadlocks!
FOR NO KEY UPDATE;

-- perform ledger inserts & balance updates...
COMMIT;
```

### Pattern D: Advisory Locks (PostgreSQL — Cross-Row / Singleton Jobs)
Use **transaction-scoped** advisory locks (`pg_advisory_xact_lock`), **never** session-scoped locks behind PgBouncer transaction pooling!
```sql
-- Acquire tenant+year scoped lock for sequential invoice numbering; auto-released at COMMIT/ROLLBACK
SELECT pg_advisory_xact_lock(
  hashtextextended($1::text || ':' || $2::text, 0)
);
```
> Better yet for sequential invoice numbers: maintain a dedicated `invoice_sequences (tenant_id, fiscal_year, last_value)` row and use `INSERT ... ON CONFLICT DO UPDATE SET last_value = invoice_sequences.last_value + 1 RETURNING last_value` inside the **same** transaction that inserts the invoice (so rolled-back transactions do not leave legal numbering gaps!).

---

## 3. PostgreSQL Lock Queue Safety

In PostgreSQL, locks queue strictly FIFO by conflicting mode. A migration waiting for `ACCESS EXCLUSIVE` **blocks all subsequent `SELECT` queries behind it**, causing immediate site-wide outage even if the DDL itself runs in 1 ms!

```sql
-- Mandatory prefix on EVERY DDL / lock-sensitive transaction
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '15s';
```
If lock acquisition times out, abort cleanly and retry with jittered exponential backoff rather than piling up queued readers.

### Inspecting Blocked Queries (PostgreSQL 16/17)
```sql
SELECT
  blocked.pid AS blocked_pid,
  blocked.state AS blocked_state,
  now() - blocked.query_start AS blocked_duration,
  pg_blocking_pids(blocked.pid) AS blocking_pids,
  left(blocked.query, 100) AS blocked_query,
  left(blocker.query, 100) AS blocking_query
FROM pg_stat_activity blocked
JOIN LATERAL unnest(pg_blocking_pids(blocked.pid)) AS bp(pid) ON true
JOIN pg_stat_activity blocker ON blocker.pid = bp.pid
WHERE blocked.wait_event_type = 'Lock'
ORDER BY blocked_duration DESC;
```

### Idle-in-Transaction Protection
Configure globally to stop crashed/buggy workers from holding locks and pinning MVCC horizons (blocking `VACUUM`!):
```ini
idle_in_transaction_session_timeout = 30s
transaction_timeout = 60s        # PostgreSQL 17+
lock_timeout = 5s
```

---

## 4. Transactional Job Queue (`SKIP LOCKED`)

Safe concurrent multi-worker dequeue without Redis or external broker for transactional outbox / email / webhook delivery:

```sql
WITH next_jobs AS (
  SELECT id
  FROM core.outbox_events
  WHERE status = 'pending'
    AND available_at <= now()
  ORDER BY available_at ASC, id ASC
  LIMIT 25
  FOR UPDATE SKIP LOCKED
)
UPDATE core.outbox_events o
SET status     = 'processing',
    locked_at  = now(),
    attempts   = o.attempts + 1
FROM next_jobs
WHERE o.id = next_jobs.id
RETURNING o.id, o.tenant_id, o.topic, o.payload;
```
> **Note:** In MySQL 8.0+, `SELECT ... FOR UPDATE SKIP LOCKED` is also supported. Always add a reaper job that resets stuck `'processing'` rows whose `locked_at < now() - interval '5 minutes'` back to `'pending'` (or `'dead_letter'` after `max_attempts`).

---

## 5. Retry Policy for Transient Errors

Wrap idempotent transaction units in a bounded retry helper (max 3–5 attempts, jittered backoff 25–250 ms) **only** for retryable SQLSTATE codes:

| Condition | PostgreSQL SQLSTATE | MySQL Error Code |
|---|---|---|
| Serialization failure | `40001` | — |
| Deadlock detected | `40P01` | `1213` (`ER_LOCK_DEADLOCK`) |
| Lock wait timeout | `55P03` | `1205` (`ER_LOCK_WAIT_TIMEOUT`) |

**Never** blindly retry `23505` (unique violation), `23503` (FK violation), `23514` (check violation), or application business-rule errors—handle those explicitly.

---

## 6. Deadlock Prevention Rules

1. **Always lock rows in a consistent canonical order** (`ORDER BY id ASC`, parent before child).
2. **Keep transactions tiny** — validate inputs, hash passwords, render PDFs, and call external APIs *before* `BEGIN`.
3. **Never mix DDL and high-QPS DML** in the same transaction.
4. **Index every FK** so delete/update parent checks never lock entire child tables.
5. **Log full deadlock graphs:** PostgreSQL `log_lock_waits = on`, `deadlock_timeout = 1s`; MySQL `innodb_print_all_deadlocks = ON`.
6. **Transactional Outbox over 2PC:** When publishing domain events to Kafka/SQS/webhooks, write the event row inside the local DB transaction and let a relay worker publish asynchronously with at-least-once delivery + consumer idempotency.
