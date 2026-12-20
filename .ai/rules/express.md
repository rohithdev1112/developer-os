# Rule: Express.js Standards (Express 5+ / Hardened 4.x)

> **Scope:** REST APIs and BFF services built on Express.js.  
> **Companion:** [../backend/express.md](../backend/express.md), [nodejs.md](./nodejs.md), [api.md](./api.md), [security.md](./security.md).

---

## 1. Mandatory Middleware Pipeline Order (`MUST`)

Order matters. Wire middleware in this exact sequence:

1. `trust proxy` configured explicitly (e.g., exact hop count `1` behind LB — **never** `true` blindly).
2. `helmet()` (CSP, HSTS, `nosniff`, frame-ancestors, disable `X-Powered-By`).
3. Correlation ID middleware (`X-Request-Id` validated/generated UUID) + `pino-http` structured request logging with redaction.
4. Explicit `cors()` allowlist (never `*` with credentials).
5. Global rate limiter (Redis-backed in multi-instance deployments; tighter limits on `/auth/*`, `/otp/*`, `/webhooks/*`, exports).
6. Raw-body parser **only** on webhook routes requiring HMAC verification (mounted **before** `express.json()`).
7. Body parsers with tight size limits: `express.json({ limit: "100kb" })`, `express.urlencoded({ extended: false, limit: "100kb" })`.
8. Health endpoints (`/health/live`, `/health/ready`) — `/ready` checks DB/Redis connectivity without leaking internal hostnames.
9. Versioned feature routers (`/api/v1/...`), each enforcing authentication, authorization, tenant context, and Zod validation middleware.
10. 404 Not Found handler returning RFC 9457 Problem Details.
11. Central 4-arg error handler `(err, req, res, next)` returning RFC 9457 Problem Details and logging once with `requestId`.

---

## 2. Controller / Route Rules

### DO (`MUST`)
- **Thin controllers:** Parse/validate request (`params`, `query`, `body`) with Zod, extract `authContext` from verified server session/JWT, invoke one application service/use case, map domain result to explicit response DTO.
- **Async error forwarding:** Express 5 forwards rejected promises natively. On Express 4, wrap every async handler with `asyncHandler(fn)` so no rejection hangs the request.
- **Validate `req.query` & `req.params`:** Enforce scalar types (prevents HTTP Parameter Pollution where `?role=a&role=b` arrives as an array).
- **Explicit status codes:** `201 Created` (+ `Location` header) on resource creation, `204 No Content` on deletes, `202 Accepted` for queued async jobs, `409 Conflict` for duplicate/state violations.

### DON'T (`MUST NOT`)
- Never write SQL/Mongoose queries or business logic directly inside route callbacks.
- Never pass `req.body` directly into a service or repository (`service.create(req.body)` → mass assignment!).
- Never send raw ORM/Mongoose documents (`res.json(user)` leaks `passwordHash`, tokens, internal flags).
- Never mutate global `res.locals` without strong module augmentation typing.
- Never expose Swagger/OpenAPI dev explorer or debug endpoints unauthenticated in production.

---

## 3. Canonical Route Handler Pattern

```ts
import { Router } from "express";
import { z } from "zod";
import { requireAuth, requirePermission } from "../../middleware/auth.js";
import { validate } from "../../middleware/validate.js";
import type { InvoiceService } from "./invoice-service.js";

const CreateInvoiceBody = z
  .object({
    customerId: z.string().uuid(),
    currency: z.enum(["USD", "EUR", "INR", "GBP"]),
    lines: z
      .array(
        z.object({
          skuId: z.string().uuid(),
          quantity: z.number().int().positive().max(10_000),
        }).strict(),
      )
      .min(1)
      .max(200),
  })
  .strict();

export function createInvoiceRouter(service: InvoiceService): Router {
  const router = Router();
  router.use(requireAuth);

  router.post(
    "/",
    requirePermission("billing:invoice:create"),
    validate({ body: CreateInvoiceBody }),
    async (req, res) => {
      const invoice = await service.createDraft({
        tenantId: req.auth.tenantId,
        actorId: req.auth.userId,
        idempotencyKey: req.header("Idempotency-Key"),
        input: req.validated.body,
      });
      res.status(201).location(`/api/v1/invoices/${invoice.id}`).json(invoice);
    },
  );

  return router;
}
```

---

## 4. Verification Gate
- Integration tests (`supertest`) cover: happy path, malformed payload (`400`/`422`), unauthenticated (`401`), missing permission (`403`), cross-tenant access (`404`), oversized body (`413`), rate limit (`429`), and sanitized `500` without stack trace.
