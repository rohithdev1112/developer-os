# Typed API Layer Standards

> **Scope:** Client/server HTTP transport abstraction, RFC 9457 Problem Details error normalization, schema validation at trust boundaries, pagination, timeouts, retries, and idempotency keys.  
> **Companion:** [caching-data-fetching.md](./caching-data-fetching.md), [typescript.md](./typescript.md), [error-handling.md](./error-handling.md), [security-frontend.md](./security-frontend.md).

---

## 1. Architecture Overview

Components **never** call raw `fetch()` directly. All HTTP calls flow through a thin, typed layered pipeline:

```text
UI Component / Hook
  └── Feature Query / Mutation Hook  (TanStack Query v5)
        └── Feature API Client       (endpoint path, Zod response parse, key mapping)
              └── Core HTTP Client   (base URL, credentials, timeout, ProblemDetails, traceId)
```

- When an OpenAPI 3.1 contract exists, generate TypeScript types (`openapi-typescript`) from the spec as the single source of truth; layer Zod validation at runtime for critical/external trust boundaries.
- Keep endpoint URLs centralized per feature API module—never scatter raw string paths like `'/api/v1/users/' + id` across JSX files.

---

## 2. Core HTTP Client Contract

Every HTTP client wrapper **must** enforce:
1. **Explicit base URL validation** (`env.NEXT_PUBLIC_API_BASE_URL` or relative `/api/v1`). Never construct URLs via unchecked string concatenation from user input (`encodeURIComponent` for path segments; `URLSearchParams` for queries).
2. **Cookie credentials by default** (`credentials: 'same-origin'` or `'include'` strictly against allowlisted origins)—never attach JWTs read from `localStorage`.
3. **Request timeout** using `AbortSignal.timeout(timeoutMs)` combined with any caller `signal` via `AbortSignal.any(...)` (Node 20+ / modern browsers).
4. **Correlation / tracing headers** (`x-request-id` / W3C `traceparent` propagated by backend) and **idempotency keys** (`Idempotency-Key: crypto.randomUUID()`) on non-idempotent financial/order `POST` mutations.
5. **Strict status checking:** treat every `!res.ok` as an error and parse RFC 9457 Problem Details (`application/problem+json`).
6. **Runtime response validation:** accept a Zod schema and parse JSON before returning typed data.

```ts
// src/lib/http/api-error.ts
import { z } from 'zod';

export const ProblemDetailsSchema = z.object({
  type: z.string().optional(),
  title: z.string().default('Request failed'),
  status: z.number().int(),
  detail: z.string().optional(),
  code: z.string().optional(),
  traceId: z.string().optional(),
  fieldErrors: z.record(z.string(), z.array(z.string())).optional(),
});

export type ProblemDetails = z.infer<typeof ProblemDetailsSchema>;

export class ApiError extends Error {
  public readonly status: number;
  public readonly code: string;
  public readonly traceId: string | undefined;
  public readonly fieldErrors: Readonly<Record<string, readonly string[]>> | undefined;

  constructor(problem: ProblemDetails) {
    super(problem.detail ?? problem.title);
    this.name = 'ApiError';
    this.status = problem.status;
    this.code = problem.code ?? 'HTTP_ERROR';
    this.traceId = problem.traceId;
    this.fieldErrors = problem.fieldErrors;
  }

  public get isUnauthorized(): boolean {
    return this.status === 401;
  }

  public get isForbidden(): boolean {
    return this.status === 403;
  }

  public get isNotFound(): boolean {
    return this.status === 404;
  }

  public get isRateLimited(): boolean {
    return this.status === 429;
  }
}
```

```ts
// src/lib/http/client.ts
import type { z } from 'zod';
import { ApiError, ProblemDetailsSchema } from './api-error';

type RequestOptions<TSchema extends z.ZodTypeAny> = {
  readonly method?: 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE';
  readonly body?: unknown;
  readonly schema: TSchema;
  readonly headers?: Record<string, string>;
  readonly signal?: AbortSignal;
  readonly timeoutMs?: number;
  readonly idempotencyKey?: string;
};

const DEFAULT_TIMEOUT_MS = 15_000;

export async function apiRequest<TSchema extends z.ZodTypeAny>(
  path: string,
  options: RequestOptions<TSchema>,
): Promise<z.infer<TSchema>> {
  const {
    method = 'GET',
    body,
    schema,
    headers = {},
    signal,
    timeoutMs = DEFAULT_TIMEOUT_MS,
    idempotencyKey,
  } = options;

  const timeoutSignal = AbortSignal.timeout(timeoutMs);
  const combinedSignal = signal ? AbortSignal.any([signal, timeoutSignal]) : timeoutSignal;

  const requestHeaders = new Headers(headers);
  requestHeaders.set('Accept', 'application/json');
  if (body !== undefined) {
    requestHeaders.set('Content-Type', 'application/json');
  }
  if (idempotencyKey) {
    requestHeaders.set('Idempotency-Key', idempotencyKey);
  }

  const response = await fetch(path, {
    method,
    credentials: 'same-origin',
    headers: requestHeaders,
    body: body !== undefined ? JSON.stringify(body) : undefined,
    signal: combinedSignal,
  });

  if (!response.ok) {
    const raw: unknown = await response.json().catch(() => null);
    const parsed = ProblemDetailsSchema.safeParse(raw);
    if (parsed.success) {
      throw new ApiError(parsed.data);
    }
    throw new ApiError({
      title: 'Request failed',
      status: response.status,
      detail: response.status === 429 ? 'Too many requests. Please wait and retry.' : undefined,
    });
  }

  if (response.status === 204) {
    return schema.parse(undefined);
  }

  const json: unknown = await response.json();
  return schema.parse(json);
}
```

---

## 3. Contract Rules

### 3.1 Cursor Pagination (Large Lists)
Standardize paginated responses with explicit cursor envelopes and max-capped `limit`:

```ts
export const createCursorPageSchema = <T extends z.ZodTypeAny>(itemSchema: T) =>
  z.object({
    items: z.array(itemSchema),
    nextCursor: z.string().nullable(),
    hasMore: z.boolean(),
  });
```

### 3.2 Money & Dates on the Wire
- **Currency amounts:** integer minor units (`amountCents: number` / `amountMinor: string` for > `Number.MAX_SAFE_INTEGER`) + ISO 4217 `currency` code (`'USD'`, `'INR'`). Never parse or send floating-point amounts like `19.99`.
- **Timestamps:** ISO 8601 UTC strings (`2026-12-20T06:57:00Z`) parsed cleanly into display strings in the user's locale via `Intl.DateTimeFormat`. Never rely on ambiguous local date strings.

### 3.3 Idempotency Keys
For checkout, payment capture, invoice posting, refund, or transfer endpoints:
- Generate one UUID idempotency key per **user intent** (e.g., when the checkout form mounts or submit intent begins), **not** regenerated on every retry attempt.
- Disable submit controls while in flight to prevent accidental double clicks, while relying on the backend idempotency key as the true guarantee.

### 3.4 401 / 403 / 429 Handling
- **`401 Unauthorized`:** clear sensitive caches and redirect to login preserving a validated relative `returnTo` path (avoid infinite refresh loops—single-flight refresh if rotating session cookies).
- **`403 Forbidden`:** do **not** redirect to login; show an explicit insufficient-permissions state.
- **`429 Too Many Requests`:** honor `Retry-After` header with jittered exponential backoff (capped retries) and show calm user feedback.

---

## 4. File Upload & Download Flows
- Upload large files via **server-issued presigned URLs** directly to private object storage; validate MIME/size client-side for UX, knowing the server re-validates magic bytes and size authoritatively.
- Download private files via short-lived signed URLs or authenticated streaming endpoints with `Content-Disposition: attachment` and `X-Content-Type-Options: nosniff`.
- Revoke any created `URL.createObjectURL(blob)` references in cleanup to prevent memory leaks.

---

## 5. Anti-Patterns (Review Rejections)

- Calling raw `fetch()` inside React components without error checking, schema parsing, or timeout.
- Casting `(await res.json()) as Invoice[]` without runtime validation.
- Interpolating unencoded user input into URL paths (`/api/v1/items/${userInput}`) or constructing full URLs from untrusted query params (SSRF / open proxy).
- Sending `tenantId` or `userId` in request bodies as the authoritative scope (server must derive from session).
- Storing Bearer tokens in `localStorage` and attaching them via an Axios interceptor.
- Regenerating a brand-new `Idempotency-Key` on every network retry.
