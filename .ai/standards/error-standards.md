# Error Handling & RFC 9457 Problem Details Standard

> **Scope:** Error taxonomy, domain/application/infrastructure error separation, HTTP RFC 9457 serialization, retryability classification, and safe client messaging.

---

## 1. Error Taxonomy & Hierarchy

Never throw bare strings (`throw 'invalid'`) or untyped `new Error('something failed')` in domain/application code.

```text
AppError (abstract base: code, statusHint, isOperational, retryable, details)
├── DomainError                 # Business invariant violations (expected, operational)
│   ├── ValidationError         # Input/VO rule failure (422)
│   ├── InvalidStateTransition  # Lifecycle rule violation (409)
│   └── BusinessRuleError       # Insufficient funds, credit limit exceeded (422/409)
├── ApplicationError            # Use-case boundary failures
│   ├── UnauthorizedError       # Missing/invalid credentials (401)
│   ├── ForbiddenError          # Authenticated but unauthorized (403)
│   ├── NotFoundError           # Resource absent or hidden across tenant boundary (404)
│   ├── ConflictError           # Duplicate key / optimistic version mismatch (409)
│   ├── PreconditionFailedError # ETag / If-Match mismatch (412)
│   ├── IdempotencyConflict     # Same key reused with different payload (422)
│   └── RateLimitExceededError  # Quota exhausted (429)
└── InfrastructureError         # Technical/dependency failures (logged with full cause)
    ├── ExternalServiceError    # Upstream 5xx / malformed response (502/503, retryable?)
    ├── ExternalTimeoutError    # Timeout waiting on upstream (504, retryable=true)
    └── PersistenceError        # Unexpected DB failure (opaque 500 to client)
```

**Operational vs. Programmer Errors:**
- **Operational (`isOperational: true`):** Expected runtime conditions handled cleanly via typed responses/retries.
- **Programmer bugs (null deref, assertion failure, corrupted state):** Log at `error` with stack + `requestId`, return opaque `500 Internal Server Error`, trigger alerts.

---

## 2. HTTP Status & RFC 9457 Mapping

Always respond with `Content-Type: application/problem+json`:

| Error Class / Code | HTTP Status | Expose `detail` to Client? | Log Level |
|---|---|---|---|
| `VALIDATION_FAILED` | `422 Unprocessable Entity` | Yes (structured field errors, safe messages) | `info` / `debug` |
| `MALFORMED_REQUEST` | `400 Bad Request` | Yes (generic JSON/syntax hint) | `info` |
| `UNAUTHENTICATED` | `401 Unauthorized` | Generic (`Authentication required.`) | `info` |
| `FORBIDDEN` | `403 Forbidden` | Generic (`You do not have permission.`) | `warn` |
| `RESOURCE_NOT_FOUND` | `404 Not Found` | Generic (never leak whether ID exists in another tenant!) | `info` |
| `CONCURRENCY_CONFLICT` / `DUPLICATE` | `409 Conflict` | Safe domain message | `info` / `warn` |
| `RATE_LIMITED` | `429 Too Many Requests` | Yes + `Retry-After` header | `warn` |
| `UPSTREAM_UNAVAILABLE` | `503 Service Unavailable` | Generic (`Service temporarily unavailable.`) | `error` |
| `UPSTREAM_TIMEOUT` | `504 Gateway Timeout` | Generic (`Request timed out.`) | `error` |
| Unknown / `INTERNAL_ERROR` | `500 Internal Server Error` | **NEVER** — always opaque + `requestId` | `error` |

### Information Disclosure Prohibition
NEVER return any of the following in API responses:
- Stack traces, file paths, or line numbers.
- SQL statements, constraint names, table/column names, or ORM error codes.
- Environment variable names, internal hostnames, or third-party secret errors.
- Account-enumeration hints (e.g., `"Email not found"` vs `"Wrong password"` on login — always return `"Invalid email or password."`).

---

## 3. Swallowed Errors & Async Failure Rules

- **Forbidden:** Empty `catch {}`, `catch (e) { console.log(e); return null; }`, or returning `200 OK` with `{ success: false }`.
- **Always preserve error cause:** `throw new PersistenceError('Failed to save invoice', { cause: err })`.
- **Floating promises forbidden:** Enable ESLint `@typescript-eslint/no-floating-promises` and `@typescript-eslint/only-throw-error`.
- **Background jobs:** Distinguish **permanent errors** (invalid payload, missing record -> route immediately to DLQ without wasting retries) from **transient errors** (network timeout, deadlock -> exponential backoff + jitter up to max attempts -> DLQ + alert).

---

## 4. Verification Checklist

- [ ] Global error handler converts all errors into RFC 9457 `application/problem+json` with `requestId`.
- [ ] Zero stack traces, SQL snippets, internal paths, or vendor error payloads leak in `4xx`/`5xx` responses.
- [ ] Cross-tenant ID probes return identical `404` responses as non-existent IDs (no tenant enumeration).
- [ ] Every `catch` block either handles/translates with explicit domain intent (preserving `cause`) or rethrows.
- [ ] Queue workers distinguish retryable transient vs. non-retryable permanent errors with DLQ alerting.
