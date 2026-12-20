# Express Stack Standard

> **Authority:** Inherits [base-contract.md](../../.ai/standards/base-contract.md), [Standards Index](../../.ai/standards/README.md), and [AGENTS.md](../../AGENTS.md).  
> **Scope:** Hardened Express 5 (and async-safe Express 4) HTTP APIs, middleware pipelines, routing, and RFC 9457 error serialization.  
> **Canonical Refs:** [express.md](../../.ai/backend/express.md) · [api-design.md](../../.ai/backend/api-design.md) · [validation.md](../../.ai/backend/validation.md) · [error-handling.md](../../.ai/backend/error-handling.md) · [express rule](../../.ai/rules/express.md) · [api-standards.md](../../.ai/standards/api-standards.md)

---

## 1. Folder Structure

```text
express-api/
├── src/
│   ├── app.ts                          # Pure createApp(deps) factory (no .listen())
│   ├── server.ts                       # Config, DI wiring, server.listen(), shutdown
│   ├── config/
│   │   └── env.ts                      # CORS origins, trust proxy hops, limits, ports
│   ├── middleware/                     # Global ordered middleware builders
│   │   ├── request-context.ts          # Validated X-Request-Id + AsyncLocalStorage
│   │   ├── security-headers.ts         # Helmet CSP/HSTS/nosniff policy
│   │   ├── cors-policy.ts              # Explicit origin allow-list resolver
│   │   ├── rate-limit.ts               # Coarse IP + tenant/user rate limiters
│   │   ├── authenticate.ts             # Session/JWT/API-key verifier -> req.auth
│   │   ├── tenant-context.ts           # Active tenant membership check
│   │   ├── require-permission.ts       # Fail-closed RBAC/ABAC guard
│   │   ├── validate-request.ts         # Zod parser -> req.validated (immutable)
│   │   ├── idempotency.ts              # Idempotency-Key store for mutating POSTs
│   │   └── error-handler.ts            # Final 4-arg RFC 9457 serializer
│   ├── routes/
│   │   ├── health.routes.ts            # Unthrottled /healthz and /readyz
│   │   ├── webhooks.routes.ts          # Raw-body routes mounted BEFORE JSON parser
│   │   └── api-v1.routes.ts            # Versioned /api/v1 router registry
│   └── modules/
│       └── <domain>/
│           ├── index.ts                # Exports module router + public facade
│           ├── <domain>.routes.ts      # Per-route authz -> validate -> idempotency -> ctrl
│           ├── <domain>.controller.ts  # Thin HTTP <-> service command/DTO translator
│           ├── <domain>.schemas.ts     # Strict body/query/params/response schemas
│           ├── <domain>.service.ts     # Business use-cases & transactions
│           ├── <domain>.domain.ts      # Pure domain logic
│           └── <domain>.repository.ts  # Data access layer
├── openapi/                            # Versioned OpenAPI contract artifact
└── tests/
    └── api/                            # In-process Supertest integration suites
```

- `app.ts` `MUST` export a pure composition factory accepting injected dependencies and `MUST NOT` invoke `.listen()`, read `process.env` directly, or register OS signal handlers.
- Route modules `MUST` register thin controllers under `/api/v1/<plural-resource>`.

---

## 2. Naming Convention

| Artifact | Convention | Example Pattern |
|---|---|---|
| Middleware factories | `create<Concern>Middleware` / verb phrase | `requirePermission`, `validateRequest` |
| Routers | `<domain>.routes.ts` exporting router factory | `createInvoicesRouter` |
| Controllers | `<domain>.controller.ts` with HTTP action verbs | `listInvoices`, `createInvoice` |
| Route paths | Lowercase kebab-case plural resource nouns | `/api/v1/invoice-lines/:lineId` |
| Path parameters | Specific camelCase resource IDs | `:tenantId`, `:invoiceId` |
| Response/Request headers | Canonical HTTP casing | `X-Request-Id`, `Idempotency-Key`, `ETag` |
| Validated payload slot | Dedicated `req.validated` typed property | `req.validated.body`, `req.validated.query` |
| Error problem types | Stable URI slugs with RFC 9457 fields | `validation-error`, `forbidden` |

- Action sub-routes (e.g., `:id/void`) `MUST` be used only when a clean resource state transition cannot be expressed as standard REST verbs per [api-design.md](../../.ai/backend/api-design.md).

---

## 3. Architecture

### Mandatory Middleware Pipeline Order

```text
1. Disable x-powered-by, default etag off, explicit trust proxy hops, strict query parser
2. Request ID validation/generation + AsyncLocalStorage context
3. Structured HTTP access logger (secret/cookie/query redaction; ignore /healthz)
4. Security headers (helmet: strict API CSP, HSTS, nosniff, no-referrer)
5. Explicit CORS origin allow-list (+ safe OPTIONS preflight)
6. Health probes (GET /healthz, GET /readyz — unthrottled)
7. Raw-body webhook routes (express.raw BEFORE JSON parser)
8. Strict global JSON body parser (small default cap; reject bad Content-Type)
9. Coarse per-IP rate limiter
10. /api/v1 router -> authenticate -> tenant context -> fine-grained rate limit
    -> route-level requirePermission -> validateRequest -> idempotency -> thin controller
11. Catch-all 404 handler -> RFC 9457 Not Found error
12. Final 4-argument global error handler -> RFC 9457 JSON serializer
```

- **Thin controllers:** Controllers `MUST` only read `req.auth` / `req.validated`, invoke one application service method with a plain command object, set response headers, and serialize an explicit response DTO (never raw ORM records).
- **Zero business or DB logic in routes/controllers:** SQL queries, pricing/tax math, and third-party SDK calls `MUST NOT` appear inside Express handlers or middleware (except auth/idempotency/rate-limit stores behind ports).
- **Express 5 query safety:** Handlers `MUST NOT` mutate `req.query`; validated parsed data `MUST` live on `req.validated`.
- **Express 4 async safety:** On Express 4, every async handler/middleware `MUST` wrap rejections into `next(err)`; Express 5 forwards rejected promises natively.
- **Standardized responses:** Errors `MUST` conform to RFC 9457 Problem Details (`application/problem+json`) with stable `type`, `title`, `status`, `detail`, and `instance`/correlation ID per [error-standards.md](../../.ai/standards/error-standards.md).

Cross-references: [auth.md](../../.ai/backend/auth.md) · [multi-tenancy.md](../../.ai/backend/multi-tenancy.md) · [idempotency.md](../../.ai/backend/idempotency.md) · [webhooks.md](../../.ai/backend/webhooks.md) · [openapi.md](../../.ai/backend/openapi.md)

---

## 4. Security Rules

- `x-powered-by` `MUST` be disabled; `trust proxy` `MUST` be configured to an exact hop count or trusted CIDR list, never unconditional `true` (which enables IP spoofing and rate-limit bypass).
- Query parsing `MUST` restrict depth, array length, and parameter count (prefer `simple` parser) to prevent DoS and prototype/parameter pollution.
- Incoming `X-Request-Id` `MUST` be validated against a strict safe charset/length regex before echo or logging to prevent log injection.
- CORS `MUST` use an explicit allow-list function; `origin: '*'` paired with `credentials: true` is strictly forbidden.
- Security headers `MUST` set `default-src 'none'; frame-ancestors 'none'` for JSON APIs, HSTS with `includeSubDomains`, `nosniff`, and `no-referrer` per [headers.md](../../.ai/security/headers.md).
- Request body parsers `MUST` enforce tight default limits (e.g., 100 KB for JSON, explicit per-route overrides only for bulk/upload endpoints) and strict JSON parsing.
- Webhook endpoints `MUST` receive raw bytes prior to JSON parsing and verify HMAC signature using constant-time comparison + replay-window timestamp checks per [webhook-security.md](../../.ai/security/webhook-security.md).
- Schemas `MUST` reject unknown fields (strict mode) to block mass assignment and prototype keys (`__proto__`, `constructor`, `prototype`).
- Every private read and mutation `MUST` pass server-side authentication, tenant resolution, and object-level authorization middleware (prevent BOLA/IDOR) per [authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md).
- Error handlers `MUST NOT` leak stack traces, internal table names, SQL messages, or framework HTML error pages to clients.
- State-changing cookie-authenticated routes `MUST` enforce CSRF protections and `SameSite`/`HttpOnly`/`Secure` cookie flags per [csrf.md](../../.ai/security/csrf.md) and [sessions.md](../../.ai/security/sessions.md).

Cross-references: [api-security.md](../../.ai/security/api-security.md) · [rate-limiting.md](../../.ai/security/rate-limiting.md) · [uploads.md](../../.ai/security/uploads.md)

---

## 5. Performance Rules

- Global JSON/multipart parsing `MUST NOT` run on routes that do not accept bodies or that forward raw streams directly to object storage.
- List endpoints `MUST` enforce strict maximum page sizes and prefer cursor/keyset pagination over high-offset queries.
- Response compression `SHOULD` be terminated at the CDN/reverse proxy rather than CPU-bound inside the Node process (especially to reduce BREACH exposure on dynamic secrets).
- Rate limiters `MUST` use shared distributed stores (e.g., Redis) across replicas with short fail-safe timeouts, not per-process memory maps.
- Access logging `SHOULD` suppress high-frequency `/healthz` probes to reduce log ingestion cost and I/O noise.
- Large file exports and uploads `MUST` stream directly or offload via pre-signed object-storage URLs instead of buffering through Express memory.
- ETags `SHOULD` be emitted explicitly on cacheable resource reads rather than relying on Express's default weak hashing of full serialized responses.

Cross-references: [rate-limiting.md](../../.ai/backend/rate-limiting.md) · [caching.md](../../.ai/backend/caching.md) · [file-storage.md](../../.ai/backend/file-storage.md)

---

## 6. Testing Rules

- Integration tests `MUST` instantiate `createApp(deps)` in-process via Supertest without listening on fixed TCP ports.
- Tests `MUST` assert the full middleware contract: security headers present, CORS rejected for disallowed origins, invalid `X-Request-Id` replaced, oversized body returns `413`, bad `Content-Type` returns `415`, unmatched route returns JSON RFC 9457 `404`.
- Authz tests `MUST` verify unauthenticated (`401`), unauthorized role (`403`), and cross-tenant object access (`403`/`404`) across every endpoint.
- Validation tests `MUST` verify unknown fields, prototype keys, invalid UUIDs/enums, and missing required fields return structured `400`/`422` Problem Details.
- Webhook tests `MUST` assert raw-body HMAC verification succeeds for valid signatures and rejects tampered payloads or stale timestamps.
- Contract tests `SHOULD` validate response payloads against the committed OpenAPI specification.

Cross-references: [testing.md](../../.ai/backend/testing.md) · [testing-standards.md](../../.ai/standards/testing-standards.md)

---

## 7. Code Review Checklist

- [ ] Middleware ordering strictly preserves request ID -> logging -> headers -> CORS -> probes -> raw webhooks -> JSON parser -> rate limit -> API -> 404 -> error handler.
- [ ] `app.ts` performs pure composition with zero `.listen()` or signal side effects.
- [ ] `trust proxy`, query parser, body limits, and CORS allow-list are explicit and restrictive.
- [ ] Every private/mutating route enforces auth, tenant context, permission check, strict validation, and idempotency where non-idempotent.
- [ ] Controllers are thin adapters returning explicit DTOs (no raw DB rows or leaked internal fields).
- [ ] Catch-all 404 and 4-arg error handler return RFC 9457 JSON with zero stack trace or HTML leak.
- [ ] Webhook routes mount raw body parsing before `express.json()` and verify signatures + timestamps.
- [ ] Rate limiting uses a distributed store and covers auth/sensitive endpoints tightly.

---

## 8. Common Mistakes

| Mistake | Impact | Required Prevention |
|---|---|---|
| Mounting `express.json()` before `/webhooks` | Raw bytes lost; webhook HMAC verification always fails | Mount `/webhooks` with `express.raw()` strictly before JSON parser |
| Setting `app.set('trust proxy', true)` blindly | Spoofed `X-Forwarded-For` bypasses IP rate limits/audit logs | Configure exact proxy hop count or trusted CIDR subnet |
| Unhandled async rejection in Express 4 | Request hangs forever until timeout; sockets leak | Migrate to Express 5 or wrap async handlers to forward to `next` |
| Using `origin: '*'` with `credentials: true` | Broken browser behavior or insecure origin reflection | Validate against explicit origin allow-list |
| Returning Express default HTML 404/500 pages | Inconsistent API contract and leaked stack/framework clues | Mount JSON catch-all 404 + final 4-arg RFC 9457 handler |
| Mutating `req.query` in Express 5 | Runtime throw because `req.query` getter is read-only | Store validated inputs on `req.validated` |
| Validating only request body, skipping params/query/headers | Injection, type confusion, and unbounded pagination | Validate body, params, query, and security headers via strict schemas |

---

## 9. AI Instructions

1. `MUST` inspect `app.ts`, `middleware/`, `../../.ai/backend/express.md`, and `../../.ai/rules/express.md` before adding routes or middleware.
2. `MUST` preserve the exact middleware pipeline order whenever modifying `app.ts` or mounting new sub-routers.
3. `MUST` attach authentication, tenant scoping, permission guard, strict validation, and (for non-idempotent POSTs) idempotency middleware to every new protected endpoint.
4. `MUST NOT` generate fat controllers, raw SQL inside routes, wildcard CORS, or unvalidated `req.body`/`req.query` pass-throughs.
5. `MUST` return typed RFC 9457 error objects instead of ad-hoc `{ error: string }` JSON shapes or HTTP `200` error envelopes.
6. `MUST` accompany every new route with Supertest happy-path, validation-failure, and negative authz/cross-tenant tests.

---

## 10. Production Checklist

- [ ] `x-powered-by` disabled; `helmet` headers verified against live staging response.
- [ ] `trust proxy` hop count matches actual ingress/CDN topology and tested with spoofed headers.
- [ ] CORS allow-list contains only approved production origins (no localhost/wildcard entries).
- [ ] Distributed rate limiting active for global IP, auth endpoints, and per-tenant API tiers.
- [ ] Webhook HMAC verification tested against live raw-body payloads and replay timestamps.
- [ ] Default JSON body limit enforced; upload/bulk overrides documented and capped.
- [ ] OpenAPI spec regenerated, diffed for breaking changes, and published for consumers.
- [ ] 404 and 500 error responses verified to emit RFC 9457 JSON without stack traces or internal metadata.
