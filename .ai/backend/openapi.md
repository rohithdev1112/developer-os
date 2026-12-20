# OpenAPI 3.1 Contract-First Specification Standard

> **Scope:** Schema-driven REST API contracts, type generation, contract testing, and breaking-change gates.  
> **Companion Specs:** [api-design.md](./api-design.md) · [validation.md](./validation.md) · [error-handling.md](./error-handling.md)

---

## 1. Source-of-Truth Strategy

Choose **one** authoritative contract source per repository and generate everything else in CI — never maintain hand-duplicated Swagger annotations alongside Zod schemas:

- **TypeScript (Node/Express/Next.js) Recommended:** Zod schemas → OpenAPI 3.1 document via `@asteasolutions/zod-to-openapi` (or `zod-openapi`). Runtime validation, TS types, and API documentation share one exact definition.
- **Multi-Language / External Partner APIs:** Author `openapi/v1/openapi.yaml` directly (OpenAPI 3.1.0, JSON Schema Draft 2020-12), then generate TypeScript clients (`openapi-typescript`), PHP DTOs, and server request/response validation tests from it.
- Commit the generated `openapi/openapi.json` (or `openapi.yaml`) and fail CI if the committed artifact drifts from code.

---

## 2. Mandatory OpenAPI 3.1 Document Structure

Every service exposing HTTP APIs **must** define:
1. `openapi: "3.1.0"`, explicit `info.title`, `info.version` (SemVer), `info.contact`, and `servers` with HTTPS URLs (no localhost-only prod specs).
2. `components.securitySchemes` (`bearerAuth` JWT, `apiKeyHeader` if applicable) and top-level `security` with explicit `security: []` override only on intentionally public endpoints (`/health`, `/auth/login`, webhooks).
3. `components.schemas.ProblemDetails` conforming to RFC 9457 (including `errors` extension array for field validation).
4. `components.parameters` for reusable `RequestId`, `IdempotencyKey`, `IfMatch`, `Cursor`, `Limit`.
5. `components.headers` for `X-Request-Id`, `ETag`, `RateLimit-Limit`, `RateLimit-Remaining`, `RateLimit-Reset`, `Retry-After`.
6. Every endpoint specifies:
   - Unique `operationId` (`camelCase`, e.g., `issueInvoice`, `listCustomers`).
   - `tags` aligned to domain bounded contexts.
   - All possible response statuses (`2xx`, `400`, `401`, `403`, `404`, `409`, `412`, `422`, `429`, `500`).
   - Concrete, sanitized `examples` (never real PII, keys, or production IDs).
   - `deprecated: true` + Sunset notes when deprecating.

```ts
import { z } from 'zod';
import { extendZodWithOpenApi, OpenAPIRegistry, OpenApiGeneratorV31 } from '@asteasolutions/zod-to-openapi';

extendZodWithOpenApi(z);

export const registry = new OpenAPIRegistry();

export const problemDetailsSchema = registry.register(
  'ProblemDetails',
  z.object({
    type: z.string().url().openapi({ example: 'https://api.example.com/problems/validation-failed' }),
    title: z.string().openapi({ example: 'Validation Failed' }),
    status: z.number().int().min(400).max(599).openapi({ example: 422 }),
    detail: z.string().openapi({ example: 'One or more request fields failed validation.' }),
    instance: z.string().openapi({ example: '/api/v1/invoices' }),
    code: z.string().openapi({ example: 'VALIDATION_FAILED' }),
    requestId: z.string().openapi({ example: 'req_0195f2c48b2a7c1d9a4e' }),
    errors: z
      .array(
        z.object({
          field: z.string(),
          code: z.string(),
          message: z.string(),
        }),
      )
      .optional(),
  }),
);

registry.registerComponent('securitySchemes', 'bearerAuth', {
  type: 'http',
  scheme: 'bearer',
  bearerFormat: 'JWT',
});

export function buildOpenApiDocument() {
  return new OpenApiGeneratorV31(registry.definitions).generateDocument({
    openapi: '3.1.0',
    info: { title: 'Platform Core API', version: '1.0.0' },
    servers: [{ url: 'https://api.example.com' }],
  });
}
```

---

## 3. Schema Design Rules

- Set `additionalProperties: false` (Zod `.strict()`) on all **request** object schemas to prevent mass-assignment and catch client typos.
- Leave **response** schemas extensible for consumers, but validate outbound responses in staging/test environments to catch accidental PII or internal column leaks.
- Mark nullable fields explicitly with JSON Schema 3.1 type arrays (`type: ["string", "null"]`). Avoid ambiguous optional-vs-nullable semantics: document `PATCH` behavior clearly (`omitted` = unchanged, `null` = clear field, value = update).
- Represent monetary amounts as objects or suffixed fields: `{ amountMinor: z.string().regex(/^-?\d+$/), currency: z.string().length(3) }`.
- Never use `type: object` without `properties` except for explicitly bounded metadata maps (`maxProperties`, key regex, value length cap).

---

## 4. Docs Exposure & Security

- **Never** expose unauthenticated Swagger UI / OpenAPI JSON publicly for internal or admin APIs in production. Serve behind VPN/SSO or restrict to non-production environments (`NODE_ENV !== 'production'`).
- Public developer APIs serve a curated external spec built with explicit `x-visibility: public` filtering — strip all internal/ops endpoints before publishing.
- Never put real credentials, internal VPC hostnames, tenant IDs, or private webhook secrets into `examples` or `servers`.

---

## 5. CI Quality Gates

Every PR touching routes, controllers, or schemas must pass:
1. **Lint:** `spectral lint openapi/openapi.json` (enforce OWASP API ruleset — `@stoplight/spectral-owasp-ruleset` or Redocly CLI).
2. **Drift check:** Regenerate OpenAPI artifact and assert `git diff --exit-code openapi/`.
3. **Breaking-change diff:** `oasdiff breaking origin/main:openapi/openapi.json openapi/openapi.json --fail-on ERR` (blocks breaking changes under same `/v1` path unless explicitly overridden by a versioned ADR).
4. **Contract tests:** Integration tests validate actual HTTP responses (status, headers, body, RFC 9457 error shapes) against the compiled OpenAPI 3.1 spec.
5. **Typed client generation:** Regenerate frontend/mobile SDK types and verify downstream packages typecheck.

---

## 6. Operational Failure Modes

| Failure Mode | Impact | Mitigation |
|---|---|---|
| Docs drift from implementation | Broken partner integrations | Generate OpenAPI from Zod runtime schemas + CI drift check. |
| Silent breaking change in `/v1` | Mobile clients crash in production | `oasdiff breaking` gate required on every PR. |
| Internal routes leaked in public spec | Attack surface disclosure | Separate internal vs public tags; strip internal paths in build pipeline. |
| Missing error response schemas | Clients fail to handle `409`/`412`/`429` | Mandate shared RFC 9457 response references across all routes. |
| Unbounded generic objects in spec | Validation bypass / payload bloat | Spectral rule rejecting unconstrained `object` schemas in requests. |
