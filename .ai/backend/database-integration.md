# Database Integration, Pooling & Transactional Outbox Standard

> **Scope:** PostgreSQL 16/17 (primary), MySQL 8.x, and MongoDB 7+ connection pooling, transaction isolation, retries, transactional outbox, and zero-downtime migrations.  
> **Companion Specs:** [multi-tenancy.md](./multi-tenancy.md) · [repository-pattern.md](./repository-pattern.md) · [idempotency.md](./idempotency.md)

---

## 1. Connection Pooling & Timeouts

Configure every database pool explicitly — never rely on unbounded defaults:

- **PostgreSQL (`pg` + PgBouncer in transaction mode):**
  - App pool per pod: `max: 10–20` (size using formula `(pods * max) <= 0.8 * db_max_connections`, or multiplex via PgBouncer).
  - `connectionTimeoutMillis: 3_000` (fail fast rather than queuing requests into memory exhaustion).
  - `idleTimeoutMillis: 30_000`.
  - Session safety settings on pool connect or role config:
    - `statement_timeout = '5s'` (OLTP API role; separate longer timeout for analytics replica role).
    - `lock_timeout = '2s'` (prevents pileups behind DDL locks or long row locks).
    - `idle_in_transaction_session_timeout = '10s'` (kills abandoned transactions holding locks).
  - Enable TLS (`ssl: { rejectUnauthorized: true, ca: ... }`) in staging/production — never `rejectUnauthorized: false`.
- **Read/Write Splitting:** Route heavy reporting, exports, and analytics queries to a read replica pool. Keep read-after-write flows (just-created records, billing state, auth checks) strictly on the **primary** to avoid replication-lag bugs.

---

## 2. Transaction Isolation & Retry Helper

- Default: `READ COMMITTED` + explicit `SELECT ... FOR UPDATE` or atomic `UPDATE ... WHERE version = $v` / conditional `UPDATE balance SET amount = amount - $d WHERE amount >= $d`.
- Use `SERIALIZABLE` (or `REPEATABLE READ`) for complex multi-row invariants (e.g., cross-account transfers, inventory allocation) and **always wrap in a bounded retry loop** handling PostgreSQL `40001` (`serialization_failure`) and `40P01` (`deadlock_detected`):

```ts
import type { Pool, PoolClient } from 'pg';

const RETRYABLE_PG_CODES = new Set(['40001', '40P01']);

export async function withRetryableTenantTx<T>(
  pool: Pool,
  tenantId: string,
  fn: (client: PoolClient) => Promise<T>,
  options: { isolationLevel?: 'READ COMMITTED' | 'REPEATABLE READ' | 'SERIALIZABLE'; maxAttempts?: number } = {},
): Promise<T> {
  const maxAttempts = options.maxAttempts ?? 3;
  const isolation = options.isolationLevel ?? 'READ COMMITTED';

  for (let attempt = 1; attempt <= maxAttempts; attempt++) {
    const client = await pool.connect();
    try {
      await client.query(`BEGIN ISOLATION LEVEL ${isolation}`);
      await client.query('SELECT set_config($1, $2, true)', ['app.tenant_id', tenantId]);
      const result = await fn(client);
      await client.query('COMMIT');
      return result;
    } catch (err) {
      await client.query('ROLLBACK').catch(() => {
        /* rollback failure after dropped socket; release handles cleanup */
      });
      const code = typeof err === 'object' && err !== null && 'code' in err ? String((err as { code: unknown }).code) : '';
      if (RETRYABLE_PG_CODES.has(code) && attempt < maxAttempts) {
        const jitterMs = Math.floor(Math.random() * 50) + attempt * 25;
        await new Promise((resolve) => setTimeout(resolve, jitterMs));
        continue;
      }
      throw err;
    } finally {
      client.release();
    }
  }
  throw new Error('Unreachable retry state');
}
```

---

## 3. Transactional Outbox Pattern (Zero Lost Events)

Never write to PostgreSQL *and* call BullMQ/Kafka/RabbitMQ/SMTP in the same handler without an outbox — a crash between the two causes silent permanent inconsistency.

```sql
CREATE TABLE outbox_events (
  id              UUID        PRIMARY KEY,
  tenant_id       UUID        NOT NULL,
  aggregate_type  TEXT        NOT NULL,
  aggregate_id    UUID        NOT NULL,
  event_type      TEXT        NOT NULL,  -- e.g. 'invoice.issued.v1'
  payload         JSONB       NOT NULL,
  status          TEXT        NOT NULL DEFAULT 'pending'
                              CHECK (status IN ('pending', 'published', 'failed')),
  attempts        SMALLINT    NOT NULL DEFAULT 0,
  next_attempt_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_error      TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  published_at    TIMESTAMPTZ
);

CREATE INDEX idx_outbox_pending
  ON outbox_events (next_attempt_at, created_at)
  WHERE status = 'pending';
```

### Outbox Relay Worker (`SKIP LOCKED`)
Multiple relay instances poll safely without contending on the same rows:
```sql
WITH claimed AS (
  SELECT id
  FROM outbox_events
  WHERE status = 'pending' AND next_attempt_at <= NOW()
  ORDER BY next_attempt_at, created_at
  LIMIT 50
  FOR UPDATE SKIP LOCKED
)
SELECT o.*
FROM outbox_events o
JOIN claimed c ON c.id = o.id;
```
Relay publishes each message with `jobId: event.id` (deduplication key) to the queue/broker, then marks `status = 'published', published_at = NOW()`. Consumers **must** still be idempotent because relay crashes right after publish cause at-least-once redelivery. Purge published rows older than 7–14 days via partitioned drops or batched deletes.

---

## 4. Zero-Downtime Migrations (Expand → Backfill → Contract)

1. **Expand:** Add nullable column or new table; create indexes using `CREATE INDEX CONCURRENTLY` (never block writes!). Always verify `lock_timeout = '2s'` in migration runner.
2. **Dual-write & Backfill:** Deploy app writing both old & new shapes; backfill historical rows in small throttled batches (e.g., 1,000 rows/batch with sleep to avoid replication lag and WAL spikes).
3. **Verify & Switch Reads:** Check row parity; flip reads to new column/table. Add `NOT NULL` safely via `CHECK (col IS NOT NULL) NOT VALID` → `VALIDATE CONSTRAINT` (no full table lock!) → `SET NOT NULL`.
4. **Contract (later deploy):** Drop old column/index only after all running app instances stop referencing it.

Never bundle destructive `DROP TABLE` / `DROP COLUMN` / column renames in the same deploy as code changes.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Connection storm takes down PostgreSQL | Cap pool size, deploy PgBouncer, enforce `connectionTimeoutMillis: 3s`. |
| Migration locks production table for 5 min | `lock_timeout = '2s'`, `CREATE INDEX CONCURRENTLY`, `NOT VALID` constraints. |
| Dual-write gap loses invoice email/ledger entry | Transactional outbox committed atomically with business state. |
| Read-replica lag shows "404 just after POST" | Pin read-after-write queries to primary pool. |
| MongoDB operator injection / missing txn | Validate scalars strictly with Zod; use replica-set sessions for multi-document atomicity. |
