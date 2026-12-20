# Structured Logging & Observability Standard

> **Scope:** Structured JSON logging, OpenTelemetry tracing, correlation IDs, PII/secret redaction, audit trails, and cardinality-safe metrics.  
> **Rule:** **Zero `console.log` / `var_dump` / `print_r` in production code.** All operational logs emit single-line structured JSON to `stdout`/`stderr`.

---

## 1. Canonical JSON Log Schema

```json
{
  "timestamp": "2026-01-15T10:30:00.123Z",
  "level": "info",
  "service": "billing-api",
  "env": "production",
  "version": "1.14.2",
  "message": "invoice.issued",
  "requestId": "req_01J8Z8M4X9N2K7",
  "traceId": "4bf92f3577b34da6a3ce929d0e0e4736",
  "spanId": "00f067aa0ba902b7",
  "tenantId": "01J8Z8K1...",
  "userId": "01J8Z8J9...",
  "module": "billing",
  "durationMs": 42,
  "http": {
    "method": "POST",
    "route": "/api/v1/invoices/:id/issue",
    "status": 200
  }
}
```

Use **dot-separated event names** (`invoice.issued`, `payment.webhook.rejected`, `db.query.slow`) in `message` so log queries stay indexed and aggregatable — never string-interpolate dynamic IDs into the message text.

---

## 2. Log Level Discipline

| Level | Meaning | On-Call Action | Examples |
|---|---|---|---|
| `error` | Unexpected failure impacting request/job integrity; requires investigation | Alert on rate threshold / SLO burn | Unhandled exception, DB outage, outbox poison message, failed webhook sig spike |
| `warn` | Handled degraded condition or anomalous client/dependency behavior | Trend / monitor | Rate limit triggered, retry attempt succeeded, fallback cache miss, deprecated API hit |
| `info` | High-value lifecycle / business milestone (low volume) | None (searchable context) | Server boot/shutdown, job summary, key domain state transitions |
| `debug` | Granular diagnostic data (**disabled in prod by default**; sampled/dynamic override only) | None | Detailed adapter timing, feature flag evaluation |
| `fatal` | Process cannot continue safely; exiting non-zero immediately | Immediate page | Missing required secret at boot, unrecoverable pool corruption |

**Rule:** Do NOT log expected 4xx validation errors or `404`s at `error` level — that destroys alert signal-to-noise ratio.

---

## 3. Mandatory Redaction Denylist (Zero Secret / PII Leakage)

Configure serializer-level redaction **in the logger itself** (e.g., Pino `redact`, Monolog processor) — never rely solely on callers:

- **Secrets / Auth:** `password`, `passwordHash`, `authorization`, `cookie`, `set-cookie`, `token`, `accessToken`, `refreshToken`, `apiKey`, `secret`, `privateKey`, `signature`, `creditCard`, `cvv`, `cardNumber`, `iban`, `ssn`, `taxId`.
- **Headers:** Log allowlisted headers only (`x-request-id`, `user-agent`, `content-type`, `content-length`). Never dump full `req.headers`.
- **Request/Response Bodies:** Never log raw HTTP request/response bodies containing auth credentials, PII, or uploaded file buffers.
- **Database Queries:** Never log bound parameter values containing PII or hashed tokens.

---

## 4. Operational Logs vs. Immutable Audit Logs

Never conflate debug/app logs (short retention, sampled) with **compliance Audit Logs** (durable, append-only, queryable per tenant).

| Dimension | Operational Log | Audit Log |
|---|---|---|
| Storage | Log aggregator (stdout -> Loki/Datadog/CloudWatch) | Dedicated append-only table / immutable WORM store |
| Retention | 14–90 days | 1–7 years (per legal/SOC2/GDPR policy) |
| Sampling | Allowed on noisy `info`/`debug` | **Never sampled** — 100% of sensitive actions recorded |
| Required Fields | `traceId`, `level`, `durationMs`, error code | `tenantId`, `actorId`, `impersonatedBy`, `action`, `targetType`, `targetId`, `beforeHash`/`diff` (redacted), `ip`, `userAgent`, `occurredAt` |

Record audit logs for: login/MFA/password/session events, role/permission changes, API key creation/revocation, tenant settings changes, invoice/payment/refund/ledger actions, data exports, and admin impersonation.

---

## 5. Metrics & Tracing Guardrails (OpenTelemetry)

- **RED Metrics** for every service/route: **R**ate, **E**rrors, **D**uration (histograms: p50/p95/p99).
- **Cardinality rule:** **Never** put `userId`, `tenantId`, `invoiceId`, `requestId`, or raw URL paths (`/invoices/123`) into Prometheus/OTel metric **labels/attributes** — use parameterized route templates (`/invoices/:id`). High-cardinality IDs belong in logs and traces only.
- Propagate W3C Trace Context (`traceparent` / `tracestate`) across HTTP, gRPC, queues, and outbox envelopes.

---

## 6. Verification Checklist

- [ ] Zero `console.log`/`var_dump` statements in production source files.
- [ ] Logger enforces automated redaction for secrets, tokens, auth headers, and sensitive PII.
- [ ] Every HTTP request and queue job carries `requestId`, `traceId`, and `tenantId` (when authenticated).
- [ ] Metric labels contain only bounded low-cardinality enums/route templates.
- [ ] Security/financial/admin mutations write immutable, unsampled audit log records.
