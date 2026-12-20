# Frontend Error Handling Standards

> **Scope:** Error boundaries, error classification, typed recovery flows, RFC 9457 Problem Details UX, telemetry/redaction, and global error handling in React 19 / Next.js.  
> **Companion:** [api-layer.md](./api-layer.md), [loading-empty-states.md](./loading-empty-states.md), [forms.md](./forms.md), [security-frontend.md](./security-frontend.md).

---

## 1. Error Classification Matrix

Classify every failure into one of five tiers and handle it explicitly—never show a single vague "Something went wrong" for everything:

| Tier | Examples | Handling Layer | User Experience |
|---|---|---|---|
| **Field Validation** | Invalid email, missing required field | Form inline (`role="alert"`) | Highlight exact field, preserve input, focus first error |
| **Recoverable Domain / Request Error** | 409 conflict, 422 business rule, 429 rate limit, timeout | Mutation / query UI state | Specific actionable message + retry/refresh CTA |
| **Authorization / Missing Resource** | 403 forbidden, 404 not found | `notFound()` / dedicated Forbidden view | Clear message, zero internal details leaked, safe back link |
| **Session Expiry** | 401 unauthorized | Auth guard / interceptor | Clear caches, redirect to login with validated relative `returnTo` |
| **Unexpected Runtime / Render Crash** | Uncaught JS exception, corrupt payload, chunk load error | Route `error.tsx` / `global-error.tsx` / `ErrorBoundary` | Calm fallback with Retry + Support Reference (`traceId` / `digest`) |

---

## 2. Error Boundary Hierarchy (Next.js App Router)

1. **Root `app/global-error.tsx`:** catches errors thrown in the root `layout.tsx`. Must include `'use client'`, `<html>`, and `<body>`.
2. **Segment `app/<segment>/error.tsx`:** isolates failures to the active route segment while keeping navigation chrome (sidebar/topbar) usable. Must receive `{ error, reset }`.
3. **Widget `<ErrorBoundary>` (`react-error-boundary`):** wrap non-critical third-party widgets, charts, rich editors, and 3D WebGL canvases so a single failure never crashes the entire workspace.
4. **Never swallow `NEXT_REDIRECT` / `NEXT_NOT_FOUND`:** in Server Components/Actions, never wrap `redirect()` or `notFound()` inside a generic `try/catch` that swallows them.

```tsx
'use client';

import { useEffect } from 'react';
import { reportClientError } from '@/lib/observability/error-reporter';

export default function SegmentError({
  error,
  reset,
}: {
  readonly error: Error & { digest?: string };
  readonly reset: () => void;
}) {
  useEffect(() => {
    reportClientError(error, { boundary: 'segment', digest: error.digest });
  }, [error]);

  return (
    <section
      role="alert"
      className="mx-auto flex max-w-md flex-col items-center gap-4 py-16 text-center"
    >
      <h1 className="text-lg font-semibold text-foreground">Unable to load this view</h1>
      <p className="text-sm text-foreground-muted">
        An unexpected error occurred. Try again, or contact support if the problem persists.
      </p>
      {error.digest ? (
        <p className="font-mono text-xs text-foreground-muted">Reference: {error.digest}</p>
      ) : null}
      <button type="button" onClick={reset}>
        Try again
      </button>
    </section>
  );
}
```

---

## 3. Typed Normalization (Zero `catch (err: any)`)

Centralize `unknown → NormalizedError` translation so UI components never inspect raw exception shapes:

```ts
import { ApiError } from '@/lib/http/api-error';

export type NormalizedError = {
  readonly message: string;
  readonly code: string;
  readonly retryable: boolean;
  readonly traceId?: string;
};

export function normalizeError(error: unknown): NormalizedError {
  if (error instanceof ApiError) {
    return {
      message: error.status >= 500
        ? 'A server error occurred. Please try again shortly.'
        : error.message,
      code: error.code,
      retryable: error.status === 429 || error.status >= 500,
      ...(error.traceId ? { traceId: error.traceId } : {}),
    };
  }
  if (error instanceof DOMException && error.name === 'TimeoutError') {
    return { message: 'The request timed out. Please retry.', code: 'TIMEOUT', retryable: true };
  }
  if (error instanceof DOMException && error.name === 'AbortError') {
    return { message: 'Request cancelled.', code: 'ABORTED', retryable: false };
  }
  return {
    message: 'Something unexpected happened. Please try again.',
    code: 'UNKNOWN',
    retryable: true,
  };
}
```

---

## 4. Telemetry & PII Redaction Rules

- Attach correlation ID (`traceId` / Next.js `error.digest`), route template (not raw PII query values), release SHA, and component boundary name.
- **Redact before sending to Sentry / Datadog / logs:** `password`, `token`, `authorization`, `cookie`, `secret`, `apiKey`, `creditCard`, `ssn`, full request bodies of auth/billing forms, and raw email/phone unless explicitly approved.
- **Never render** stack traces, SQL errors, filesystem paths, env variable names, or raw server exception messages in production UI.
- Ignore expected `AbortError` cancellations from user navigation so error dashboards reflect real regressions.
- Handle stale **chunk-load errors** after deployments cleanly (bounded single reload guard via `sessionStorage` timestamp so it can never loop infinitely).

---

## 5. Anti-Patterns (Review Rejections)

- Empty `catch {}` or `catch (err) { console.log(err); }` swallowing failures silently.
- Catching an error inside `queryFn` and returning `null` / `[]`, disguising an outage as an "empty state."
- Showing raw `err.stack` or `err.message` from 500 responses directly to end users.
- Retrying non-retryable 400/401/403/404/422 errors blindly.
- Leaving `window.onunhandledrejection` unmonitored in production SPAs.
- Sending raw form inputs or auth headers into client error-reporting payloads.
