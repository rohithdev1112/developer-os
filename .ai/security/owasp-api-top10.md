# OWASP API Security Top 10:2023 — Engineering Specification

> **Standard:** OWASP API Security Top 10 (2023 Edition) aligned with ASVS L2.  
> **Scope:** REST (`/api/v1/...`), GraphQL, tRPC, gRPC, BFF endpoints, and partner webhooks.

---

## API Threat Summary

| ID | Risk | Core Control |
|---|---|---|
| API1:2023 | Broken Object Level Authorization (BOLA) | Scope every DB query by `tenantId` + object owner/policy |
| API2:2023 | Broken Authentication | Asymmetric JWT/opaque sessions, MFA, brute-force limits |
| API3:2023 | Broken Object Property Level Authorization (BOPLA) | Explicit input allowlist DTOs & output response projection |
| API4:2023 | Unrestricted Resource Consumption | Rate limits, max pagination size, query depth/cost caps, timeouts |
| API5:2023 | Broken Function Level Authorization (BFLA) | Central deny-by-default RBAC middleware per HTTP method + route |
| API6:2023 | Unrestricted Access to Sensitive Business Flows | Bot mitigation, per-account quotas, idempotency, state machines |
| API7:2023 | Server Side Request Forgery (SSRF) | Allowlisted outbound proxy, IP pinning, metadata block |
| API8:2023 | Security Misconfiguration | Strict headers, CORS allowlist, disabled introspection in prod |
| API9:2023 | Improper Inventory Management | OpenAPI source-of-truth, deprecated version sunset headers |
| API10:2023 | Unsafe Consumption of APIs | Validate third-party API responses, strict timeouts, TLS verification |

---

## API1:2023 — Broken Object Level Authorization (BOLA)

- Use UUIDv4/ULID/UUIDv7 instead of sequential integers where enumeration risk exists — **never rely on ID unpredictability as authorization**.
- Resolve the resource through a tenant- and actor-scoped repository query (`WHERE id = $1 AND tenant_id = $2`).
- Re-check authorization for nested IDs (`POST /orders/:orderId/items/:itemId` verifies both `orderId` and `itemId` belong to the caller's tenant and each other).

---

## API3:2023 — Broken Object Property Level Authorization (BOPLA)

Combines **Mass Assignment** (excessive write) and **Excessive Data Exposure** (excessive read).

### Vulnerable vs Hardened Pattern (TypeScript / Zod)
```ts
// VULNERABLE: Spreads req.body into ORM update (attacker sends { role: "admin", creditMinor: 999999 })
app.patch('/api/v1/users/me', requireAuth, async (req, res) => {
  const user = await db.user.update({
    where: { id: req.auth.userId },
    data: req.body,
  });
  return res.json(user); // Leaks passwordHash, mfaSecret, internalFlags
});

// HARDENED: Strict input DTO (.strict() rejects unknown keys) + explicit output projection
import { z } from 'zod';

const updateProfileSchema = z
  .object({
    displayName: z.string().trim().min(1).max(100),
    timezone: z.enum(['UTC', 'America/New_York', 'Europe/London', 'Asia/Kolkata']),
  })
  .strict();

app.patch('/api/v1/users/me', requireAuth, async (req, res) => {
  const parsed = updateProfileSchema.safeParse(req.body);
  if (!parsed.success) {
    return res.status(400).json({
      type: 'https://errors.example.com/validation-error',
      title: 'Invalid request body',
      status: 400,
      errors: parsed.error.flatten().fieldErrors,
    });
  }

  const user = await db.user.update({
    where: { id: req.auth.userId, tenantId: req.auth.tenantId },
    data: {
      displayName: parsed.data.displayName,
      timezone: parsed.data.timezone,
    },
    select: { id: true, displayName: true, timezone: true, updatedAt: true },
  });
  return res.json(user);
});
```

---

## API4:2023 — Unrestricted Resource Consumption

Mandatory hard caps across all endpoints:

| Resource | Hard Limit |
|---|---|
| JSON request body | `100 KB` default (`1 MB` explicit override for documented endpoints) |
| Pagination `limit` | Default `25`, hard max `100` (cursor-based preferred over large `OFFSET`) |
| Request timeout | `10s` API routes, `5s` DB statement timeout (`SET LOCAL statement_timeout`) |
| Array input lengths | Explicit `.max(N)` on every Zod/DTO array (e.g., max 100 bulk IDs) |
| GraphQL depth / complexity | Max depth `7`, max aliases `15`, cost budget enforced before execution |
| File upload size | Explicit per-route cap (see [uploads.md](./uploads.md)) |
| Export/report jobs | Async queued job with per-tenant concurrency limit |

---

## API5:2023 — Broken Function Level Authorization (BFLA)

- Every route definition must explicitly declare its required permission (`requirePermission('users:delete')`) or public marker (`@Public()`). Automated route-inventory tests fail CI if any route has neither.
- Verify HTTP verb authorization separately (`GET /users` vs `DELETE /users` — never share coarse route-prefix checks that accidentally permit mutating methods).
- Never trust `X-HTTP-Method-Override` headers in production.

---

## API6:2023 — Sensitive Business Flows

- Examples: coupon brute-forcing, ticket scalping, mass account creation, SMS/OTP pumping, referral abuse, free-tier API mining.
- Controls:
  - Velocity limits per account, IP, device fingerprint, and destination phone/email.
  - Explicit finite state machine transitions enforced in SQL (`UPDATE orders SET status = 'paid' WHERE id = $1 AND status = 'pending'`).
  - `Idempotency-Key` header required on all non-idempotent financial and order-creation `POST` endpoints.

---

## API8:2023 — API Security Misconfiguration

- Respond with RFC 9457 Problem Details (`application/problem+json`); never return raw stack traces, ORM errors, or SQL query fragments.
- Enforce `Content-Type: application/json` check on JSON mutations to block form-encoded CSRF and parser confusion.
- Disable GraphQL introspection and Playground in production environments.
- Set `Cache-Control: no-store` on authenticated/private API responses.

---

## API9:2023 — Improper Inventory Management

- Maintain versioned OpenAPI 3.1 specs in repo (`/openapi/v1.yaml`) generated or contract-tested against live routes.
- Route prefixes explicitly versioned (`/api/v1/...`); deprecated versions return `Deprecation` and `Sunset` HTTP headers and are removed on schedule.
- Never expose staging, shadow, debug, or `/internal/*` endpoints on public ingress; gate `/metrics` and `/health/details` to internal networks or mTLS.

---

## API10:2023 — Unsafe Consumption of APIs

- Treat **all** upstream/third-party API responses as untrusted external input:
  - Parse responses with strict Zod/DTO schemas.
  - Verify TLS certificates (`rejectUnauthorized: true` — never disable TLS checks).
  - Set explicit connect/read timeouts and bounded retries with exponential backoff + jitter.
  - Never redirect credentials or `Authorization` headers to cross-origin redirect targets.
  - Never execute or interpolate third-party payloads directly into SQL, shell, or HTML.

---

## Negative Test Cases

- [ ] API1: Send Tenant A's valid JWT with Tenant B's object IDs in path, query, and nested JSON body → assert `404`.
- [ ] API3: Send extra fields (`isAdmin: true`, `tenantId: "<other>"`, `priceMinor: 0`) in `POST`/`PATCH` → assert `400` rejected by `.strict()`.
- [ ] API3: Assert response payloads never contain `passwordHash`, `salt`, `refreshTokenHash`, `mfaSecret`, or internal audit fields.
- [ ] API4: Request `?limit=1000000` or 2 MB JSON payload → assert `400`/`413`.
- [ ] API4: Send deeply nested GraphQL query (depth 20) or 50 aliased fields → assert rejection before DB hit.
- [ ] API5: Replay `GET` route with `DELETE` or `PATCH` as read-only role → assert `403`.
- [ ] API6: Submit duplicate payment/order `POST` concurrently with same `Idempotency-Key` → assert single side effect.
- [ ] API10: Mock third-party API returning malformed JSON or 30s hang → assert graceful timeout and safe RFC 9457 error.

---

## Audit Verification Items

- [ ] Every endpoint appears in OpenAPI inventory with explicit authN/authZ classification.
- [ ] Zero endpoints bind raw `req.body` / `$request->all()` into ORM `create`/`update` calls.
- [ ] Body size limits, timeouts, pagination ceilings, and rate limits configured globally and overridden intentionally.
- [ ] Third-party HTTP clients validate schemas, enforce timeouts, and reject invalid TLS certificates.
