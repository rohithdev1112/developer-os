# API & Event Contract Testing

> **Purpose:** Guarantee frontend, mobile, partner, and microservice consumers never break silently from API drift, schema mismatches, missing RFC 9457 error shapes, or incompatible async event payloads.

---

## 1. OpenAPI 3.1 as Single Source of Truth

1. **Lint spec statically on every PR** (Spectral / Redocly CLI):
   - Versioned paths (`/api/v1/...`).
   - Explicit `security` schemes on every non-public endpoint (flag unprotected routes as errors).
   - Required `400`, `401`, `403`, `404`, `429`, `500` responses referencing RFC 9457 `ProblemDetails` schema.
   - Pagination envelope (`items`, `nextCursor`, `hasMore`) with bounded `limit` schema (`minimum: 1, maximum: 100`).
   - Explicit `Idempotency-Key` header definition on non-idempotent POST operations.
2. **Breaking-change detection in CI** (`oasdiff breaking base.yaml head.yaml`):
   - **BLOCK** PRs removing fields, tightening input constraints, changing types/enums, altering status codes, or making optional response fields nullable without version bump or deprecation window.
3. **Generated Client Types:** Generate TypeScript types (`openapi-typescript`) in CI and fail build on uncommitted drift between `openapi.yaml` and generated `.d.ts`.

---

## 2. Live Runtime Response Conformance

Assert **actual HTTP responses** in integration tests against the OpenAPI spec (e.g., `openapi-response-validator`, `jest-openapi`, or Schemathesis fuzzing against ephemeral staging/local stack):

```ts
// Verify every status, header, content-type, and field matches openapi.yaml
expect(response.status).toBe(201);
expect(response.headers['content-type']).toMatch(/^application\/json/);
expect(validateOpenApiResponse('POST', '/api/v1/invoices', response)).toEqual([]);

// Error path must strictly match RFC 9457
expect(badResponse.status).toBe(422);
expect(badResponse.headers['content-type']).toMatch(/^application\/problem\+json/);
expect(badResponse.body).toMatchObject({
  type: expect.any(String),
  title: expect.any(String),
  status: 422,
  detail: expect.any(String),
  traceId: expect.any(String),
});
```

- **Strict unknown-property checks:** Verify API rejects unexpected fields (`additionalProperties: false`) on write DTOs (mass-assignment guard) and handles unknown optional fields gracefully on client reads (tolerant reader).

---

## 3. Property-Based API Fuzzing (Schemathesis / Dredd)

Run against isolated local/staging instance with test credentials (never prod):
- Detects unexpected `500` crashes on boundary integers, unicode strings, empty arrays, missing required keys, invalid UUIDs, and oversized pagination limits.
- Verifies response schema conformance across randomized valid and invalid inputs.
- Flags slow endpoints exceeding p95 budget under fuzzed requests.

---

## 4. Async Event & Webhook Payload Contracts

- Version every domain event & outgoing webhook (`eventType`, `schemaVersion`, `eventId`, `occurredAt`, `tenantId`, `data`).
- Validate producer output against JSON Schema / Zod schema **before** publishing to queue/outbox.
- Test consumer backward compatibility against **N-1** historical schema fixtures so rolling deploys never crash in-flight queue messages.
- Verify incoming webhook tests include valid signature, tampered body rejection (`401`), expired timestamp replay rejection (`401`), and duplicate `eventId` idempotent no-op (`200`).
