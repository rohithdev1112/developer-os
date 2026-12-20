# Backend Error Handling & RFC 9457 Problem Details Standard

> **Scope:** Typed domain errors, HTTP mapping, RFC 9457 Problem Details, global error middleware, crash containment.  
> **Companion Specs:** [api-design.md](./api-design.md) · [logging.md](./logging.md) · [validation.md](./validation.md) · [express.md](./express.md)

---

## 1. Core Principles

1. **Fail closed & explicit.** Never swallow exceptions (`catch {}`), never return `200 OK` on failure, never fall back to permissive defaults on auth/validation/config errors.
2. **Separate operational vs programmer errors.**
   - *Operational errors* (validation failure, entity missing, conflict, upstream timeout, rate limit) are expected, typed, and mapped deterministically to RFC 9457 responses.
   - *Programmer errors* (null dereference, invariant assertion violated, unhandled rejection) trigger `500`, structured error logging with full stack trace internally, alert emission, and graceful process restart for `uncaughtException`.
3. **Never leak internals.** HTTP responses must never expose stack traces, SQL queries, table/column names, ORM errors, file paths, env vars, or upstream secret headers.
4. **Preserve causality.** Always wrap low-level errors with `{ cause: err }` so structured logs retain the root chain without mutating external responses.

---

## 2. RFC 9457 Problem Details Response Contract

Content-Type **must** be `application/problem+json; charset=utf-8`.

```json
{
  "type": "https://api.example.com/problems/invoice-already-issued",
  "title": "Invoice Already Issued",
  "status": 409,
  "detail": "Issued invoices are immutable and cannot be modified. Create a credit note instead.",
  "instance": "/api/v1/invoices/0195f2c4-8b2a-7c1d-9a4e-1b2c3d4e5f60",
  "code": "INVOICE_ALREADY_ISSUED",
  "requestId": "req_0195f2c90e117a4d8b32"
}
```

For validation failures (`422`), attach `errors` array using dot/bracket field paths:
```json
{
  "type": "https://api.example.com/problems/validation-failed",
  "title": "Validation Failed",
  "status": 422,
  "detail": "One or more request fields failed validation.",
  "instance": "/api/v1/invoices",
  "code": "VALIDATION_FAILED",
  "requestId": "req_0195f2c90e117a4d8b32",
  "errors": [
    { "field": "lines[0].unitPriceMinor", "code": "too_small", "message": "Must be a non-negative integer string." },
    { "field": "currency", "code": "invalid_enum_value", "message": "Unsupported ISO-4217 currency code." }
  ]
}
```

---

## 3. Typed Error Hierarchy (Strict TypeScript)

```ts
export interface ProblemFieldError {
  readonly field: string;
  readonly code: string;
  readonly message: string;
}

export class AppError extends Error {
  public readonly status: number;
  public readonly code: string;
  public readonly typeSlug: string;
  public readonly title: string;
  public readonly publicDetail: string;
  public readonly fieldErrors?: readonly ProblemFieldError[];
  public readonly isOperational: boolean;
  public readonly headers?: Readonly<Record<string, string>>;

  constructor(params: {
    status: number;
    code: string;
    typeSlug: string;
    title: string;
    publicDetail: string;
    internalMessage?: string;
    fieldErrors?: readonly ProblemFieldError[];
    headers?: Readonly<Record<string, string>>;
    isOperational?: boolean;
    cause?: unknown;
  }) {
    super(params.internalMessage ?? params.publicDetail, { cause: params.cause });
    this.name = new.target.name;
    this.status = params.status;
    this.code = params.code;
    this.typeSlug = params.typeSlug;
    this.title = params.title;
    this.publicDetail = params.publicDetail;
    this.isOperational = params.isOperational ?? params.status < 500;
    if (params.fieldErrors !== undefined) this.fieldErrors = params.fieldErrors;
    if (params.headers !== undefined) this.headers = params.headers;
  }
}

export const Errors = {
  validationFailed: (fieldErrors: readonly ProblemFieldError[]) =>
    new AppError({
      status: 422,
      code: 'VALIDATION_FAILED',
      typeSlug: 'validation-failed',
      title: 'Validation Failed',
      publicDetail: 'One or more request fields failed validation.',
      fieldErrors,
    }),
  unauthorized: (detail = 'Authentication is required.') =>
    new AppError({
      status: 401,
      code: 'UNAUTHORIZED',
      typeSlug: 'unauthorized',
      title: 'Unauthorized',
      publicDetail: detail,
      headers: { 'WWW-Authenticate': 'Bearer realm="api"' },
    }),
  forbidden: (detail = 'You do not have permission to perform this action.') =>
    new AppError({
      status: 403,
      code: 'FORBIDDEN',
      typeSlug: 'forbidden',
      title: 'Forbidden',
      publicDetail: detail,
    }),
  notFound: (resource: string) =>
    new AppError({
      status: 404,
      code: 'RESOURCE_NOT_FOUND',
      typeSlug: 'resource-not-found',
      title: 'Resource Not Found',
      publicDetail: `${resource} was not found.`,
    }),
  conflict: (code: string, title: string, detail: string) =>
    new AppError({
      status: 409,
      code,
      typeSlug: code.toLowerCase().replaceAll('_', '-'),
      title,
      publicDetail: detail,
    }),
  preconditionFailed: (currentEtag?: string) =>
    new AppError({
      status: 412,
      code: 'PRECONDITION_FAILED',
      typeSlug: 'precondition-failed',
      title: 'Precondition Failed',
      publicDetail: 'The resource was modified by another request. Reload and retry.',
      ...(currentEtag !== undefined ? { headers: { ETag: currentEtag } } : {}),
    }),
  rateLimited: (retryAfterSeconds: number) =>
    new AppError({
      status: 429,
      code: 'RATE_LIMIT_EXCEEDED',
      typeSlug: 'rate-limit-exceeded',
      title: 'Too Many Requests',
      publicDetail: 'Rate limit exceeded. Retry after the indicated delay.',
      headers: { 'Retry-After': String(Math.max(1, Math.ceil(retryAfterSeconds))) },
    }),
  upstreamUnavailable: (service: string, cause?: unknown) =>
    new AppError({
      status: 503,
      code: 'SERVICE_UNAVAILABLE',
      typeSlug: 'service-unavailable',
      title: 'Service Temporarily Unavailable',
      publicDetail: 'A required dependency is temporarily unavailable. Please retry shortly.',
      internalMessage: `Upstream dependency failed: ${service}`,
      isOperational: true,
      cause,
    }),
} as const;
```

---

## 4. Database & Driver Error Translation

Translate infrastructure exceptions **inside the repository layer** so domain services never depend on PostgreSQL `pg`, Prisma, MySQL, or MongoDB error codes:

| Infrastructure Error | Domain Translation |
|---|---|
| PG `23505` (`unique_violation`) | `409 Conflict` with specific constraint-mapped code (never raw constraint name). |
| PG `23503` (`foreign_key_violation`) | `422` or `409` depending on insert vs delete. |
| PG `23514` (`check_violation`) | `422` invariant error + bug alert (service validation should have caught it). |
| PG `40001` (`serialization_failure`) / `40P01` (`deadlock_detected`) | Bounded retry (max 3x with jitter) inside transaction helper; otherwise `409`/`503`. |
| PG `57014` (`query_canceled` / statement timeout) | `504` / `503` + alert on slow query. |
| Mongo `E11000` (duplicate key) | `409 Conflict`. |
| `AbortError` / upstream socket timeout | `504 Gateway Timeout` or `503 Service Unavailable`. |

---

## 5. Global Express Error Handler & Result Boundary

```ts
import type { ErrorRequestHandler, Request, Response, NextFunction } from 'express';
import { ZodError } from 'zod';
import { AppError, Errors } from './app-error.js';
import type { Logger } from '../logging/logger.js';

export function createErrorHandler(logger: Logger, problemBaseUrl: string): ErrorRequestHandler {
  return (err: unknown, req: Request, res: Response, _next: NextFunction): void => {
    const requestId = req.context?.requestId ?? 'unknown';

    if (res.headersSent) {
      logger.error({ err, requestId, path: req.originalUrl }, 'Error after headers already sent');
      res.destroy();
      return;
    }

    const appError = normalizeError(err);

    if (appError.headers) {
      for (const [key, value] of Object.entries(appError.headers)) {
        res.setHeader(key, value);
      }
    }

    const logMeta = {
      requestId,
      tenantId: req.context?.tenantId,
      userId: req.context?.userId,
      code: appError.code,
      status: appError.status,
      method: req.method,
      path: req.route?.path ?? req.path,
      err: appError.status >= 500 || !appError.isOperational ? err : undefined,
    };

    if (appError.status >= 500) {
      logger.error(logMeta, 'Unhandled or server error');
    } else if (appError.status === 401 || appError.status === 403 || appError.status === 429) {
      logger.warn(logMeta, 'Security or throttling response');
    } else {
      logger.info(logMeta, 'Client operational error');
    }

    res
      .status(appError.status)
      .type('application/problem+json; charset=utf-8')
      .json({
        type: `${problemBaseUrl}/${appError.typeSlug}`,
        title: appError.title,
        status: appError.status,
        detail: appError.publicDetail,
        instance: req.path,
        code: appError.code,
        requestId,
        ...(appError.fieldErrors !== undefined ? { errors: appError.fieldErrors } : {}),
      });
  };
}

function normalizeError(err: unknown): AppError {
  if (err instanceof AppError) return err;
  if (err instanceof ZodError) {
    return Errors.validationFailed(
      err.issues.map((issue) => ({
        field: issue.path.join('.') || '$',
        code: issue.code,
        message: issue.message,
      })),
    );
  }
  if (isSyntaxErrorWithStatus(err, 400)) {
    return new AppError({
      status: 400,
      code: 'MALFORMED_JSON',
      typeSlug: 'malformed-json',
      title: 'Malformed JSON',
      publicDetail: 'Request body contains invalid JSON syntax.',
      cause: err,
    });
  }
  if (isErrorWithStatus(err, 413)) {
    return new AppError({
      status: 413,
      code: 'PAYLOAD_TOO_LARGE',
      typeSlug: 'payload-too-large',
      title: 'Payload Too Large',
      publicDetail: 'Request body exceeds the maximum allowed size.',
      cause: err,
    });
  }
  return new AppError({
    status: 500,
    code: 'INTERNAL_SERVER_ERROR',
    typeSlug: 'internal-server-error',
    title: 'Internal Server Error',
    publicDetail: 'An unexpected error occurred. Reference the requestId when contacting support.',
    isOperational: false,
    cause: err,
  });
}

function isSyntaxErrorWithStatus(err: unknown, status: number): err is SyntaxError & { status: number } {
  return err instanceof SyntaxError && isErrorWithStatus(err, status);
}

function isErrorWithStatus(err: unknown, status: number): err is { status: number } {
  return typeof err === 'object' && err !== null && 'status' in err && (err as { status: unknown }).status === status;
}
```

### Typed Result Pattern for Domain Logic
For expected branch outcomes inside domain services (avoiding exception overhead for hot paths), use discriminated unions:
```ts
export type Result<T, E> = { readonly ok: true; readonly value: T } | { readonly ok: false; readonly error: E };
```

---

## 6. Process-Level Crash Containment

- Register `process.on('unhandledRejection', ...)` and `process.on('uncaughtException', ...)` at boot.
- On `uncaughtException`: log fatal with flush, stop accepting new connections, initiate bounded graceful shutdown (drain active HTTP requests within 10s), and exit with code `1` so the orchestrator restarts a clean process. Never keep serving traffic with corrupted heap state.
- Express 4 requires wrapping async route handlers (`asyncHandler`) or upgrading to Express 5 (which propagates rejected promises to error middleware natively).

---

## 7. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Error after `res.headersSent` | Guard with `res.headersSent`, log, `res.destroy()`. |
| Leaking `err.message` from PG/SDK | Only `AppError.publicDetail` is ever serialized to the client. |
| Raw `req.originalUrl` query logged with tokens | Log `req.route?.path ?? req.path` and redact query parameters. |
| Error log storm during outage | Aggregate/sample noisy expected `4xx`; alert on `5xx` ratio burn rate (SLO). |
| Missing `404` fallback handler | Mount catch-all `notFoundHandler` right before `errorHandler` so Express never emits HTML 404s. |
