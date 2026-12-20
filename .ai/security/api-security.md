# API Security Specification (REST, GraphQL, RPC)

> **Standards:** OWASP API Security Top 10:2023, OWASP ASVS v4.0.3 V13, RFC 9457 (Problem Details), OpenAPI 3.1.  
> **Scope:** Public APIs, BFFs, internal microservices, partner endpoints, GraphQL, and tRPC routers.

---

## 1. Threat Vectors

- BOLA/IDOR via manipulated path/query/body identifiers.
- Mass assignment / BOPLA (`req.body` spread into DB updates; over-exposed entity returns).
- HTTP verb tampering, parameter pollution (`?role=user&role=admin`), and content-type confusion.
- Resource exhaustion (unbounded list queries, deep GraphQL queries, slowloris, huge JSON payloads).
- Replay of non-idempotent financial/order mutations.
- Leaked stack traces, SQL errors, or internal schema metadata in error payloads.

---

## 2. Mandatory Transport & Contract Controls

| Control | Standard Requirement |
|---|---|
| Versioning | Explicit URL prefix: `/api/v1/...`; sunset headers for deprecated versions |
| Content-Type | Enforce `application/json` on JSON mutations (`415 Unsupported Media Type` otherwise) |
| Request Body Cap | `100 KB` default (`1 MB` max for explicit bulk/import routes) |
| Pagination | Cursor-based pagination preferred; `limit` default `25`, max `100` |
| Timeouts | `10s` HTTP handler timeout; `5s` DB query timeout; `3–5s` upstream HTTP timeout |
| Idempotency | Require `Idempotency-Key` (UUIDv4, 24h TTL scoped by `tenantId + route + actorId`) on mutating payment/order/payout `POST` |
| Caching | `Cache-Control: no-store` on all authenticated/private API responses |
| Error Format | RFC 9457 `application/problem+json` with stable `type`, `title`, `status`, `detail`, `instance`, `requestId` |

---

## 3. Hardened Express / TypeScript API Boundary

```ts
import express, { type Request, type Response, type NextFunction } from 'express';
import { z } from 'zod';
import { randomUUID } from 'node:crypto';

// 1. Strict body cap + disallow parameter pollution via schema validation
export const apiRouter = express.Router();
apiRouter.use(express.json({ limit: '100kb', strict: true }));

// 2. Enforce JSON Content-Type for mutating endpoints
export function requireJsonContentType(req: Request, res: Response, next: NextFunction): void {
  if (['POST', 'PUT', 'PATCH'].includes(req.method) && !req.is('application/json')) {
    res.status(415).type('application/problem+json').json({
      type: 'https://errors.example.com/unsupported-media-type',
      title: 'Unsupported Media Type',
      status: 415,
      detail: 'Content-Type must be application/json',
      requestId: req.id,
    });
    return;
  }
  next();
}

// 3. Cursor pagination schema with hard ceiling
export const paginationSchema = z
  .object({
    cursor: z.string().min(1).max(256).optional(),
    limit: z.coerce.number().int().min(1).max(100).default(25),
    sort: z.enum(['created_at_desc', 'created_at_asc', 'total_desc']).default('created_at_desc'),
  })
  .strict();

// 4. Global RFC 9457 error handler — zero stack/DB leakage
export function problemErrorHandler(
  err: unknown,
  req: Request,
  res: Response,
  _next: NextFunction,
): void {
  const requestId = req.id ?? randomUUID();

  if (err instanceof z.ZodError) {
    res.status(400).type('application/problem+json').json({
      type: 'https://errors.example.com/validation-error',
      title: 'Validation Failed',
      status: 400,
      detail: 'One or more request fields failed validation.',
      requestId,
      errors: err.issues.map((i) => ({ path: i.path.join('.'), message: i.message })),
    });
    return;
  }

  // Log full structured details internally with correlation ID
  req.log?.error({ err, requestId, path: req.path, method: req.method }, 'Unhandled API error');

  res.status(500).type('application/problem+json').json({
    type: 'https://errors.example.com/internal-error',
    title: 'Internal Server Error',
    status: 500,
    detail: 'An unexpected error occurred.',
    requestId,
  });
}
```

---

## 4. Vulnerable vs Hardened: Idempotency Key Handling

```ts
// VULNERABLE: Non-atomic check-then-act allows double charge under concurrent requests
const existing = await db.order.findFirst({ where: { idempotencyKey } });
if (existing) return res.json(existing);
const order = await chargeAndCreateOrder(payload); // Race window!

// HARDENED: Unique DB constraint (tenant_id, route, idempotency_key) + request hash check
const requestHash = createHash('sha256').update(JSON.stringify(parsedPayload)).digest('hex');

const result = await db.$transaction(async (tx) => {
  const inserted = await tx.$executeRaw`
    INSERT INTO idempotency_keys (tenant_id, route, key, request_hash, status, expires_at)
    VALUES (${tenantId}, ${route}, ${idempotencyKey}, ${requestHash}, 'in_progress', now() + interval '24 hours')
    ON CONFLICT (tenant_id, route, key) DO NOTHING
  `;

  if (inserted === 0) {
    const existing = await tx.idempotencyKey.findUniqueOrThrow({
      where: { tenantId_route_key: { tenantId, route, key: idempotencyKey } },
    });
    if (existing.requestHash !== requestHash) {
      throw new ConflictError('Idempotency key reused with a different request payload.');
    }
    if (existing.status === 'in_progress') {
      throw new ConflictError('Request with this Idempotency-Key is currently processing.');
    }
    return { replay: true as const, statusCode: existing.statusCode, body: existing.responseBody };
  }

  const response = await executeCreateOrder(tx, parsedPayload);
  await tx.idempotencyKey.update({
    where: { tenantId_route_key: { tenantId, route, key: idempotencyKey } },
    data: { status: 'completed', statusCode: 201, responseBody: response },
  });
  return { replay: false as const, statusCode: 201, body: response };
});
```

---

## 5. GraphQL-Specific Hardening

- Disable introspection (`introspection: false`) and Sandbox/Playground in production.
- Enforce persisted queries (APQ or build-time allowlist) for first-party web/mobile clients.
- Limit query depth (`<= 7`), max aliases (`<= 15`), and total cost score before resolver execution.
- Enforce authorization **inside the domain service/resolver**, never only at top-level query root.
- Use DataLoader scoped **per request and per tenant** to prevent both N+1 DoS and cross-tenant cache leaks.

---

## 6. Service-to-Service & API Keys

- Format API keys with identifiable prefix + high entropy: `dos_live_<32-byte-base62>` (enables secret scanning and fast revocation).
- Store only `SHA-256` hash (or HMAC with server pepper) in DB; show plaintext once at creation.
- Bind every API key to a single `tenantId`, minimal scope list, expiration date, and optional IP allowlist.
- Compare hashes using `crypto.timingSafeEqual`.

---

## 7. Negative Test Cases

- [ ] Sending `POST /api/v1/orders` with `Content-Type: text/plain` returns `415`.
- [ ] Sending duplicate query param `?status=active&status=deleted` is rejected cleanly by Zod string validation (`400`).
- [ ] Sending `limit=5000` returns `400`; sending `200 KB` JSON returns `413`.
- [ ] Sending invalid JSON or malformed UUID returns `400` in `application/problem+json` without stack traces.
- [ ] Sending same `Idempotency-Key` with a different payload returns `409 Conflict`.
- [ ] Using an API key scoped to `orders:read` on `DELETE /api/v1/orders/:id` returns `403`.
- [ ] Authenticated response header contains `Cache-Control: no-store`.

---

## 8. Audit Verification Items

- [ ] OpenAPI 3.1 contract matches live routes; zero undocumented shadow endpoints.
- [ ] Global RFC 9457 error handler verified in production build (`NODE_ENV=production`).
- [ ] Rate limiting, body caps, timeouts, and pagination ceilings configured at gateway and app layer.
- [ ] No `X-HTTP-Method-Override` support and no stack trace leakage under fuzzing.
