# React Native: API Client & Networking Architecture

> **Purpose:** Production HTTP/GraphQL client architecture, interceptors, token refresh serialization, idempotency, retry policy, caching, and TLS hardening for React Native (Expo SDK 52+ & Bare CLI).  
> **Companions:** [auth.md](./auth.md), [error-handling.md](./error-handling.md), [security.md](./security.md), [state-management.md](./state-management.md), [advanced/offline.md](./advanced/offline.md).

---

## 1. Non-Negotiable Principles

- **Zero raw `fetch` in screens or components.** Route all network I/O through typed feature API modules backed by a single configured HTTP client in `src/shared/api/`.
- **Single source of truth for contracts.** Generate TypeScript request/response types from OpenAPI 3.1 (`openapi-typescript`) or GraphQL Codegen; validate untrusted runtime boundaries with Zod where drift or third-party endpoints exist.
- **No implicit retries on non-idempotent mutations.** Only retry `GET`, `HEAD`, `OPTIONS`, or `POST`/`PUT`/`PATCH` requests carrying a client-generated `Idempotency-Key` (UUID v4/v7) honored by the server.
- **Deterministic cancellation.** Every screen-scoped query accepts an `AbortSignal` and cancels on unmount or parameter supersession.
- **Strict transport security.** HTTPS/TLS 1.2+ only (no ATS exceptions, no `usesCleartextTraffic` in release builds). Enforce certificate pinning for high-assurance fintech/ERP/health clients (see [security.md](./security.md)).

---

## 2. Layered Client Architecture

```text
UI Screen / Hook (TanStack Query)
  └── Feature API Module (features/<domain>/api/<domain>.api.ts)
        └── Shared HTTP Client (shared/api/httpClient.ts)
              ├── Base URL & versioning (/api/v1)
              ├── Request headers (Authorization, X-Request-ID, X-Tenant-ID*, Accept-Language, X-App-Version)
              ├── Single-flight OAuth/JWT refresh mutex
              ├── Timeout via AbortController (default 15s, upload 60s)
              ├── RFC 9457 Problem Details parser -> typed ApiError
              └── Telemetry hook (duration, status, traceId — zero PII/tokens)
```

> `*` `X-Tenant-ID` is strictly a workspace-selector hint for multi-workspace users; the server **must** authorize membership from the verified session/token.

---

## 3. Production HTTP Client (Fetch + AbortController)

Prefer native `fetch` (bundled with Hermes/React Native) wrapped cleanly over heavy third-party adapters when bundle size and Fetch standard compliance matter.

```ts
// src/shared/api/httpClient.ts
import { z } from 'zod';
import { ApiError, ProblemDetailsSchema, mapStatusToCode } from './errors';
import { getAccessToken, refreshSessionSingleFlight, clearSessionAndNotify } from '../auth/session';
import { createRequestId } from '../observability/requestId';
import { env } from '../config/env';

export interface RequestOptions<TResponse> {
  method?: 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE';
  body?: unknown;
  query?: Record<string, string | number | boolean | undefined>;
  headers?: Record<string, string>;
  timeoutMs?: number;
  signal?: AbortSignal;
  idempotencyKey?: string;
  skipAuth?: boolean;
  schema?: z.ZodType<TResponse>;
  _isRetryAfterRefresh?: boolean;
}

function buildUrl(path: string, query?: RequestOptions<unknown>['query']): string {
  const url = new URL(path.replace(/^\//, ''), `${env.API_BASE_URL.replace(/\/$/, '')}/`);
  if (query) {
    for (const [key, value] of Object.entries(query)) {
      if (value !== undefined) url.searchParams.set(key, String(value));
    }
  }
  return url.toString();
}

export async function apiRequest<TResponse>(
  path: string,
  options: RequestOptions<TResponse> = {},
): Promise<TResponse> {
  const {
    method = 'GET',
    body,
    query,
    headers = {},
    timeoutMs = 15_000,
    signal,
    idempotencyKey,
    skipAuth = false,
    schema,
    _isRetryAfterRefresh = false,
  } = options;

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort('TIMEOUT'), timeoutMs);
  const onExternalAbort = () => controller.abort(signal?.reason ?? 'CANCELLED');
  signal?.addEventListener('abort', onExternalAbort, { once: true });

  const requestId = createRequestId();
  const requestHeaders = new Headers({
    Accept: 'application/json',
    'X-Request-ID': requestId,
    'X-App-Version': env.APP_VERSION,
    ...headers,
  });

  if (body !== undefined && !(body instanceof FormData)) {
    requestHeaders.set('Content-Type', 'application/json');
  }
  if (idempotencyKey) {
    requestHeaders.set('Idempotency-Key', idempotencyKey);
  }
  if (!skipAuth) {
    const token = await getAccessToken();
    if (token) requestHeaders.set('Authorization', `Bearer ${token}`);
  }

  try {
    const response = await fetch(buildUrl(path, query), {
      method,
      headers: requestHeaders,
      body: body === undefined ? undefined : body instanceof FormData ? body : JSON.stringify(body),
      signal: controller.signal,
    });

    if (response.status === 401 && !skipAuth && !_isRetryAfterRefresh) {
      const refreshed = await refreshSessionSingleFlight();
      if (refreshed) {
        return apiRequest<TResponse>(path, { ...options, _isRetryAfterRefresh: true });
      }
      await clearSessionAndNotify('session_expired');
    }

    if (!response.ok) {
      const raw: unknown = await response.json().catch(() => null);
      const parsed = ProblemDetailsSchema.safeParse(raw);
      throw new ApiError({
        status: response.status,
        code: parsed.success && parsed.data.code ? parsed.data.code : mapStatusToCode(response.status),
        title: parsed.success ? parsed.data.title : response.statusText || 'Request failed',
        detail: parsed.success ? parsed.data.detail : undefined,
        requestId: response.headers.get('X-Request-ID') ?? requestId,
        retryAfterSeconds: parseRetryAfter(response.headers.get('Retry-After')),
        fieldErrors: parsed.success ? parsed.data.errors : undefined,
      });
    }

    if (response.status === 204) {
      return undefined as TResponse;
    }

    const payload: unknown = await response.json();
    return schema ? schema.parse(payload) : (payload as TResponse);
  } catch (err) {
    if (err instanceof ApiError) throw err;
    if (controller.signal.aborted) {
      const reason = controller.signal.reason;
      throw new ApiError({
        status: 0,
        code: reason === 'TIMEOUT' ? 'REQUEST_TIMEOUT' : 'REQUEST_CANCELLED',
        title: reason === 'TIMEOUT' ? 'Request timed out' : 'Request cancelled',
        requestId,
      });
    }
    throw new ApiError({
      status: 0,
      code: 'NETWORK_UNAVAILABLE',
      title: 'Unable to reach server',
      requestId,
      cause: err,
    });
  } finally {
    clearTimeout(timeout);
    signal?.removeEventListener('abort', onExternalAbort);
  }
}

function parseRetryAfter(header: string | null): number | undefined {
  if (!header) return undefined;
  const seconds = Number(header);
  return Number.isFinite(seconds) && seconds >= 0 ? seconds : undefined;
}
```

---

## 4. Retry, Backoff & Circuit Discipline

| Condition | Retry? | Policy |
|---|---|---|
| `GET` + network failure / `502` / `503` / `504` | Yes | Exponential backoff with full jitter: `min(cap, base * 2^attempt) * random()`, max 3 attempts |
| `429 Too Many Requests` | Yes | Respect `Retry-After` header up to 30s; cap attempts at 2 |
| `POST` / `PATCH` with `Idempotency-Key` + transient 5xx / timeout | Yes | Same key on every retry; never regenerate mid-retry |
| `POST` without `Idempotency-Key` | **No** | Surface recoverable error; prompt explicit user retry |
| `400`, `401` (post-refresh), `403`, `404`, `409`, `422` | **No** | Deterministic client/domain error |
| `REQUEST_CANCELLED` | **No** | Silent ignore in query layer |

---

## 5. Pagination, Caching & Uploads

- **Cursor Pagination:** Use opaque cursor tokens (`?cursor=<token>&limit=25`) mapped to TanStack Query `useInfiniteQuery`. Bound `limit <= 100`.
- **Conditional Requests:** Send `If-None-Match` / `ETag` for large slowly changing reference data (catalogs, feature configs) to receive `304 Not Modified` and conserve mobile cellular bandwidth.
- **Multipart / Direct-to-Object-Storage Uploads:** For images/video/PDFs > 2 MB, request a short-lived pre-signed S3/GCS URL from the backend, upload directly via `expo-file-system` `uploadAsync` (background-capable, zero JS heap bloat), then call a confirmation endpoint. Never base64-encode large binaries into JSON payloads.
- **App Lifecycle Awareness:** Pause non-critical polling on `AppState !== 'active'`; wire TanStack Query `focusManager` to `AppState` and `onlineManager` to `@react-native-community/netinfo`.

---

## 6. Security & Observability Checklist

- [ ] No bearer tokens, refresh tokens, API secrets, or PII logged in network interceptors or crash breadcrumbs.
- [ ] Debug network loggers (Flipper/Reactotron/DevTools) compiled out in release builds (`__DEV__` guard).
- [ ] `API_BASE_URL` validated at startup via Zod (`https://` enforced outside `__DEV__`).
- [ ] No client-side secret API keys (Stripe secret, S3 keys, admin keys) bundled into JS or `app.config.ts` `extra`.
- [ ] Response size guards and JSON parse error handling prevent crash loops from captive portals returning HTML.
- [ ] All requests carry `X-Request-ID` echoed in backend structured logs for end-to-end tracing.
