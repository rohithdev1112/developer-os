# API Design & Review Checklist

Verify every new or modified REST endpoint before merge. Aligned with OpenAPI 3.1, RFC 9457 Problem Details, and OWASP API Security Top 10.

---

## Contract & Resource Design `[HIGH]`

- [ ] Resource-oriented noun URLs under explicit major version (`/api/v1/invoices`, `/api/v1/invoices/{id}/void`), avoiding RPC verbs where REST nouns fit.
- [ ] OpenAPI 3.1 spec updated in the same PR and validated in CI (zero undocumented fields or drift).
- [ ] Correct HTTP methods & status codes used (`201 Created` + `Location` on create, `200`/`204` on update/delete, `404`/`409`/`422` accurately—never `200 OK` wrapping errors).
- [ ] Error responses conform to **RFC 9457** (`application/problem+json`: `type`, `title`, `status`, `detail`, `instance`, `requestId`, optional field `errors[]`).
- [ ] Breaking changes avoided inside existing major version; deprecations emit `Deprecation` + `Sunset` headers.

## Security & Access Control `[BLOCKER]`

- [ ] Endpoint explicitly declares AuthN requirement and AuthZ permission/policy (fail closed).
- [ ] Tenant scope and ownership derived server-side—never trust client `tenantId`, `userId`, `role`, or calculated prices/totals.
- [ ] Input DTO uses strict allowlist schema (rejects unknown fields / prevents mass assignment).
- [ ] Output DTO projects explicit allowlisted fields (no raw ORM row dumps or internal secrets).
- [ ] Rate limit tier configured (stricter on auth, search, export, and expensive mutations).
- [ ] Request body size limit enforced; file uploads use pre-signed URLs or bounded multipart streaming.

## Reliability, Pagination & Concurrency `[HIGH]`

- [ ] List endpoints use **cursor/keyset pagination** (with hard `limit <= 100` max) and allowlisted sort/filter params only.
- [ ] Non-idempotent `POST` mutations accept `Idempotency-Key` scoped by `(tenant_id, endpoint)` with payload hash verification.
- [ ] Mutable updates guard against lost writes via optimistic lock (`version` / `ETag` + `If-Match`) or explicit row locks.
- [ ] Response includes `X-Request-Id` / trace correlation header for rapid support debugging.
- [ ] Proper caching headers set (`Cache-Control: no-store` on sensitive/private payloads; safe `ETag`/`max-age` on immutable public resources).

## Webhooks (If Applicable) `[BLOCKER]`

- [ ] Inbound webhooks verify raw-body HMAC in constant time + timestamp window + unique event deduplication, replying `2xx` quickly before async work.
- [ ] Outbound webhooks sign payloads with rotating per-tenant secrets and enforce SSRF DNS/IP validation.

## Testing `[HIGH]`

- [ ] Contract tests validate request/response shapes against OpenAPI schema.
- [ ] Negative tests cover `401`, `403`, cross-tenant `404`/`403`, `422`, `409`, and `429`/replay paths.
