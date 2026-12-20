# API Design & Contract Standards

> **Scope:** RESTful HTTP JSON APIs, versioning, RFC 9457 Problem Details, pagination, idempotency, rate limiting, webhooks, and OpenAPI governance.  
> **Standards Referenced:** RFC 9110 (HTTP Semantics), RFC 9457 (Problem Details), RFC 8785 / JSON Schema, OpenAPI 3.1.

---

## 1. Resource URL & HTTP Method Contract

- Prefix all APIs with explicit major version: `/api/v1/...`.
- Use **plural kebab-case nouns** for resources; reserve sub-resource action POSTs (`/{id}/issue`, `/{id}/void`, `/{id}/approve`) for non-CRUD state transitions.

| Operation | Method | Path | Success Status | Idempotent | Safe |
|---|---|---|---|---|---|
| List / filter | `GET` | `/api/v1/invoices?limit=50&cursor=...` | `200 OK` | Yes | Yes |
| Fetch single | `GET` | `/api/v1/invoices/{id}` | `200 OK` | Yes | Yes |
| Create resource | `POST` | `/api/v1/invoices` | `201 Created` + `Location` | With `Idempotency-Key` | No |
| Full replace | `PUT` | `/api/v1/invoices/{id}/settings` | `200 OK` | Yes | No |
| Partial update | `PATCH` | `/api/v1/invoices/{id}` | `200 OK` | Yes (with `If-Match`) | No |
| Delete / archive | `DELETE` | `/api/v1/invoices/{id}` | `204 No Content` | Yes | No |
| Domain action | `POST` | `/api/v1/invoices/{id}/issue` | `200 OK` | With `Idempotency-Key` | No |
| Async long-running job | `POST` | `/api/v1/exports` | `202 Accepted` + `Location` (job URL) | With `Idempotency-Key` | No |

---

## 2. Standard Response Envelopes

### Single Resource (`200` / `201`)
Return the resource directly (no redundant `{ "data": { ... }, "success": true }` wrapper unless an existing API contract mandates it), with explicit `ETag` matching optimistic version when supported.

```json
{
  "id": "01J8Z8M3X9N2K7P3Q5R6S7T8U9",
  "invoiceNumber": "INV-2026-000142",
  "status": "issued",
  "currency": "USD",
  "subtotalMinorUnits": "100000",
  "taxMinorUnits": "25000",
  "totalMinorUnits": "125000",
  "issuedAt": "2026-01-15T10:30:00.000Z",
  "version": 2
}
```
> **Note:** Serialize `bigint` / 64-bit IDs / minor-unit integers that may exceed `Number.MAX_SAFE_INTEGER` (`2^53 - 1`) as **decimal strings** in JSON to prevent precision loss in JS clients.

### Paginated Collection (`200 OK`) — Cursor Pagination Mandatory
Never use `OFFSET` pagination on large or growing tables. Default `limit=50`, hard server ceiling `limit=100`.

```json
{
  "items": [ { "id": "01J8...", "status": "issued" } ],
  "pageInfo": {
    "nextCursor": "eyJpZCI6IjAxSjguLi4iLCJpc3N1ZWRBdCI6IjIwMjYtMDEtMTVUMTA6MzA6MDBaIn0=",
    "hasMore": true,
    "limit": 50
  }
}
```

### Error Payload — RFC 9457 Problem Details (`application/problem+json`)
See `.ai/standards/error-standards.md` for full status mapping.

```json
{
  "type": "https://api.example.com/problems/validation-error",
  "title": "Request validation failed",
  "status": 422,
  "code": "VALIDATION_FAILED",
  "detail": "One or more fields failed validation.",
  "instance": "/api/v1/invoices",
  "requestId": "req_01J8Z8M4X9N2K7",
  "errors": [
    { "field": "dueAt", "code": "MUST_BE_FUTURE", "message": "Due date must be after issue date." }
  ]
}
```

---

## 3. Idempotency, Concurrency & Caching Headers

| Header | Direction | Purpose |
|---|---|---|
| `X-Request-Id` | Both | Correlation ID propagated across services, logs, and Problem Details |
| `Idempotency-Key` | Request (`POST`) | Required on payment, order, invoice issue, refund, webhook dispatch, and bulk mutations (24h+ TTL) |
| `ETag` / `If-Match` | Response / Request | Optimistic concurrency (`412 Precondition Failed` or `409 Conflict` on mismatch) |
| `Cache-Control` | Response | `no-store` for PII/auth/financial endpoints; `private, max-age=...` or `public, s-maxage=...` only when safe |
| `RateLimit-Limit` / `RateLimit-Remaining` / `RateLimit-Reset` | Response | Communicate quota state; return `429 Too Many Requests` + `Retry-After` on breach |

---

## 4. Filtering, Sorting & Query Safety

- **Allowlist filter and sort fields explicitly** (`?sort=-issuedAt,invoiceNumber`). Never pass raw user strings into `ORDER BY` or dynamic ORM `where` objects.
- Bound string search length (`max 100 chars`), array filter sizes (`max 50 items`), and date ranges (e.g., `max 366 days` for report exports).
- Reject unknown query/body fields (`strict` schema validation) on mutating endpoints.

---

## 5. Versioning & Deprecation Policy

- Additive changes only within `/api/v1` (new optional request fields, new response fields, new endpoints).
- Breaking changes (removing/renaming fields, tightening validation, changing types/semantics) require `/api/v2`.
- Deprecation timeline: emit `Deprecation: true` + `Sunset: <HTTP-date>` + `Link: <migration-guide>; rel="deprecation"` headers at least **90 days** before removal.

---

## 6. Outbound Webhooks Contract

Every outgoing webhook event sent to customers MUST include:
- `X-Webhook-Id` (unique delivery ID for customer deduplication)
- `X-Webhook-Timestamp` (Unix seconds UTC)
- `X-Webhook-Signature: t=<ts>,v1=<hmac_sha256(secret, ts + "." + rawBody)>`
- Delivery policy: exponential backoff + jitter up to 24h, 5–10s HTTP timeout, SSRF protection (block private/RFC1918/link-local/metadata IPs on customer URLs!).

---

## 7. Verification Checklist

- [ ] OpenAPI 3.1 spec is generated or validated in CI with zero drift against route handlers.
- [ ] All errors return `application/problem+json` (RFC 9457) with zero stack traces or internal SQL leakage.
- [ ] Every list endpoint enforces cursor pagination and max `limit <= 100`.
- [ ] All mutating financial/workflow POSTs require `Idempotency-Key`.
- [ ] Sort/filter fields are allowlisted; unknown body fields rejected with `422`/`400`.
- [ ] Sensitive endpoints set `Cache-Control: no-store`.
- [ ] Server-side authz + tenant scope verified on **every** endpoint (including `GET` and export endpoints).
