# Express.js Production Architecture & Middleware Standard

> **Scope:** Hardened Express 5 (and Express 4 async-safe notes) HTTP server factory, exact middleware ordering, security headers, CORS, body parsing, and route registration.  
> **Companion Specs:** [nodejs.md](./nodejs.md) · [api-design.md](./api-design.md) · [error-handling.md](./error-handling.md) · [validation.md](./validation.md)

---

## 1. App Factory Separation

Always export `createApp(deps)` separately from `server.ts` so integration tests (Supertest / Vitest) can instantiate isolated Express apps without binding TCP ports or triggering process signals.

```text
src/app.ts      → Pure composition: middleware + routers + error handler (no .listen())
src/server.ts   → Config load, DI wiring, server.listen(), timeouts, graceful shutdown
```

---

## 2. Exact Middleware Pipeline Order (Security-Critical)

Order matters. Swapping two lines can break webhook HMACs, swallow request IDs, or bypass rate limits:

1. **Disable fingerprinting:** `app.disable('x-powered-by')` + `app.set('etag', false)` (use explicit resource ETags) + `app.set('trust proxy', env.TRUST_PROXY_HOPS)` (never unconditional `true`).
2. **Query parser hardening:** `app.set('query parser', 'simple')` (or bounded `qs` with `depth: 2`, `arrayLimit: 50`, `parameterLimit: 100`).
3. **Request Context & Tracing:** Assign/validate `X-Request-Id`, attach `AsyncLocalStorage` context, start high-resolution timer.
4. **Structured HTTP Access Logger:** `pino-http` using the request ID and redacting auth headers/cookies/query tokens.
5. **Security Headers (`helmet`):** Strict CSP (API default `default-src 'none'; frame-ancestors 'none'`), HSTS (`max-age=31536000; includeSubDomains`), `X-Content-Type-Options: nosniff`, `Referrer-Policy: no-referrer`.
6. **CORS Allow-List:** Explicit origin allow-list function; never `origin: '*'` with `credentials: true`. Short-circuit `OPTIONS` preflight safely.
7. **Health Probes (unthrottled):** `GET /healthz`, `GET /readyz`.
8. **Raw-Body Webhook Routes:** Mounted with `express.raw({ type: 'application/json', limit: '2mb' })` **before** `express.json()`.
9. **Global Body Parsers:** `express.json({ limit: '100kb', strict: true })` (override per specific upload/bulk route only). Reject unexpected `Content-Type` with `415`.
10. **Global Coarse Rate Limiter:** Per-IP DDoS/abuse ceiling.
11. **Versioned API Router (`/api/v1`):**
    - Authentication middleware (verifies session cookie / JWT / API key; populates `req.auth`).
    - Tenant resolution + active membership verification.
    - Fine-grained tenant/user rate limiter.
    - Route-level: `requirePermission(...)` → `validateRequest(...)` → `idempotency(...)` → thin controller.
12. **404 Not Found Handler:** Converts unmatched routes to RFC 9457 `AppError(404)` (never default HTML response).
13. **Global Error Handler:** Final 4-argument `(err, req, res, next)` RFC 9457 serializer (see [error-handling.md](./error-handling.md)).

---

## 3. Production App Factory (Strict TypeScript)

```ts
import express, { type Express, type RequestHandler } from 'express';
import helmet from 'helmet';
import cors from 'cors';
import { pinoHttp } from 'pino-http';
import { randomUUID } from 'node:crypto';
import { createErrorHandler } from './errors/error-handler.js';
import { Errors } from './errors/app-error.js';
import type { Logger } from './logging/logger.js';

export interface AppDependencies {
  readonly logger: Logger;
  readonly allowedOrigins: readonly string[];
  readonly trustProxy: number | string | false;
  readonly problemBaseUrl: string;
  readonly isDraining: () => boolean;
  readonly checkReadiness: () => Promise<boolean>;
  readonly webhooksRouter: express.Router;
  readonly apiV1Router: express.Router;
}

export function createApp(deps: AppDependencies): Express {
  const app = express();

  app.disable('x-powered-by');
  app.set('etag', false);
  app.set('trust proxy', deps.trustProxy);
  app.set('query parser', 'simple');

  // 1. Request ID & context
  app.use((req, res, next) => {
    const incoming = req.get('x-request-id');
    const requestId = incoming && /^[A-Za-z0-9._-]{8,64}$/.test(incoming) ? incoming : `req_${randomUUID()}`;
    req.context = { requestId };
    res.setHeader('X-Request-Id', requestId);
    next();
  });

  // 2. Structured access logging
  app.use(
    pinoHttp({
      logger: deps.logger,
      genReqId: (req) => req.context?.requestId ?? randomUUID(),
      customProps: (req) => ({ tenantId: req.context?.tenantId, userId: req.context?.userId }),
      autoLogging: {
        ignore: (req) => req.url === '/healthz',
      },
    }),
  );

  // 3. Security headers
  app.use(
    helmet({
      contentSecurityPolicy: {
        directives: { defaultSrc: ["'none'"], frameAncestors: ["'none'"] },
      },
      hsts: { maxAge: 31_536_000, includeSubDomains: true },
      referrerPolicy: { policy: 'no-referrer' },
    }),
  );

  // 4. Explicit CORS allow-list
  const originSet = new Set(deps.allowedOrigins);
  app.use(
    cors({
      origin(origin, callback) {
        if (!origin) return callback(null, true); // non-browser / same-origin
        if (originSet.has(origin)) return callback(null, true);
        return callback(Errors.forbidden('Origin is not allowed by CORS policy.'));
      },
      credentials: true,
      methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
      allowedHeaders: ['Content-Type', 'Authorization', 'X-Request-Id', 'Idempotency-Key', 'If-Match', 'If-None-Match'],
      exposedHeaders: ['X-Request-Id', 'ETag', 'RateLimit-Limit', 'RateLimit-Remaining', 'RateLimit-Reset', 'Retry-After'],
      maxAge: 600,
    }),
  );

  // 5. Health & readiness
  app.get('/healthz', (_req, res) => {
    res.status(200).json({ status: 'ok' });
  });
  app.get('/readyz', async (_req, res) => {
    if (deps.isDraining()) {
      res.status(503).json({ status: 'draining' });
      return;
    }
    const ready = await deps.checkReadiness();
    res.status(ready ? 200 : 503).json({ status: ready ? 'ready' : 'unavailable' });
  });

  // 6. Webhooks (raw body preserved)
  app.use('/webhooks', express.raw({ type: 'application/json', limit: '2mb' }), deps.webhooksRouter);

  // 7. JSON parser for standard API routes
  app.use(express.json({ limit: '100kb', strict: true }));

  // 8. Versioned API
  app.use('/api/v1', deps.apiV1Router);

  // 9. Catch-all 404 → RFC 9457
  app.use((_req, _res, next) => {
    next(Errors.notFound('Endpoint'));
  });

  // 10. Global error handler
  app.use(createErrorHandler(deps.logger, deps.problemBaseUrl));

  return app;
}

/** Required only on Express 4; Express 5 forwards rejected promises natively. */
export const asyncHandler =
  (fn: (...args: Parameters<RequestHandler>) => Promise<void>): RequestHandler =>
  (req, res, next) => {
    void fn(req, res, next).catch(next);
  };
```

---

## 4. Thin Controller Rules

Controllers handle **HTTP translation only**:
- Read `req.auth`, `req.validated`.
- Invoke a single application service method with a plain typed command object.
- Set HTTP headers (`Location`, `ETag`, `Idempotency-Replayed`) and return serialized DTO (never raw ORM model).
- **Zero** SQL queries, business calculations, or direct external SDK calls inside controllers.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Express 4 hangs request on rejected async handler | Upgrade to Express 5 or wrap every async handler with `asyncHandler`. |
| `express.json()` breaks webhook signature check | Mount `/webhooks` with `express.raw()` strictly before `express.json()`. |
| HTML stack trace leaked on 404/500 | Always mount JSON catch-all 404 + 4-arg RFC 9457 error handler. |
| `X-Request-Id` log injection | Validate incoming header against strict regex `/^[A-Za-z0-9._-]{8,64}$/`. |
| Prototype pollution via `JSON.parse` | Validate parsed payloads with Zod `.strict()`; reject `__proto__`/`constructor` keys. |
| Express `req.query` mutation crash in v5 | Put validated parsed values into `req.validated`. |
