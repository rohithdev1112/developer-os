# Structured Logging, Tracing & Audit Trail Standard

> **Scope:** JSON structured logging (Pino), PII/secret redaction, OpenTelemetry correlation, SLO metrics, and immutable security/business audit logs.  
> **Companion Specs:** [error-handling.md](./error-handling.md) · [config.md](./config.md) · [nodejs.md](./nodejs.md)

---

## 1. Structured JSON Logging Rules

- **Never** use `console.log` / `console.error` in production code. Use **Pino** emitting single-line newline-delimited JSON to `stdout` (let the container runtime/agent ship logs — never write rotating log files inside ephemeral containers).
- **Standard mandatory fields on every log line:** `level`, `time` (ISO-8601 UTC or epoch ms), `service`, `env`, `requestId`, `traceId`, `spanId`, `tenantId`, `userId`, `msg`.
- **Log levels (strict discipline):**
  - `fatal`: Process cannot continue safely (`uncaughtException`, failed boot). Pages on-call.
  - `error`: Unexpected failure (`5xx`), failed job exhausted retries (DLQ), reconciliation mismatch. Alerts on rate/burn.
  - `warn`: Recoverable anomaly, retry triggered, auth failure spike, rate limit hit, deprecated endpoint usage.
  - `info`: Lifecycle events (boot/shutdown, job completed, state transitions, HTTP access summary).
  - `debug`: Disabled in production by default; temporary targeted investigation only.
- **No string interpolation of untrusted input** into log messages (`msg`). Pass structured fields (`logger.info({ orderId }, 'Order created')`) to avoid log injection (CRLF) and enable indexed queries.

---

## 2. PII & Secret Redaction (Zero Leaks)

Configure redaction directly in the logger instance — never rely on developers remembering to scrub objects manually.

```ts
import pino, { type Logger } from 'pino';

export function createLogger(config: { service: string; env: string; level: string }): Logger {
  return pino({
    level: config.level,
    base: { service: config.service, env: config.env },
    timestamp: pino.stdTimeFunctions.isoTime,
    formatters: {
      level: (label) => ({ level: label }),
    },
    redact: {
      paths: [
        'req.headers.authorization',
        'req.headers.cookie',
        'req.headers["x-api-key"]',
        'req.headers["proxy-authorization"]',
        'res.headers["set-cookie"]',
        '*.password',
        '*.passwordHash',
        '*.secret',
        '*.token',
        '*.accessToken',
        '*.refreshToken',
        '*.apiKey',
        '*.cardNumber',
        '*.cvv',
        '*.ssn',
        '*.taxId',
      ],
      censor: '[REDACTED]',
    },
    serializers: {
      err: pino.stdSerializers.err,
    },
  });
}
```

- **Never** log full HTTP request bodies on auth, billing, payment, or PII endpoints.
- **Never** log full SQL parameter arrays in production (they contain emails, addresses, tokens); log query fingerprint + duration + row count.

---

## 3. OpenTelemetry & Distributed Correlation

- Propagate W3C `traceparent` header across HTTP services, outbound `fetch` calls, and queue job envelopes (`meta.traceparent`).
- Bind `requestId` + `tenantId` + `traceId` into `AsyncLocalStorage` so every repository warning, external API timeout, and worker step shares one correlated ID chain.
- Emit **RED metrics** (Rate, Errors, Duration histogram) per route template (low cardinality! **never** put `userId`, `invoiceId`, or raw URL path in metric labels — that explodes Prometheus/OTel series cardinality).
- Emit **business & infra metrics:** queue depth & job lag age, DB pool active/waiting connections, event-loop p99 lag, outbox pending count, failed webhook deliveries.

---

## 4. Application Logs vs Immutable Audit Logs

Do **not** confuse debug/application logs (short retention, sampled, ephemeral) with **audit logs** (compliance-grade record of *who did what to which entity when*):

- Store audit logs in an **append-only PostgreSQL table** (`audit_logs`) with **no `UPDATE`/`DELETE` grants** for the runtime app role (partitioned by month for archival to S3 Object Lock / WORM storage).
- Mandatory columns: `id`, `tenant_id`, `actor_type` (`user | api_key | system`), `actor_id`, `action` (`invoice.issued`, `member.role_changed`), `resource_type`, `resource_id`, `diff_redacted` (JSONB before/after allow-listed fields), `ip_address`, `user_agent`, `request_id`, `occurred_at`.
- Write audit log entries inside the **same DB transaction** as critical state mutations (financial postings, role changes, tenant deletion, API key creation).

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Metric cardinality explosion crashes monitoring | Label by `route_template` (`/api/v1/invoices/:id`), never raw IDs or emails. |
| Raw password/JWT accidentally logged | Global Pino `redact.paths` + forbid logging `req.body` globally. |
| CRLF log injection via `X-Request-Id` | Strict regex validation on header + JSON structured log output. |
| Audit trail lost during log shipper outage | Persist compliance audit events inside PostgreSQL transaction alongside mutation. |
| High-volume log bill spike | Suppress `/healthz` access logs; keep `LOG_LEVEL=info`; sample noisy debug routes. |
