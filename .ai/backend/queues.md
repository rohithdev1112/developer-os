# Message Queues & Event Streaming Standard

> **Scope:** BullMQ (Redis `noeviction`), SQS, RabbitMQ, and Kafka architecture, delivery guarantees, DLQ triage, backpressure, and poison-pill isolation.  
> **Companion Specs:** [background-jobs.md](./background-jobs.md) · [database-integration.md](./database-integration.md) · [caching.md](./caching.md) · [idempotency.md](./idempotency.md)

---

## 1. Queue Technology Selection

| Technology | Best For | Key Constraint |
|---|---|---|
| **PostgreSQL Outbox + Worker** | Low–medium volume (`< 500 msg/s`), zero extra infra, strict transactional guarantees. | Monitor vacuum/table bloat; partition/purge promptly. |
| **BullMQ (Redis `noeviction`)** | Node.js job queues, delayed jobs, rate-limited outbound workers, cron schedules, flows. | Dedicated Redis instance with `noeviction` + AOF persistence! |
| **AWS SQS (Standard/FIFO)** | Managed serverless durability, high spike absorption, zero Redis ops. | Standard is at-least-once/unordered; FIFO caps throughput per group. |
| **Kafka / Redpanda** | High-throughput event logs, replayable multi-consumer streaming, analytics pipelines. | High operational complexity; require schema registry & consumer lag alerts. |

---

## 2. Envelope Contract (Versioned & Tenant-Scoped)

Every queued message **must** be a small, versioned, self-describing pointer — **never** dump 5 MB base64 files or full mutable entity snapshots into queue payloads:

```ts
import { z } from 'zod';

export const queueEnvelopeSchema = <T extends z.ZodTypeAny>(payloadSchema: T) =>
  z.object({
    messageId: z.string().uuid(),
    eventType: z.string().min(1),         // e.g. 'invoice.issued'
    schemaVersion: z.number().int().min(1),
    tenantId: z.string().uuid(),
    correlationId: z.string().min(1),
    traceparent: z.string().optional(),
    occurredAt: z.string().datetime({ offset: true }),
    payload: payloadSchema,
  });
```

- Pass `messageId` (typically the `outbox_events.id`) as the broker's deduplication `jobId` to reduce duplicate executions.
- Re-validate payloads with Zod inside the consumer — older jobs remain in flight during rolling deploys.
- Make payload changes backward-compatible (additive optional fields) or bump `schemaVersion` and support `v1` + `v2` side-by-side until old jobs drain.

---

## 3. At-Least-Once Delivery & Consumer Idempotency

Every production queue delivers **at least once**. Design every handler assuming it may run **twice concurrently or sequentially**:
1. Wrap side effects in `withTenantTransaction` + `processed_messages` table (`PRIMARY KEY (consumer_name, message_id)`): `INSERT ... ON CONFLICT DO NOTHING` — if zero rows inserted, acknowledge and return immediately.
2. Pair with natural business guards (e.g., only email receipt if `receipt_sent_at IS NULL`, only post ledger entry with unique `UNIQUE (tenant_id, idempotency_key)`).

---

## 4. Retry Policy, Backoff & Dead-Letter Queues (DLQ)

- **Separate retryable vs permanent failures:**
  - *Retryable* (network timeout, `429`, `502/503/504`, PG `40001`/`40P01`): exponential backoff with jitter (`base * 2^attempt + rand`).
  - *Non-retryable* (Zod schema invalid, `404` deleted entity, business invariant rejected, `400` malformed email): throw `UnrecoverableError` to skip straight to DLQ without wasting retries.
- **DLQ Policy:**
  - Alert P1/P2 immediately when `dlq_count > 0` for financial/critical queues (P3 threshold for low-priority emails).
  - Never silently discard DLQ messages. Provide an authenticated ops runbook / admin script to inspect failure reason, fix root cause, and replay safely (re-enqueuing idempotently).
- **Bulkhead Queue Isolation:** Never put slow PDF renders, heavy CSV imports, and urgent password-reset emails in the same single queue! Partition into separate queues (`critical-auth`, `billing`, `webhooks-outbound`, `emails`, `exports-heavy`) with dedicated concurrency caps.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| BullMQ jobs disappear silently | Dedicated Redis with `maxmemory-policy noeviction` + `appendonly yes`. |
| Poison-pill job loops infinitely | Cap `attempts` (e.g., 5–8), move to DLQ, alert on-call. |
| Large noisy tenant stalls all queues | Group/fair-queue rate limiting + per-tenant in-flight caps + dedicated heavy queue. |
| Worker killed mid-job leaves stuck lock | Tune `lockDuration`/`stalledInterval` properly; design idempotent recovery. |
| Old worker crashes on newly deployed payload | Additive schema evolution + Zod versioned handlers during rolling deploy. |
| Missing observability into lag | Alert on **oldest pending message age** (e.g., `> 60s` for `critical-auth`), not just queue count. |
