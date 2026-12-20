# Rule: Error Handling & Resilience

> **Scope:** All backend APIs, workers, CLI scripts, frontend boundaries, React Native apps, and PHP services.  
> **Standard:** RFC 9457 Problem Details for HTTP APIs; explicit typed errors internally; zero leaked internals.

---

## 1. Error Classification Matrix

| Class | Examples | Log Level | Client Exposure | Retryable? |
|---|---|---|---|---|
| **Domain / Validation** | Invalid email, insufficient balance, duplicate SKU | `info` / `warn` | Safe RFC 9457 message + field errors (`400`/`409`/`422`) | No |
| **AuthN / AuthZ** | Expired token, missing permission, cross-tenant ID | `warn` (+ audit event) | Generic message (`401`/`403`/`404` for IDOR masking) | No |
| **Transient External** | 502/503, DB deadlock, Redis timeout, network reset | `warn` → `error` | Generic `503` + `Retry-After` if exhausted | Yes (bounded backoff + jitter) |
| **Programmer / Bug** | `TypeError`, invariant violation, null deref | `error` / `fatal` | Generic `500` + `traceId` only | No |

---

## 2. Non-Negotiable Rules

### DO (`MUST`)
- **Throw `Error` subclasses only** — never throw strings, plain objects, or numbers.
- **Preserve error cause** (`new DomainError("msg", { cause: err })` in JS/TS; `new DomainException("msg", 0, $previous)` in PHP).
- **Use RFC 9457 Problem Details** (`application/problem+json`) with `type`, `title`, `status`, `detail`, `instance`, and correlation `traceId`.
- **Mask cross-tenant existence:** Return `404 Not Found` (not `403`) when a tenant queries an ID owned by another tenant to prevent object enumeration.
- **Bound retries:** Max 3 attempts, exponential backoff + full jitter, **only** on idempotent operations or requests carrying an idempotency key.
- **Global handlers at edges:** Express error middleware, Next.js `error.tsx`/`global-error.tsx`, React ErrorBoundary, PHP exception handler, Node `unhandledRejection` + graceful shutdown.

### DON'T (`MUST NOT`)
- Never write empty `catch {}` or `catch (e) { console.log(e); return null; }`.
- Never return `200 OK` with `{ success: false, error: "..." }` on API failures.
- Never expose stack traces, SQL queries, constraint names, internal hostnames, file paths, or secret fragments in HTTP responses.
- Never retry `4xx` validation/auth errors or non-idempotent payment mutations without idempotency protection.
- Never catch errors just to rethrow them unmodified without adding context or translating across a layer boundary.

---

## 3. Canonical Application Error Hierarchy (TypeScript)

```ts
export class AppError extends Error {
  readonly code: string;
  readonly httpStatus: number;
  readonly expose: boolean;
  readonly details?: Readonly<Record<string, unknown>>;

  constructor(params: {
    code: string;
    message: string;
    httpStatus: number;
    expose?: boolean;
    details?: Readonly<Record<string, unknown>>;
    cause?: unknown;
  }) {
    super(params.message, params.cause !== undefined ? { cause: params.cause } : undefined);
    this.name = new.target.name;
    this.code = params.code;
    this.httpStatus = params.httpStatus;
    this.expose = params.expose ?? params.httpStatus < 500;
    if (params.details !== undefined) {
      this.details = params.details;
    }
  }
}

export class ConflictError extends AppError {
  constructor(code: string, message: string, cause?: unknown) {
    super({ code, message, httpStatus: 409, expose: true, cause });
  }
}
```

### RFC 9457 Response Payload
```json
{
  "type": "https://api.example.com/errors/invoice-already-posted",
  "title": "Conflict",
  "status": 409,
  "detail": "Invoice cannot be modified after posting to the ledger.",
  "instance": "/api/v1/invoices/inv_01J9XYZ",
  "code": "INVOICE_ALREADY_POSTED",
  "traceId": "4bf92f3577b34da6a3ce929d0e0e4736"
}
```

---

## 4. Verification Gate
- Tests assert HTTP status, `Content-Type: application/problem+json`, stable `code`, and absence of stack traces / SQL text in production mode (`NODE_ENV=production`).
- Every async route/worker path rejects into structured error logging with `traceId` / `requestId`.
