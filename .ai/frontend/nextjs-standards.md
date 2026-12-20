# Next.js App Router Standards

> **Scope:** Production engineering rules for Next.js (15+ App Router) covering Server/Client boundaries, RSC, Server Actions, Route Handlers, middleware, streaming, rendering modes, and runtime hardening.  
> **Companion:** [react-standards.md](./react-standards.md), [caching-data-fetching.md](./caching-data-fetching.md), [security-frontend.md](./security-frontend.md), [seo.md](./seo.md), [folder-structure.md](./folder-structure.md).

---

## 1. Server vs. Client Component Boundary

**Default to Server Components (RSC).** Add `'use client'` only when a module requires browser-only APIs, event handlers, React state/effects/transitions, or Client-only libraries.

| Requirement | Component Type |
|---|---|
| Direct DB / internal service / secret access | Server Component |
| Heavy parsing, Markdown/MDX, syntax highlighting, date formatting | Server Component |
| Data fetching for initial render & SEO | Server Component |
| `useState`, `useReducer`, `useEffect`, `useRef` (DOM), `useOptimistic` | Client Component |
| `onClick`, `onChange`, keyboard handlers, drag-and-drop | Client Component |
| `window`, `document`, `matchMedia`, `IntersectionObserver` | Client Component |

### Boundary Rules
1. **Push `'use client'` down to leaf nodes.** Never mark `layout.tsx` or `page.tsx` with `'use client'`.
2. **Compose Server inside Client via `children` or slot props.** A Client Component cannot `import` a Server Component directly, but it can render one passed as JSX prop.
3. **Never pass secrets, ORM entities, or full user rows across the RSC → Client boundary.** Every prop serialized into a Client Component is visible in the HTML/RSC flight payload. Pass minimal, explicit DTOs.
4. **Enforce server-only modules with `import 'server-only'`.** Add it at the top of DAL (Data Access Layer), auth helpers, crypto utilities, and env modules that read secrets.

```ts
// src/server/dal/invoices.ts
import 'server-only';
```

---

## 2. Routing, Layouts & Special Files

- Use **route groups** `(marketing)`, `(app)`, `(auth)` to separate layouts, auth guards, and visual shells without affecting URLs.
- Use **colocated private folders** (`_components/`, `_lib/`) inside route segments only for route-specific files; move reused modules into `src/features/<domain>/`.
- Treat `params` and `searchParams` as **Promises** (Next.js 15+ async dynamic APIs): always `await params` and `await searchParams`, then validate both with Zod before use.
- **Keep `layout.tsx` fast and non-blocking.** Layouts do **not** re-render on soft navigation between sibling routes—never perform per-request authorization checks solely in `layout.tsx`. Enforce authorization inside **every** DAL function, Server Component data read, Server Action, and Route Handler (defense-in-depth).

| Special File | Purpose |
|---|---|
| `layout.tsx` | Shared persistent chrome, providers, metadata defaults |
| `template.tsx` | Re-mounted per navigation (use rarely, e.g., route-enter resets) |
| `loading.tsx` | Route-segment `<Suspense>` fallback |
| `error.tsx` | Client Error Boundary for the segment (always has `'use client'`) |
| `global-error.tsx` | Root layout error boundary (must render `<html>` and `<body>`) |
| `not-found.tsx` | Explicit 404 UI triggered by `notFound()` |
| `route.ts` | HTTP endpoint handler (never co-exist with `page.tsx` in same segment) |

---

## 3. Data Access Layer (DAL) & Authorization

Centralize all server-side reads and mutations in `src/server/dal/` (or `src/features/<domain>/server/`):
- Every DAL function verifies the session (`verifySession()`), checks RBAC/ABAC permissions, and scopes queries by `tenantId` before touching storage.
- Return **explicitly shaped DTOs** (pick allowed columns); never return raw database rows.
- Wrap `verifySession()` in React `cache()` so multiple RSCs in the same request share one verification without duplicate DB lookups.
- Consider enabling `experimental.taint` (when stable/adopted) to prevent accidental serialization of sensitive tokens/fields into Client Components.

---

## 4. Server Actions vs. Route Handlers

| Criterion | Server Action (`'use server'`) | Route Handler (`app/api/.../route.ts`) |
|---|---|---|
| Same-app UI mutations (forms, toggles) | **Preferred** | Acceptable if shared with external API |
| External clients / mobile apps / webhooks | **Forbidden** | **Required** |
| Streaming SSE / binary file downloads / custom HTTP codes | **Forbidden** | **Required** |
| Public cacheable `GET` JSON | **Forbidden** (Actions are POST-only) | **Required** |
| File uploads > body limit | Avoid; use presigned object-storage URLs | Streaming or presigned URL issuance |

### Server Action Security Rules (Zero Exceptions)
Server Actions compile to **publicly reachable HTTP `POST` endpoints**. Treat every exported Server Action as an untrusted public API:
1. **Authenticate & authorize first** inside every action body (never rely on the calling page having checked auth).
2. **Validate every argument with Zod**—TypeScript types vanish at runtime.
3. **Never trust hidden form fields** or arguments for `userId`, `tenantId`, `role`, `price`, or `status`. Derive identity from session and recompute authoritative totals server-side.
4. **Never return secrets or stack traces.** Return a typed discriminated result (`{ ok: true, data } | { ok: false, error: { code, message, fieldErrors } }`).
5. **Revalidate deliberately** (`revalidateTag` / `revalidatePath`) *after* the DB transaction commits.
6. **Call `redirect()` outside `try/catch`** (Next.js implements `redirect()` and `notFound()` by throwing internal control-flow exceptions).

```ts
'use server';

import { revalidateTag } from 'next/cache';
import { z } from 'zod';
import { requireSession } from '@/server/auth/session';
import { updateProjectName } from '@/server/dal/projects';

const RenameSchema = z.object({
  projectId: z.string().uuid(),
  name: z.string().trim().min(2).max(120),
});

export type ActionResult<T> =
  | { readonly ok: true; readonly data: T }
  | {
      readonly ok: false;
      readonly error: {
        readonly code: 'UNAUTHENTICATED' | 'FORBIDDEN' | 'VALIDATION' | 'NOT_FOUND' | 'INTERNAL';
        readonly message: string;
        readonly fieldErrors?: Record<string, string[]>;
      };
    };

export async function renameProjectAction(input: unknown): Promise<ActionResult<{ id: string }>> {
  const session = await requireSession();
  if (!session) {
    return { ok: false, error: { code: 'UNAUTHENTICATED', message: 'Authentication required.' } };
  }

  const parsed = RenameSchema.safeParse(input);
  if (!parsed.success) {
    return {
      ok: false,
      error: {
        code: 'VALIDATION',
        message: 'Invalid project details.',
        fieldErrors: parsed.error.flatten().fieldErrors,
      },
    };
  }

  const updated = await updateProjectName({
    tenantId: session.tenantId,
    actorId: session.userId,
    projectId: parsed.data.projectId,
    name: parsed.data.name,
  });

  if (!updated) {
    return { ok: false, error: { code: 'NOT_FOUND', message: 'Project not found.' } };
  }

  revalidateTag(`tenant:${session.tenantId}:projects`);
  return { ok: true, data: { id: updated.id } };
}
```

### Route Handler Standards
- Version external APIs under `/api/v1/...`.
- Enforce Content-Type validation, body size caps, rate limiting, and explicit `Cache-Control` headers.
- Return RFC 9457 Problem Details (`application/problem+json`) on all `4xx`/`5xx` responses with a correlation `traceId`.
- Verify raw-body HMAC + timestamp window on webhook endpoints before parsing JSON.
- Explicitly export only required HTTP methods (`GET`, `POST`, `PATCH`, `DELETE`).

---

## 5. Middleware (`middleware.ts`)

- Middleware runs on every matched request (typically Edge runtime)—keep it **lean, stateless, and fast**.
- Permitted uses: CSP nonce generation, security headers, locale negotiation, lightweight redirects, coarse optimistic cookie-presence redirect for UX.
- **Forbidden uses:** full DB queries, heavy Node-only dependencies, relying on middleware as the sole authorization boundary (always re-verify inside DAL/actions/handlers).
- Explicitly define `config.matcher` to exclude static assets (`_next/static`, `_next/image`, `favicon.ico`, public images).

---

## 6. Streaming, Suspense & Bundle Discipline

- Stream slow independent data regions with granular `<Suspense fallback={<Skeleton />}>` boundaries so shell HTML and primary content flush immediately (low TTFB and LCP).
- Initiate independent server fetches concurrently (`Promise.all` or separate async Server Components)—never chain unrelated `await` calls sequentially.
- Use `next/dynamic` (`{ ssr: false }` only for genuinely browser-only heavy modules like charts/editors/3D canvases) to keep initial client JS minimal.
- Never import barrel files from huge icon/UI/utility libraries if tree-shaking is impaired; configure `experimental.optimizePackageImports` for packages like `lucide-react` and `date-fns`.

---

## 7. Runtime Configuration & Headers

- Configure `next.config.ts` with strict TypeScript config, `images.remotePatterns` allowlist (never wildcard `*`), `poweredByHeader: false`, and strict security headers (`Strict-Transport-Security`, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `Permissions-Policy`, `frame-ancestors`).
- Validate server and public env vars at boot via a Zod schema (`src/env.ts`). Never expose secrets via `NEXT_PUBLIC_*`.
- Set `output: 'standalone'` when packaging Next.js inside multi-stage Docker images.
- Check `NODE_RUNTIME` vs `edge` explicitly: default to Node.js runtime for auth, crypto, ORM, and financial routes unless Edge execution is proven compatible and beneficial.

---

## 8. Anti-Patterns (Review Rejections)

- Placing `'use client'` on `page.tsx`, `layout.tsx`, or feature containers unnecessarily.
- Relying on `middleware.ts` or `layout.tsx` alone for authentication/authorization.
- Calling `fetch('/api/...')` from a Server Component to hit your own app instead of calling the DAL directly.
- Calling `redirect()` inside a `try/catch` block without rethrowing Next.js redirect errors.
- Leaving `images: { unoptimized: true }` or `typescript: { ignoreBuildErrors: true }` or `eslint: { ignoreDuringBuilds: true }` enabled in production.
- Dynamic `next/config` secrets or reading `process.env` arbitrarily throughout UI components.
