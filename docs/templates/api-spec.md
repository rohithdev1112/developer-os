# API Specification: [Resource / Endpoint Group]

- **Service / Version:** `[Service Name — /api/v1]`
- **OpenAPI Source:** `[path/to/openapi.yaml]`
- **Owner:** `[Team]`
- **Last Updated:** `[YYYY-MM-DD]`

---

## 1. Endpoint Summary

| Method | Path | AuthN | AuthZ Permission | Tenant Scope | Idempotent? | Rate Limit |
|---|---|---|---|---|---|---|
| `POST` | `/api/v1/[resources]` | Required | `[resource:create]` | Verified membership | `Idempotency-Key` required | `[60/min/tenant]` |
| `GET` | `/api/v1/[resources]` | Required | `[resource:read]` | Verified membership + ABAC | Yes | `[300/min/tenant]` |
| `GET` | `/api/v1/[resources]/{id}` | Required | `[resource:read]` | Verified membership + owner | Yes | `[300/min/tenant]` |
| `PATCH` | `/api/v1/[resources]/{id}` | Required | `[resource:update]` | Verified membership + owner | `If-Match` / `version` | `[60/min/tenant]` |

---

## 2. Endpoint Contract Detail

### `POST /api/v1/[resources]`

**Headers**
- `Authorization: Bearer <token>` OR `Cookie: session=...` (+ `X-CSRF-Token` for cookie auth)
- `Idempotency-Key: <uuid-v4-or-v7>` (required)
- `Content-Type: application/json`

**Request Body Schema (`.strict()` — unknown keys rejected)**
```json
{
  "accountId": "0195f1b2-4e7a-7c3d-9e21-88a1c3f4d900",
  "currency": "USD",
  "dueDate": "2026-05-15",
  "items": [
    { "skuId": "0195e0a0-1111-7000-8000-000000000001", "quantity": "2" }
  ]
}
```
> Server derives `tenantId`, `unitPriceMinor`, `taxMinor`, and `totalMinor` from authoritative records—never accept client-supplied prices or roles.

**Validation Rules**
| Field | Type | Constraints | Notes |
|---|---|---|---|
| `accountId` | UUID string | Required, must belong to caller tenant | Checked via composite FK/RLS |
| `currency` | `CHAR(3)` | Required, uppercase ISO-4217 allowlist | Immutable once issued |
| `dueDate` | ISO date `YYYY-MM-DD` | Required, `>= issueDate` | Calendar date |
| `items` | Array | `1..100` items | Bounded to prevent DoS |

**Success Response — `201 Created`**
- Headers: `Location: /api/v1/[resources]/<id>`, `ETag: "1"`, `X-Request-Id: <reqId>`
```json
{
  "data": {
    "id": "0195f1b2-9999-7000-8000-000000000042",
    "status": "draft",
    "version": 1,
    "currency": "USD",
    "totalMinor": 11800,
    "createdAt": "2026-04-12T10:15:30.123Z"
  }
}
```

---

## 3. List Endpoint Pagination & Filtering

- **Cursor pagination:** `?limit=50&cursor=<opaque_base64>` (`limit` min `1`, max `100`, default `25`).
- **Response envelope:** `{ "data": [...], "page": { "nextCursor": "...", "hasMore": true } }`.
- **Allowlisted filters/sorts:** Explicitly list permitted query params (e.g., `status`, `createdAfter`, `sort=createdAt|-createdAt`). Unknown operators return `400`.

---

## 4. Error Responses (RFC 9457 `application/problem+json`)

| Status | `type` Slug | When Returned | Retryable? |
|---|---|---|---|
| `400` | `malformed-request` | Invalid JSON, unsupported query param | No |
| `401` | `unauthenticated` | Missing/expired/invalid auth token or signature | Refresh token |
| `403` | `forbidden` | Valid auth, lacks permission/policy | No |
| `404` | `not-found` | Missing or cross-tenant resource (anti-enumeration) | No |
| `409` | `conflict` | Optimistic lock mismatch, duplicate unique key, idempotency in-flight | Refetch / backoff |
| `422` | `validation-failed` | Schema or domain invariant failure (field errors included) | Fix payload |
| `429` | `rate-limited` | Quota exceeded (`Retry-After` header set) | After delay |
| `500` | `internal-error` | Unexpected fault (generic detail + `requestId`) | Bounded backoff |

---

## 5. Side Effects, Events & Backward Compatibility

- **Audit Log Event:** `[resource.created]` (actor, tenant, target ID, correlation ID, no PII dump)
- **Outbox Domain Event:** `[domain.resource.created v1]`
- **Breaking Change Policy:** Additive fields only inside `/v1`. Deprecated fields emit `Deprecation` + `Sunset` headers with >= 90-day notice.
