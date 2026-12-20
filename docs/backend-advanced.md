# Backend Advanced Engineering Guide

Deep operational patterns for high-reliability Node.js/TypeScript and PHP backend services handling concurrent writes, external payment/webhook integrations, multi-tenancy, queues, and strict SLOs.

---

## 1. Idempotency Keys (Mutating API Endpoints)

All non-idempotent `POST` endpoints that charge money, emit invoices, trigger shipments, or create side effects must accept an `Idempotency-Key` header (UUIDv4/v7 or deterministic client key):

1. Scope uniqueness to `(tenant_id, endpoint, idempotency_key)` in PostgreSQL (or Redis backed by DB unique constraint).
2. Store a SHA-256 hash of the canonical request payload alongside the key.
   - Same key + **same** hash + completed → return cached status & response body (with `Idempotency-Replayed: true`).
   - Same key + **different** hash → return `422 Unprocessable Entity` / `409 Conflict` (prevents accidental payload reuse).
   - Same key + still `in_progress` → return `409 Conflict` with `Retry-After`.
3. Retain keys for at least `24–72 hours` (indefinitely or backed by domain unique key for ledger postings).

---

## 2. Concurrency & Race-Condition Prevention

| Scenario | Preferred Control | Avoid |
|---|---|---|
| Two users editing same CRM deal / record | **Optimistic locking** (`version` column in `WHERE` clause) | Last-write-wins blind `UPDATE` |
| Stock reservation / wallet balance debit | **Pessimistic row lock** (`SELECT ... FOR UPDATE` in sorted key order) + DB `CHECK` constraint | Read-modify-write in JS memory |
| Duplicate user signup / webhook delivery | **Database `UNIQUE` constraint** + handle `23505` conflict cleanly | `SELECT` check followed by `INSERT` |
| Singleton cron / scheduled job | **Distributed lease / advisory lock** (`pg_try_advisory_lock` or Redis Redlock/SET NX EX with Lua release) | Assuming only 1 replica is running |
| Multi-step async workflow | **Transactional outbox** + idempotent consumer inbox table | Calling broker directly inside HTTP request |

---

## 3. Caching Strategy & Stampede Prevention

- **Key Naming:** `t:{tenantId}:{module}:{entity}:{id}:v{schemaVersion}` (include schema version so deploys never deserialize stale shapes).
- **Default Pattern:** Cache-aside with bounded TTL + explicit invalidation on write **after** DB commit.
- **Stampede Protection (Hot Keys):** Use single-flight coalescing / request collapsing or soft-TTL early refresh with jitter (`ttl * (0.9 + Math.random() * 0.2)`).
- **Fail-Safe Behavior:** Treat Redis as ephemeral. Security-critical revocation checks and payment idempotency fail closed or fall back to PostgreSQL; non-critical read caches fail open with bounded DB load.
- **Negative Caching:** Cache `NOT_FOUND` results briefly (`30–60 s`) on high-traffic public lookup endpoints to block cache-penetration attacks.

---

## 4. Resilience for Outbound Dependencies

Every HTTP/RPC adapter wraps outbound calls with:

1. **Strict Timeouts:** Connect `<= 2 s`, request `<= 5–15 s` depending on operation. Total retry budget must remain below upstream gateway timeout.
2. **Selective Retry + Full Jitter:** Retry **only** idempotent calls or calls carrying an `Idempotency-Key` on transient network errors, `429`, `502`, `503`, `504`. Honor `Retry-After`. Max 2–3 retries synchronously (more belongs in async queues).
3. **Circuit Breaker:** Open after sustained failure rate (e.g., `> 50%` over 20 requests), short-circuit with fast fallback for cooldown window (`30 s`), then probe half-open.
4. **Bulkheads:** Separate HTTP agent pools / queue concurrency per downstream vendor so a slow email API never drains database or payment worker slots.

---

## 5. Webhook Ingestion & Outbound Delivery

### Inbound Webhooks
- Read **raw request bytes** before parsing JSON.
- Verify vendor HMAC signature using `crypto.timingSafeEqual` and reject stale timestamps (`> 5 min`) to block replay.
- Store `(provider, event_id)` inside a unique-constrained inbox table, respond `2xx` fast (`< 2 s`), and execute heavy downstream processing asynchronously on a worker.

### Outbound Webhooks (To Customer Endpoints)
- Sign payload with per-tenant rotating secret (`t=<unix>,v1=<hmac_sha256>`).
- **SSRF defense:** Resolve DNS and reject loopback, private RFC 1918, link-local (`169.254.169.254`), multicast, and IPv6 ULA addresses **at connect time** (prevent DNS rebinding). Disallow arbitrary redirects.
- Retry with exponential backoff up to `24–72 h`, track consecutive failures, notify tenant admins, and auto-pause dead endpoints with manual replay option.

---

## 6. Observability & Diagnostics (OpenTelemetry)

- **Three Pillars:**
  - **Structured JSON Logs** (Pino / Monolog) with `traceId`, `spanId`, `requestId`, `tenantId`, `userId` (pseudonymized/ID only), `route`, `statusCode`, `durationMs`.
  - **Metrics (RED):** Rate, Error %, Duration histograms (`p50`, `p95`, `p99`), plus DB pool saturation, queue depth/age, DLQ count, and outbound dependency errors.
  - **Distributed Traces:** W3C `traceparent` propagated across HTTP → DB → Redis → Outbox → Queue Worker → Outbound HTTP.
- **Cardinality Control:** Never put unbounded IDs (`userId`, `invoiceId`, full URL paths with UUIDs) in Prometheus metric labels—put them in structured logs and trace attributes only.
- **Redaction Allowlist:** Strip `password`, `authorization`, `cookie`, `token`, `secret`, `pan`, `cvv`, `ssn`, `taxId` before serializing any log or span attribute.

---

## 7. Related References

- [Event-Driven Architecture](../architecture/event-driven.md)
- [Multi-Tenant SaaS Architecture](../architecture/multi-tenant-saas.md)
- [Observability (OTel)](../.ai/devops/observability-otel.md)
- [Node.js Performance](../.ai/performance/nodejs-api.md)
