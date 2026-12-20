# Observability & OpenTelemetry Standards

> **Scope:** Vendor-neutral OpenTelemetry instrumentation covering distributed traces, structured JSON logs, metrics cardinality discipline, sampling, and collector architecture.

---

## 1. Unified Context Propagation (W3C Trace Context)

Every inbound request, outbound HTTP call, database query, queue message, and scheduled job must propagate W3C Trace Context (`traceparent`, `tracestate`) so all three telemetry pillars correlate seamlessly:
- Inbound edge/LB/app assigns or continues `trace_id` + generates `span_id`.
- Return `X-Request-Id` / `trace_id` in API error responses (RFC 9457) so support tickets jump straight to exact traces and logs.
- Serialize `traceparent` into queue/outbox payload metadata and restore it as the parent span context inside the worker.
- Never trust arbitrary inbound `traceparent` from untrusted public clients for sampling decisions (`sampled` flag)—honor upstream only from trusted internal edges or enforce server-side sampling policies.

---

## 2. Structured JSON Logging Schema

Emit single-line JSON logs to `stdout`/`stderr` (never ad-hoc multiline text files inside containers). Avoid expensive local disk log rotation inside apps when collectors scrape streams.

### 2.1 Mandatory Fields
```json
{
  "timestamp": "2026-12-20T06:55:12.431Z",
  "level": "error",
  "service": "billing-api",
  "env": "production",
  "version": "a1b2c3d",
  "trace_id": "4bf92f3577b34da6a3ce929d0e0e4736",
  "span_id": "00f067aa0ba902b7",
  "request_id": "req_01JFK...",
  "tenant_hash": "t_9c1f2a...",
  "event": "invoice.payment_failed",
  "http_method": "POST",
  "route": "/api/v1/invoices/{invoice}/pay",
  "status_code": 502,
  "duration_ms": 1482,
  "error_type": "PaymentGatewayTimeout",
  "message": "Upstream payment gateway timed out after 1400ms"
}
```

### 2.2 PII & Secret Redaction Pipeline
- **Never log:** passwords, API keys, `Authorization`/`Cookie` headers, session IDs, JWTs, signing secrets, credit card PAN/CVV, SSNs, full raw request/response bodies containing user PII, or bound SQL values containing sensitive fields.
- Enforce centralized redaction **both** in the application logging processor (e.g., Monolog/Pino/Zap redaction list) **and** in the OpenTelemetry Collector `attributes`/`redaction` processor as defense in depth.
- Use stable `event` keys (`snake_case` dot-separated, e.g., `auth.login_succeeded`) rather than string-interpolated prose so queries and alerts stay reliable.

### 2.3 Log Levels Discipline
- `debug`: Disabled in production (temporary per-tenant opt-in only).
- `info`: Lifecycle events, audit milestones, completed requests (sampled if high volume).
- `warning`: Expected anomalies, retries succeeding, rate limits hit, slow queries, fallback triggers.
- `error`: Actionable failures affecting a request/job (5xx, unhandled exceptions, failed permanent retries).
- `critical`: System-wide impairment requiring immediate intervention (DB unreachable, secret load failed).

---

## 3. Metrics Taxonomy & Cardinality Limits

Instrument **RED** for request-driven services (Rate, Errors, Duration histogram) and **USE** for infrastructure/resources (Utilization, Saturation, Errors), covering Google SRE's **Four Golden Signals** (Latency, Traffic, Errors, Saturation).

### 3.1 Strict Cardinality Rules
High-cardinality labels explode time-series database memory and trigger billing/outage events.
- **Allowed labels:** `service`, `env`, `method`, `route_template` (`/api/v1/invoices/{id}`), `status_class` (`2xx`, `4xx`, `5xx`), `queue`, `outcome`.
- **FORBIDDEN labels:** `user_id`, `tenant_id` (unless bounded small enterprise tier with explicit cap), `email`, `ip`, `request_id`, `trace_id`, raw URL path (`/api/v1/invoices/994821`), dynamic exception messages. Put high-cardinality identifiers in **logs and traces** (or trace exemplars), never Prometheus metric labels.
- Use **histograms** (explicit buckets matching SLO thresholds, e.g., `0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5`) rather than averages (`mean` hides P99 disasters).

---

## 4. Trace Sampling Strategy

- **Development / Staging:** `100%` sampling (low volume).
- **Production (typical scale):**
  - **Head-based baseline:** `1%–10%` of normal `2xx` traffic to preserve healthy baseline distributions at predictable cost.
  - **Tail-based sampling (in OTel Gateway Collector):** Keep **100%** of error traces (`status >= 500` or span error flag), **100%** of slow traces exceeding SLO latency threshold (e.g., `> 1000ms`), and configurable priority retention for payment/auth flows.
- Drop noisy healthcheck/readiness/metrics scrape spans (`/health`, `/metrics`, `/fpm-ping`) at the SDK or collector processor level.

---

## 5. OpenTelemetry Collector Architecture

Deploy as a two-tier pipeline for resilience and separation of concerns:
1. **Agent (DaemonSet / host sidecar):** Receives OTLP from local apps, attaches host/pod metadata, applies `memory_limiter` + basic batching, forwards to Gateway.
2. **Gateway (central autoscaled pool):** Performs tail-based sampling, centralized PII redaction/scrubbing, cardinality guardrails, batching, retry queues, and exports to backend(s) (Tempo/Jaeger/Prometheus/Loki/Datadog/Honeycomb/Grafana Cloud).

Application containers export **only OTLP** (`grpc://otel-agent:4317` or `http/protobuf`)—never couple application code directly to proprietary vendor agents or SDKs.
