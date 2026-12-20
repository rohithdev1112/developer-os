# Backend Engineering Guide (Node.js / TypeScript / Express)

Production standards for REST APIs and services built on **Node.js 22+ LTS**, **TypeScript strict mode**, and **Express / Fastify**. Grounded in Clean Architecture, zero-trust input validation, and RFC 9457 error handling.

---

## 1. Layered Module Structure

Keep transport concerns completely separated from business rules:

```text
src/modules/invoices/
├── index.ts                      # Public module facade (DTOs + service interface only)
├── http/
│   ├── invoices.routes.ts        # Express router, auth/rate-limit middleware wiring
│   ├── invoices.controller.ts    # Parse request -> invoke use case -> map response
│   └── invoices.schemas.ts       # Zod schemas (body, query, params, headers)
├── application/
│   ├── create-invoice.usecase.ts # Orchestration, authz policy, UnitOfWork, outbox
│   └── ports.ts                  # Repository, tax, ledger, clock interfaces
├── domain/
│   ├── invoice.entity.ts         # Aggregate invariants & state transitions
│   ├── invoice.errors.ts         # Typed domain errors
│   └── money.vo.ts               # Exact minor-unit / BigInt value object
└── infrastructure/
    └── pg-invoice.repository.ts  # Parameterized SQL + optimistic locking + RLS
```

**Hard Rule:** Controllers never call repositories or ORM models directly; domain entities never import `express`, `pg`, `mongoose`, `axios`, or `process.env`.

---

## 2. Startup & Environment Validation

Parse and validate **all** environment variables once at boot using Zod. Fail immediately (`process.exit(1)`) on missing/invalid values—never silently fall back to insecure defaults like `'dev-secret'`.

- Keep a typed immutable `config` object; ban direct `process.env.*` reads inside business modules.
- Configure graceful shutdown on `SIGTERM`/`SIGINT`: stop accepting connections, wait for in-flight requests (`<= 15 s`), close DB/Redis pools, flush OTel spans, then exit.

---

## 3. Request Validation & Security Middleware Order

Apply middleware in a deterministic order:

1. Request ID (`x-request-id` generated if missing/invalid format) & structured Pino HTTP logger (redacting `authorization`, `cookie`, tokens, passwords, PII).
2. Security headers (`helmet` configured with strict CSP/HSTS/no-sniff/frame-ancestors).
3. Strict CORS allowlist (never `origin: '*'` with `credentials: true`).
4. Body size limits (`express.json({ limit: '100kb' })`; higher limit only on explicit upload routes). **Exception:** webhook routes capture `rawBody` buffer *before* JSON parsing for HMAC verification.
5. Rate limiting (per-IP on auth/public endpoints; per-`(tenantId, route)` on authenticated endpoints).
6. Authentication middleware (verify session/JWT signature, `iss`, `aud`, `exp`, revocation status).
7. Tenant resolution & membership verification (bind immutable `TenantContext` via `AsyncLocalStorage`).
8. Route-level Zod validation (`body`, `query`, `params`) stripping unknown keys (`.strict()` on mutations to block mass assignment).
9. Authorization policy guard (RBAC/ABAC + ownership check).

---

## 4. API Design & Error Contract (RFC 9457)

- **Versioning:** Prefix routes with `/api/v1/...`.
- **Pagination:** Keyset/cursor pagination (`?limit=50&cursor=...`) for large/growing lists; cap `limit <= 100`. Never return unbounded arrays.
- **RFC 9457 Problem Details:** Every `4xx`/`5xx` response returns `application/problem+json`:

```json
{
  "type": "https://api.example.com/errors/validation-failed",
  "title": "Validation Failed",
  "status": 422,
  "detail": "One or more fields failed validation.",
  "instance": "/api/v1/invoices",
  "requestId": "req_0195f1b24e7a",
  "errors": [{ "field": "dueDate", "code": "invalid_date" }]
}
```

- **Never leak** stack traces, SQL queries, constraint names, internal hostnames, or raw SDK errors in production responses.
- **Never return `200 OK`** with `{ success: false, error: ... }`.

---

## 5. Async & Reliability Rules

- **Zero floating promises:** Enforce ESLint `@typescript-eslint/no-floating-promises`.
- **Explicit outbound timeouts:** Always pass `AbortSignal.timeout(ms)` to `fetch` and explicit socket/query timeouts to DB and Redis clients.
- **No event-loop blocking:** Never run synchronous crypto, huge `JSON.parse`/`JSON.stringify`, regexes vulnerable to ReDoS, or image/PDF generation on the main HTTP thread—offload to workers.
- **Centralized error handler:** Catch rejected async handlers (Express 5 natively forwards async rejections; wrap explicitly on Express 4) and map domain error classes to HTTP status codes in **one** boundary middleware.

---

## 6. Database Access Defaults

- Parameterized queries only (`$1, $2` in PostgreSQL, `?` in MySQL, strictly typed allowlisted filters in MongoDB—never pass `req.body` directly into `$where` / `find()`).
- Wrap multi-step state mutations in explicit DB transactions with `SET LOCAL app.tenant_id` for RLS.
- Specify explicit column lists; ban `SELECT *` in production queries.

---

## 7. Related Guides & Checklists

- [Backend Advanced Guide](./backend-advanced.md)
- [Database Guide](./database-guide.md)
- [Security Baseline](./security-baseline.md)
- [API Design Checklist](../checklists/api-design.md)
- [Backend AI Standards](../.ai/backend/api-design.md)
