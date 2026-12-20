# React Native: Error Handling, Resilience & Crash Reporting

> **Purpose:** End-to-end error classification, RFC 9457 Problem Details mapping, granular React Error Boundaries, global JS/native crash handlers, graceful degradation, and PII-safe observability.  
> **Companions:** [api.md](./api.md), [forms.md](./forms.md), [state-management.md](./state-management.md), [security.md](./security.md).

---

## 1. Error Taxonomy

Classify every failure into an explicit, typed boundary before surfacing it to UI or telemetry:

| Category | Example | User Action | Report to Sentry/Crashlytics? |
|---|---|---|---|
| **Validation (`400`/`422`)** | Invalid email, duplicate SKU | Inline field messages | No (expected user input) |
| **Auth / Authz (`401`/`403`)** | Expired session, missing RBAC role | Refresh or route to sign-in / permission denied | Only unexpected `403` anomalies |
| **Domain Conflict (`409`)** | Concurrent edit, insufficient stock | Explain state change + offer reload | Info breadcrumb |
| **Rate Limit (`429`)** | Throttled API call | Respect `Retry-After`, disable repeat tap | Warning metric |
| **Transient Infra (`5xx`, Timeout)** | Gateway timeout, pod restart | Non-blocking toast/banner + Retry CTA | Yes (grouped by route/status) |
| **Offline / Network (`status: 0`)** | Airplane mode, DNS drop | Offline indicator + queue/cached data | No (track connectivity rate metric) |
| **Unexpected Runtime / Render** | Null deref, JS exception, native crash | Scoped Error Boundary fallback + Reset | **Yes (P0/P1 alert)** |

---

## 2. Typed `ApiError` & RFC 9457 Schema

```ts
// src/shared/api/errors.ts
import { z } from 'zod';

export const FieldErrorSchema = z.object({
  field: z.string(),
  message: z.string(),
  code: z.string().optional(),
});

export const ProblemDetailsSchema = z.object({
  type: z.string().optional(),
  title: z.string(),
  status: z.number().int(),
  detail: z.string().optional(),
  instance: z.string().optional(),
  code: z.string().optional(),
  errors: z.array(FieldErrorSchema).optional(),
});

export type ApiErrorCode =
  | 'VALIDATION_ERROR'
  | 'UNAUTHORIZED'
  | 'FORBIDDEN'
  | 'NOT_FOUND'
  | 'CONFLICT'
  | 'RATE_LIMITED'
  | 'SERVER_ERROR'
  | 'NETWORK_UNAVAILABLE'
  | 'REQUEST_TIMEOUT'
  | 'REQUEST_CANCELLED'
  | 'UNKNOWN_ERROR'
  | (string & {});

export class ApiError extends Error {
  readonly status: number;
  readonly code: ApiErrorCode;
  readonly title: string;
  readonly detail?: string;
  readonly requestId?: string;
  readonly retryAfterSeconds?: number;
  readonly fieldErrors?: z.infer<typeof FieldErrorSchema>[];

  constructor(params: {
    status: number;
    code: ApiErrorCode;
    title: string;
    detail?: string;
    requestId?: string;
    retryAfterSeconds?: number;
    fieldErrors?: z.infer<typeof FieldErrorSchema>[];
    cause?: unknown;
  }) {
    super(params.detail ?? params.title, { cause: params.cause });
    this.name = 'ApiError';
    this.status = params.status;
    this.code = params.code;
    this.title = params.title;
    this.detail = params.detail;
    this.requestId = params.requestId;
    this.retryAfterSeconds = params.retryAfterSeconds;
    this.fieldErrors = params.fieldErrors;
  }

  get isRetryable(): boolean {
    return (
      this.code === 'NETWORK_UNAVAILABLE' ||
      this.code === 'REQUEST_TIMEOUT' ||
      this.status === 429 ||
      this.status >= 502
    );
  }
}

export function mapStatusToCode(status: number): ApiErrorCode {
  if (status === 400 || status === 422) return 'VALIDATION_ERROR';
  if (status === 401) return 'UNAUTHORIZED';
  if (status === 403) return 'FORBIDDEN';
  if (status === 404) return 'NOT_FOUND';
  if (status === 409) return 'CONFLICT';
  if (status === 429) return 'RATE_LIMITED';
  if (status >= 500) return 'SERVER_ERROR';
  return 'UNKNOWN_ERROR';
}
```

---

## 3. Tiered Error Boundaries

Never rely on a single root boundary that turns a broken chart widget into a full-screen whiteout.

1. **Root Boundary:** Wraps entire app; renders branded recovery UI with "Restart App" (`Updates.reloadAsync()` or `RNRestart.restart()`), safe diagnostic ID, and "Report Issue".
2. **Navigation / Screen Boundary:** Wraps each tab/stack screen; allows user to navigate back or switch tabs while keeping the crashed screen isolated. Reset automatically on route change (`resetKeys={[pathname]}`).
3. **Widget / Critical Subtree Boundary:** Wraps WebGL/Skia canvases, Maps, WebViews, and third-party ad/SDK views where native/JS faults should degrade silently to a compact placeholder.

```tsx
// src/shared/ui/ErrorBoundary.tsx
import React from 'react';
import { Pressable, Text, View } from 'react-native';
import { captureError } from '../observability/telemetry';

interface Props {
  children: React.ReactNode;
  scope: string;
  resetKey?: string | number;
  fallback?: (args: { error: Error; reset: () => void }) => React.ReactNode;
}

interface State {
  error: Error | null;
}

export class ErrorBoundary extends React.Component<Props, State> {
  state: State = { error: null };

  static getDerivedStateFromError(error: Error): State {
    return { error };
  }

  componentDidCatch(error: Error, info: React.ErrorInfo): void {
    captureError(error, {
      scope: this.props.scope,
      componentStack: info.componentStack ?? undefined,
    });
  }

  componentDidUpdate(prevProps: Props): void {
    if (this.state.error && prevProps.resetKey !== this.props.resetKey) {
      this.setState({ error: null });
    }
  }

  private reset = (): void => {
    this.setState({ error: null });
  };

  render(): React.ReactNode {
    if (!this.state.error) return this.props.children;
    if (this.props.fallback) {
      return this.props.fallback({ error: this.state.error, reset: this.reset });
    }
    return (
      <View accessibilityRole="alert" style={{ padding: 24, gap: 12 }}>
        <Text style={{ fontSize: 18, fontWeight: '600' }}>Something went wrong</Text>
        <Text>This section encountered an unexpected error. Try again or return later.</Text>
        <Pressable accessibilityRole="button" onPress={this.reset}>
          <Text>Try again</Text>
        </Pressable>
      </View>
    );
  }
}
```

---

## 4. Global Unhandled JS & Native Fault Capture

- **Hermes / JS unhandled rejections:** Enable `tracking` via Sentry React Native (`@sentry/react-native`) or install `ErrorUtils.setGlobalHandler` delegating to the previous handler after reporting.
- **Native crashes (Obj-C/Swift/Java/Kotlin/C++):** Sentry RN or Firebase Crashlytics captures Mach exceptions, POSIX signals (`SIGSEGV`, `SIGABRT`), Java uncaught exceptions, and Android ANRs.
- **No silent `catch {}`:** Every catch block must either rethrow, return a typed `Result`, recover explicitly with a breadcrumb, or map to a known domain error.
- **Anti-Loop Guard:** On corrupted persisted cache / SQLite / MMKV migration failure, catch once, wipe **only** the rebuildable cache store, emit a `cache_corrupt_reset` event, and continue booting. Never wipe user unsynced drafts silently.

---

## 5. PII-Safe Telemetry & Release Mapping

- Scrub `Authorization`, `Cookie`, `password`, `token`, `ssn`, `cardNumber`, and query tokens in `beforeSend` hooks before events leave the device.
- Never display raw stack traces, SQL errors, internal class names, or unparsed server payloads to end users; display localized copy plus a short copyable `requestId` support code.
- Attach `release` (`com.example.app@1.4.2+42`), `dist` (build number), `environment`, and `otaUpdateId` (EAS Update ID) so crashes pinpoint exact binary vs. OTA JS bundle regressions.
- Enforce **crash-free sessions >= 99.5%** and **ANR rate < 0.47%** (Google Play bad behavior threshold) as release promotion gates.
