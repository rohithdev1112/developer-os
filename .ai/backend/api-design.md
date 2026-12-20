# REST API Design Standard

> **Scope:** HTTP/REST APIs in Node.js (Express/Fastify), Next.js Route Handlers, and PHP 8.3+ (Laravel/Slim).  
> **Companion Specs:** [openapi.md](./openapi.md) · [error-handling.md](./error-handling.md) · [validation.md](./validation.md) · [idempotency.md](./idempotency.md) · [rate-limiting.md](./rate-limiting.md) · [multi-tenancy.md](./multi-tenancy.md)

---

## 1. Resource Modeling & URI Design

- Use **plural lowercase kebab-case nouns** representing domain resources, never verbs or RPC names:
  - `GET /api/v1/invoices`
  - `POST /api/v1/invoices`
  - `GET /api/v1/invoices/{invoiceId}`
  - `PATCH /api/v1/invoices/{invoiceId}`
  - `POST /api/v1/invoices/{invoiceId}/issue` (state-transition sub-resource action when PATCH would obscure domain invariants)
  - `GET /api/v1/accounts/{accountId}/ledger-entries`
- Keep nesting depth `<= 2` resource segments. Promote deep entities to top-level routes with query filters (`GET /api/v1/invoice-lines?invoiceId=...`).
- Use opaque, non-sequential public identifiers (**UUIDv7** preferred for B-tree locality, or ULID / prefixed KSUID like `inv_01J...`). Never expose auto-increment integer PKs in external URLs (prevents enumeration and leaks volume metrics).
- Do not include trailing slashes or file extensions. Respond with `404` or normalize strictly at the router — never silently redirect `POST`/`PATCH`/`DELETE`.

---

## 2. HTTP Methods, Semantics & Status Codes

| Method | Safe | Idempotent | Primary Success Codes | Notes |
|---|---|---|---|---|
| `GET` | Yes | Yes | `200`, `304` | Never mutate state; support `ETag` / `If-None-Match` for high-read resources. |
| `HEAD` | Yes | Yes | `200`, `304` | Same headers as `GET`, empty body. |
| `POST` | No | Only with `Idempotency-Key` | `201` (with `Location`), `202` (async job), `200` (action returning payload) | Require `Idempotency-Key` on financial, order, invite, and provisioning endpoints. |
| `PUT` | No | Yes | `200`, `204` | Full replacement only. Reject partial payloads with `422`. |
| `PATCH` | No | Conditionally | `200` | RFC 7396 JSON Merge Patch with explicit Zod allow-list schema. Require `If-Match` for optimistic concurrency. |
| `DELETE` | No | Yes | `204` | Soft-delete vs hard-delete must be documented in OpenAPI; return `204` (or `404` if not found / not owned). |

### Mandatory Status Code Semantics
- `200 OK`: Successful read or synchronous mutation returning a representation. **Never** return `200` with `{ "ok": false }`.
- `201 Created`: Resource persisted; always set `Location: /api/v1/<resources>/<id>`.
- `202 Accepted`: Asynchronous work durably enqueued; return `{ "jobId": "...", "status": "queued", "statusUrl": "..." }`.
- `204 No Content`: Successful mutation with no response body.
- `304 Not Modified`: Conditional GET cache hit.
- `400 Bad Request`: Malformed JSON syntax, invalid encoding, or unparseable header.
- `401 Unauthorized`: Missing, expired, or invalid authentication credentials. Always include `WWW-Authenticate` header.
- `403 Forbidden`: Authenticated principal lacks permission for action or scope. (Use `404` instead when resource existence itself must not leak across tenants — BOLA/IDOR defense.)
- `404 Not Found`: Resource does not exist or belongs to another tenant.
- `409 Conflict`: Uniqueness collision, illegal state transition, or idempotency key payload mismatch.
- `412 Precondition Failed`: `If-Match` ETag / `version` mismatch (lost-update protection).
- `413 Payload Too Large`: Exceeds configured body size limit.
- `415 Unsupported Media Type`: Missing or unsupported `Content-Type`.
- `422 Unprocessable Content`: Syntactically valid JSON that fails schema or domain validation.
- `428 Precondition Required`: Missing required `If-Match` or `Idempotency-Key` header.
- `429 Too Many Requests`: Rate limit exceeded; include `Retry-After` and `RateLimit-*` headers.
- `500` / `502` / `503` / `504`: Server/upstream failures. **Zero** stack traces, SQL fragments, or internal hostnames in bodies.

All `4xx`/`5xx` bodies **must** conform to RFC 9457 (`application/problem+json`) — see [error-handling.md](./error-handling.md).

---

## 3. Versioning & Backward Compatibility

- **Primary Strategy:** URI major versioning (`/api/v1/...`, `/api/v2/...`).
- **Additive Changes (Non-Breaking within same major):**
  - New optional request fields with safe defaults.
  - New response properties (clients must ignore unknown keys).
  - New endpoints, new optional query filters, new enum values (document extensibility).
- **Breaking Changes (Require new major version):**
  - Removing/renaming fields or endpoints, changing field types/nullability, tightening validation constraints on existing fields, changing pagination envelope, or changing error `code` semantics.
- **Deprecation Policy:** Emit `Deprecation: true`, `Sunset: <RFC 7231 HTTP-date>`, and `Link: </api/v2/...>; rel="successor-version"` headers for at least 90 days (180 days for external partner APIs) before removal. Track deprecated route hits per client key in metrics.

---

## 4. Pagination, Filtering, Sorting & Field Selection

### Keyset (Cursor) Pagination — Mandatory Default
Offset pagination degrades linearly (`O(n)`) and produces duplicate/skipped rows under concurrent writes. Use **opaque signed/base64url keyset cursors** tied to a deterministic total order `(sort_column, id)`.

```ts
import { z } from 'zod';

export const cursorPageQuerySchema = z.object({
  limit: z.coerce.number().int().min(1).max(100).default(25),
  cursor: z.string().min(1).max(512).optional(),
  sort: z.enum(['createdAt:desc', 'createdAt:asc', 'dueDate:asc', 'dueDate:desc']).default('createdAt:desc'),
});

export interface CursorPage<T> {
  readonly data: readonly T[];
  readonly page: {
    readonly limit: number;
    readonly hasMore: boolean;
    readonly nextCursor: string | null;
  };
}
```

- Fetch `limit + 1` rows from the database; if `rows.length > limit`, slice to `limit`, set `hasMore: true`, and encode the last returned item's `(sortValue, id)` (plus a short HMAC or schema version tag) as `nextCursor`.
- Always append the unique primary key `id` as the tie-breaker in `ORDER BY` and the tuple predicate:
  ```sql
  WHERE tenant_id = $1
    AND (created_at, id) < ($2::timestamptz, $3::uuid)
  ORDER BY created_at DESC, id DESC
  LIMIT $4;
  ```
- Bind the cursor's `sort` key to the request's `sort` parameter; reject mismatched cursors with `400`.
- Offset pagination (`page`/`pageSize`) is permitted **only** for bounded admin datasets `< 10,000` rows with a hard cap (`offset <= 10_000`) and explicit ADR rationale.

### Allow-Listed Filtering & Sorting
- Never interpolate query param keys or sort strings into SQL/MongoDB. Map client names through an explicit `Record<AllowedKey, ColumnRef>` allow-list.
- Bracket notation for range filters: `filter[status]=issued,overdue`, `filter[createdAt][gte]=2026-01-01T00:00:00Z`, `filter[createdAt][lt]=2026-02-01T00:00:00Z`.
- Cap multi-value `IN` lists (e.g., max 50 items) to avoid query plan degradation.
- Reject unknown filter keys with `400` in strict mode so client typos do not silently return unfiltered tenant datasets.

### Sparse Fieldsets & Expansion
- Support `fields=id,number,status,totalMinor` only via allow-listed DTO projections (never pass raw column lists to SQL `SELECT`).
- Support `include=customer,lines` with a strict depth limit of `1` and batched dataloader/join execution — zero N+1 queries.

---

## 5. Money, Dates, Booleans & Envelope Standards

- **Dates & Times:** ISO-8601 UTC (`2026-04-12T18:30:00.000Z`) for instants; `YYYY-MM-DD` for calendar dates (e.g., invoice `issueDate`, `dueDate`). Always store `TIMESTAMPTZ` in PostgreSQL.
- **Currency & Amounts:** Never use IEEE-754 floats. Transmit integer minor units (`totalMinor: 125050`, string-encoded for values exceeding `Number.MAX_SAFE_INTEGER`) paired with ISO-4217 uppercase currency (`currency: "USD"`), or fixed decimal strings (`unitPrice: "12.3450"`) for high-precision unit rates.
- **Response Envelopes:**
  - Single resource: return the resource object directly (avoid unnecessary `{ data: { ... } }` double-wrapping unless mandated by JSON:API).
  - Collection: `{ "data": [...], "page": { "limit": 25, "hasMore": true, "nextCursor": "..." } }`.
  - Errors: RFC 9457 Problem Details object (`application/problem+json`).
- **Headers:**
  - Request: `Authorization`, `X-Request-Id` (validated or replaced with generated UUIDv4), `Idempotency-Key`, `If-Match`, `If-None-Match`, `Accept-Language`.
  - Response: `X-Request-Id`, `Traceparent` (W3C Trace Context), `ETag`, `Cache-Control`, `RateLimit-Limit`, `RateLimit-Remaining`, `RateLimit-Reset`, `X-Content-Type-Options: nosniff`.

---

## 6. Concurrency Control (Optimistic Locking)

Every mutable aggregate (invoices, deals, purchase orders, inventory items, tenant settings) exposes a monotonically increasing integer `version` and returns `ETag: "v<version>"` (strong ETag).

```http
PATCH /api/v1/deals/0195f2c4-8b2a-7c1d-9a4e-1b2c3d4e5f60
If-Match: "v7"
Content-Type: application/json

{ "stage": "proposal", "expectedCloseDate": "2026-06-30" }
```

SQL update enforces atomicity:
```sql
UPDATE deals
SET stage = $1, expected_close_date = $2, version = version + 1, updated_at = NOW()
WHERE tenant_id = $3 AND id = $4 AND version = $5
RETURNING *;
```
Zero updated rows -> disambiguate with a single read: if missing/wrong tenant -> `404`, if version drifted -> `412 Precondition Failed` with current `ETag`.

---

## 7. Bulk Operations & Long-Running Jobs

- Cap synchronous batch endpoints (e.g., `POST /api/v1/contacts/bulk`, max 100 items). Return `200` (all succeeded) or `207 Multi-Status` with per-item outcome objects (`index`, `id`, `status`, `error`).
- For imports/exports/reports exceeding ~500 ms or 100 rows, return `202 Accepted` with a job resource (`GET /api/v1/jobs/{jobId}`), persist the job in PostgreSQL within the same transaction or outbox, and enforce tenant-scoped status reads.
- Never allow unbounded `GET /export` streaming directly from the primary database; route to read replica + object storage signed URL.

---

## 8. Operational Failure Modes

| Failure Mode | Symptom | Mitigation |
|---|---|---|
| Offset scan spike | `GET` p99 spikes on page 500+ | Enforce cursor pagination + composite index `(tenant_id, sort_col, id)`. |
| Unbounded `limit` | OOM / DB CPU saturation | Cap `limit <= 100` in Zod schema before reaching service layer. |
| Enum drift | Client crashes on new status | Document open enums in OpenAPI; version breaking enum removals. |
| Lost update | Concurrent PATCH overwrites field | Enforce `If-Match` / `version` check returning `412`. |
| BOLA via `include` | Cross-tenant record leaked via relation expand | Apply `tenant_id` predicate in every joined/batched relation query. |
| CORS misconfiguration | Credentialed wildcard origin | Explicit origin allow-list; never reflect arbitrary `Origin` with `Access-Control-Allow-Credentials: true`. |
| Slow-loris / huge body | Event-loop stall or heap exhaustion | Enforce strict body size limits (`100kb` default JSON), `Content-Type` checks, and reverse-proxy timeouts. |
