# Rule: API Design & Contracts (REST / OpenAPI 3.1)

> **Scope:** All external, internal, mobile, and webhook HTTP APIs (Node/Express, Next.js Route Handlers, PHP/Laravel).  
> **Standards:** REST, OpenAPI 3.1, RFC 9457 Problem Details, OWASP API Security Top 10 (2023).

---

## 1. Contract & Versioning Rules (`MUST`)

- **Resource-oriented plural nouns:** `/api/v1/customers`, `/api/v1/invoices/{invoiceId}/payments`. Use sub-resource actions sparingly for non-CRUD state transitions (`POST /api/v1/invoices/{id}/post`, `POST /api/v1/invoices/{id}/void`).
- **Explicit URL versioning:** `/api/v1/...`. Never introduce breaking changes (removing fields, renaming keys, tightening input validation, changing types/status codes) inside an existing major version.
- **Standard HTTP methods & semantics:**
  - `GET` / `HEAD`: safe, idempotent, zero side effects.
  - `POST`: non-idempotent creation/commands (accept `Idempotency-Key` for billing/payments/orders).
  - `PUT`: full idempotent replacement.
  - `PATCH`: partial update (`JSON Merge Patch` or explicit strict DTO).
  - `DELETE`: idempotent removal (`204 No Content`).
- **Consistent envelope:** Return resource JSON directly (or `{ data, page }` for collections). Errors **always** use RFC 9457 `application/problem+json` — never `200 OK` with `{ success: false }`.

---

## 2. Pagination, Filtering & Sorting

- **Never return unbounded lists.** Every collection endpoint enforces a default limit (e.g., `25`) and hard max limit (`100`).
- **Prefer cursor pagination** for large/mutable datasets (audit logs, ledger entries, feeds, CRM activities):
  ```json
  {
    "data": [{ "id": "inv_01J...", "totalCents": 12500 }],
    "page": { "nextCursor": "eyJjcmVhdGVkQXQiOi...", "hasMore": true, "limit": 25 }
  }
  ```
- **Offset pagination** (`page`/`pageSize`) is acceptable only for small bounded admin views (`page <= 100` cap) with total count disabled or approximated when table rows exceed `100k`.
- **Allowlist `sort` and `filter` parameters.** Never forward arbitrary query field names to SQL/ORM/MongoDB.
- **Field selection / projection:** Explicitly map response DTOs (prevent OWASP API3 Excessive Data Exposure).

---

## 3. Idempotency, Concurrency & Webhooks

- **Idempotency-Key header:** Required on payment charges, refunds, invoice posting, payouts, and order placement. Store `(tenant_id, idempotency_key, request_hash, response_status, response_body)` with 24h+ TTL. Return `409`/`422` if the same key is reused with a different request payload hash.
- **Optimistic concurrency control:** Include `ETag` / `version` column on editable CRM/ERP records; support `If-Match` / `expectedVersion` and return `412 Precondition Failed` or `409 Conflict` on stale updates.
- **Outbound webhooks:** Sign payload with HMAC-SHA256 (`X-Signature-Timestamp`, `X-Signature-V1`), include unique `eventId`, deliver at-least-once with exponential retry + DLQ, document timeout (`5s–10s`) expecting `2xx`.
- **Inbound webhooks:** Verify signature against raw body + timestamp tolerance (`<= 5m`), deduplicate by `eventId`, enqueue async processing, return `200`/`202` fast.

---

## 4. Security & Caching Controls

- `Cache-Control: no-store` on authenticated/PII/financial responses unless explicitly tenant-keyed and private.
- Enforce per-tenant + per-IP rate limits; expose `Retry-After` on `429 Too Many Requests`.
- Document every endpoint in OpenAPI 3.1 (`openapi.yaml`), keeping request/response schemas in sync with Zod/DTO validators via CI checks.

---

## 5. Verification Gate
- OpenAPI spec linted cleanly (no undocumented error responses, missing auth definitions, or unbounded arrays).
- Contract tests verify pagination max cap, invalid cursor handling, idempotency replay, stale version conflict, and RFC 9457 error shapes.
