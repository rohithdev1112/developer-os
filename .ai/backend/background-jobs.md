# Background Jobs, Workers & Scheduled Cron Standard

> **Scope:** Dedicated worker processes, idempotent job runners, distributed cron locking, graceful shutdown, and timeout/memory isolation.  
> **Companion Specs:** [queues.md](./queues.md) · [database-integration.md](./database-integration.md) · [nodejs.md](./nodejs.md) · [logging.md](./logging.md)

---

## 1. Separate Worker Runtime

Run background workers as a **separate process/deployment (`src/worker.ts`)**, never coupled inside the web API pod:
- Independent horizontal autoscaling based on queue lag / oldest message age.
- Heavy CPU/memory spikes (PDF renders, Excel/CSV exports, batch invoicing) never degrade HTTP API p99 latency.
- Dedicated DB pool with separate `statement_timeout` (e.g., `30s` for reports/batches vs `5s` for API).

---

## 2. BullMQ Worker Template (Strict TypeScript)

```ts
import { Worker, UnrecoverableError, type Job } from 'bullmq';
import type { Redis } from 'ioredis';
import { z } from 'zod';
import type { Logger } from '../logging/logger.js';

const sendInvoiceEmailPayload = z.object({
  messageId: z.string().uuid(),
  tenantId: z.string().uuid(),
  invoiceId: z.string().uuid(),
  recipientEmail: z.string().email(),
  traceparent: z.string().optional(),
});

export function createInvoiceEmailWorker(deps: {
  redis: Redis;
  logger: Logger;
  handler: (input: z.infer<typeof sendInvoiceEmailPayload>, signal: AbortSignal) => Promise<void>;
}) {
  const worker = new Worker(
    'invoice-emails',
    async (job: Job) => {
      const parsed = sendInvoiceEmailPayload.safeParse(job.data);
      if (!parsed.success) {
        // Schema corruption is permanent — do not burn retries
        throw new UnrecoverableError(`Invalid job payload: ${parsed.error.message}`);
      }

      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(new Error('Job execution timeout')), 25_000);
      const startedAt = Date.now();

      try {
        await deps.handler(parsed.data, controller.signal);
        deps.logger.info(
          {
            jobId: job.id,
            queue: job.queueName,
            tenantId: parsed.data.tenantId,
            attempt: job.attemptsMade + 1,
            durationMs: Date.now() - startedAt,
          },
          'Job completed',
        );
      } catch (err) {
        deps.logger.warn(
          {
            jobId: job.id,
            queue: job.queueName,
            tenantId: parsed.data.tenantId,
            attempt: job.attemptsMade + 1,
            err,
          },
          'Job failed',
        );
        throw err;
      } finally {
        clearTimeout(timeout);
      }
    },
    {
      connection: deps.redis,
      concurrency: 5,
      limiter: { max: 50, duration: 1_000 }, // protects downstream email provider limits
      lockDuration: 60_000,
    },
  );

  worker.on('failed', (job, err) => {
    if (job && job.attemptsMade >= (job.opts.attempts ?? 1)) {
      deps.logger.error({ jobId: job.id, queue: job.queueName, err }, 'Job exhausted retries (DLQ)');
    }
  });

  return worker;
}
```

### Graceful Worker Shutdown
On `SIGTERM` / `SIGINT`, call `await worker.close()` (stops pulling new jobs, waits for active jobs to finish within pod `terminationGracePeriodSeconds`), then close DB pool and Redis. Never `process.exit(0)` immediately while a financial job is mid-execution.

---

## 3. Distributed Cron & Scheduled Tasks

Never rely on raw `node-cron` running blindly inside every API replica — 5 replicas fire the monthly billing run 5 times!

1. **Single-scheduler authority:** Use BullMQ Job Schedulers (`upsertJobScheduler`), Kubernetes `CronJob` (`concurrencyPolicy: Forbid`), or a PostgreSQL advisory lock (`pg_try_advisory_lock(hashtext('daily-reconciliation'))`).
2. **Design crons for missed windows & backfills:** Pass an explicit `asOfDate` / billing period key (e.g., `2026-04`) instead of assuming `NOW()`. If a scheduler is down at 02:00 UTC, running it at 05:00 UTC must still process `2026-04` cleanly without skipping or doubling.
3. **Chunk huge tenant sweeps:** Never load 10,000 tenants into memory at once. Fan out one small idempotent per-tenant job per chunk (keyed by `(tenantId, periodKey)`).
4. **Dead-man's switch heartbeat:** Alert if critical crons (daily ledger reconciliation, backup verification, subscription renewal) do not emit a completion heartbeat within their expected SLA window.

---

## 4. Long-Running User-Facing Jobs

Persist job status in PostgreSQL (`background_jobs` table scoped by `tenant_id`) for API polling (`GET /api/v1/jobs/{jobId}`):
- States: `queued → running → succeeded | failed | canceled`.
- Track `progress_current`, `progress_total`, `result_storage_key` (for exports), `error_summary` (safe user-facing message, never raw stack trace).
- Enforce authorization on status reads so Tenant A can never poll Tenant B's job ID.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Cron fires N times across N pods | BullMQ Job Scheduler / K8s `CronJob` / PG advisory lock + idempotent period key. |
| Worker hangs indefinitely on upstream call | Per-job `AbortController` timeout + bounded HTTP timeouts. |
| OOM kill during massive CSV export | Stream DB cursor → CSV transform → S3 multipart upload; never buffer entire file in heap. |
| Retry amplifies downstream outage | Exponential backoff + jitter + queue rate limiter (`limiter`). |
| Silent cron failure goes unnoticed for days | Emit completion metric / dead-man's switch alert (e.g., expected every 24h ± 30m). |
