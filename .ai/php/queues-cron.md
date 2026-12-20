# Queues, Workers & Cron Idempotency

> **Scope:** Reliable asynchronous job execution, transactional outbox, retry/DLQ discipline, graceful worker shutdown, and overlap-safe scheduled tasks in PHP.

---

## 1. Delivery Semantics & Idempotency Contract

Every queue backend (Redis, SQS, RabbitMQ, PostgreSQL) provides **at-least-once** delivery—never assume exactly-once. Every job handler **must** be safe to execute multiple times with identical payload.

### 1.1 Idempotency Enforcement Mechanisms
1. **Database unique constraint (primary source of truth):** Include an `idempotency_key` / `(tenant_id, external_event_id)` `UNIQUE` constraint on target ledger/webhook/effect tables. Use `INSERT ... ON CONFLICT DO NOTHING` or catch unique violation (`23505`).
2. **State-machine guard:** Perform conditional updates (`UPDATE invoices SET status = 'emailed', emailed_at = NOW() WHERE id = :id AND emailed_at IS NULL`) and check affected row count before triggering external side effects.
3. **External provider idempotency key:** Pass a deterministic key derived from the domain record ID (`invoice:{id}:charge:v1`) to Stripe/payment/email APIs.
4. **Redis lock (best-effort optimization only):** Atomic `SET key token NX PX ttl_ms` with Lua compare-and-delete release. Never rely solely on Redis locks for financial correctness—TTL expiry under GC/network stalls allows overlapping execution.

---

## 2. Transactional Outbox (Dual-Write Elimination)

Never commit to PostgreSQL/MySQL and separately push to Redis/SQS inside the same request without failure protection—a crash or Redis blip between the two silently drops events, while publishing before commit emits phantom jobs for rolled-back transactions.

**Required pattern for critical events (billing, ledger, webhooks, user provisioning):**
1. Inside the business DB transaction, write domain rows **and** insert a row into `outbox_events (id, tenant_id, event_type, payload_json, trace_context, created_at, published_at)`.
2. Commit once atomically.
3. A lightweight relay worker polls unpublished rows with `SELECT ... FROM outbox_events WHERE published_at IS NULL ORDER BY created_at LIMIT 100 FOR UPDATE SKIP LOCKED`, publishes to the broker, and sets `published_at = NOW()`.
4. Consumers deduplicate by `event.id`.
5. Prune published outbox rows older than retention window (e.g., 14–30 days) via partitioned drops or batched deletes.

In Laravel, always combine `ShouldDispatchAfterCommit` with the outbox pattern for high-value financial or webhook events.

---

## 3. Job Payload Hygiene

- **Pass identifiers, not stale entities:** Serialize primitive UUIDs/DTOs (`tenantId`, `invoiceId`, `eventId`, `traceparent`, `attempt`). Never serialize full Eloquent models carrying stale column snapshots or sensitive columns.
- **No secrets or unnecessary PII:** Do not put passwords, raw tokens, PANs, or full personal documents inside queue payloads (brokers are logged, inspected in DLQs, and persisted in snapshots).
- **Mandatory tenant & trace context:** Propagate `tenant_id` and W3C `traceparent` explicitly on every dispatched message. Worker middleware binds tenant scope before handler runs and resets it in `finally` to prevent cross-tenant leakage between consecutive jobs in the same long-lived worker process!
- **Schema versioning:** Add a `schema_version` field or keep payload changes backward-compatible (additive optional fields) during rolling deploys so new workers read old queued jobs and old workers tolerate new fields during rollback windows.

---

## 4. Retry Strategy, Backoff & Dead Letter Queues (DLQ)

Classify failures explicitly:
- **Transient (retryable):** Network timeouts, `429 Rate Limited`, `502/503/504`, DB serialization deadlock (`40001`).
- **Permanent (fail fast to DLQ):** Malformed payload, invalid schema, entity deleted, HTTP `400/401/403/404/422` from downstream API, authorization failure.

Retry configuration:
- Bounded `max_attempts` (typically 3–8 depending on SLO).
- **Exponential backoff with full jitter** to prevent thundering herds after downstream recovery:
  `delay = random_int(0, min($maxDelay, $baseDelay * (2 ** $attempt)))`
- Configure explicit `timeout` shorter than broker visibility timeout (`SQS VisibilityTimeout >= 6 × job timeout` or Redis `retry_after > job timeout`). Otherwise a slow job is redelivered *while still executing*.
- Alert on DLQ depth > 0 (or rate increase) and queue oldest-message age breaching SLO.
- Build an authenticated, audited CLI command/runbook to inspect redacted DLQ messages and replay by ID or batch with rate limiting.

---

## 5. Worker Process Lifecycle & Memory Safety

PHP workers run continuously—treat memory leaks, stale connections, and deploys seriously:

- Run under `systemd` or `supervisor` with automatic restart and `stopwaitsecs` ≥ max job timeout + grace buffer.
- Handle `SIGTERM`/`SIGINT` via `pcntl_async_signals(true)`: finish the current job cleanly, stop polling new jobs, exit `0`.
- Bound worker lifetime to reclaim memory/OPcache drift:
  - Laravel: `php artisan queue:work --queue=critical,default,low --sleep=1 --tries=5 --timeout=60 --max-jobs=1000 --max-time=3600 --memory=256`
  - Symfony Messenger: `php bin/console messenger:consume async --time-limit=3600 --limit=1000 --memory-limit=256M`
- Reset static state, DB/Redis reconnection health checks, locale, and tenant context after every job.
- Isolate queues by priority and latency profile (`critical`, `default`, `bulk-exports`, `webhooks`) so a massive CSV export never starves password-reset emails or payment webhooks.
- Always restart workers gracefully during deploys (`php artisan queue:restart` or `SIGQUIT`/`SIGTERM` via systemd) so workers pick up the new release symlink.

---

## 6. Cron & Scheduled Task Reliability

- **Single-leader execution:** In multi-instance deployments, enforce distributed locking (`->onOneServer()->withoutOverlapping(expiresAt: 10)` in Laravel using Redis cache lock, or `flock -n /run/lock/job.lock` for single-host cron). Always set a lock TTL/expiry so a crashed worker never deadlocks future runs.
- **Keep cron thin:** Scheduler entries should dispatch queued jobs rather than running heavy inline processing that blocks subsequent cron ticks.
- **Idempotent catch-up:** Design scheduled jobs around explicit time windows (`WHERE due_at <= :cutoff AND processed_at IS NULL`) so missed ticks recover automatically on the next run.
- **Dead-man switch heartbeat:** Emit a completion ping to an external heartbeat monitor (e.g., Healthchecks/Cronitor/Prometheus `last_success_timestamp_seconds` alert) after every critical cron (billing, backups, reconciliation). Alert on *silence*, not just explicit exceptions.
- **Timezone clarity:** Run host cron and scheduler strictly in UTC; apply tenant timezones explicitly in business queries when computing local billing cycles.
