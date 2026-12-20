# Rule: Next.js Standards (App Router)

> **Scope:** Next.js 15+ App Router applications (`app/` directory, RSC, Server Actions, Route Handlers, Proxy/Middleware).  
> **Companion:** [../frontend/nextjs-standards.md](../frontend/nextjs-standards.md), [react.md](./react.md), [security.md](./security.md).

---

## 1. Server vs Client Component Boundary

- **Default to Server Components (RSC).** Add `"use client"` strictly at the smallest interactive leaf needing state, effects, browser APIs, or event handlers.
- **Never pass secrets, ORM instances, or full user records into Client Components.** Serialize explicit DTO view models across the RSC boundary.
- **Mark server-only modules** with `import "server-only";` at line 1 (DB clients, secret readers, payment SDKs, DAL functions) so accidental client imports fail at build time.
- **Environment variables:** Only public non-secret configuration may use `NEXT_PUBLIC_*`. Validate all server env vars at startup with `@t3-oss/env-nextjs` or Zod.

---

## 2. Authentication, Authorization & Middleware Rules (`MUST`)

- **Do NOT rely on Middleware/Proxy alone for auth.** Treat Middleware as optimistic UX routing only (e.g., redirect unauthenticated requests). Re-verify session + permissions + tenant scope inside **every** Server Component data fetch, Data Access Layer (DAL) function, Server Action, and Route Handler.
- **Treat Server Actions as public HTTP POST endpoints.** Anyone can invoke an action ID directly with arbitrary arguments:
  1. Authenticate the session server-side.
  2. Authorize RBAC + tenant scope + object ownership.
  3. Validate all inputs with Zod (ignore extra fields via `.strict()`).
  4. Apply rate limiting for expensive/sensitive actions.
  5. Return structured typed results (never leak raw stack traces or DB errors).

```ts
"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { requireSession } from "@/lib/auth/session";
import { invoiceService } from "@/modules/billing/invoice-service";

const VoidInvoiceSchema = z.object({
  invoiceId: z.string().uuid(),
  reason: z.string().trim().min(5).max(500),
}).strict();

export async function voidInvoiceAction(rawInput: unknown) {
  const session = await requireSession();
  const parsed = VoidInvoiceSchema.safeParse(rawInput);
  if (!parsed.success) {
    return { ok: false as const, error: "Invalid request payload" };
  }

  const result = await invoiceService.void({
    tenantId: session.tenantId,
    actorId: session.userId,
    permissions: session.permissions,
    invoiceId: parsed.data.invoiceId,
    reason: parsed.data.reason,
  });

  if (!result.ok) {
    return result;
  }

  revalidatePath("/billing/invoices");
  return { ok: true as const, data: result.value };
}
```

---

## 3. Caching, Rendering & Performance

| Data Category | Strategy |
|---|---|
| Tenant-private / authenticated data | Never cache across users. Explicit tenant/user key or dynamic (`no-store`) |
| Marketing / landing pages | Static / ISR with explicit revalidation tags |
| Public catalog / docs | Cache with `revalidateTag` on mutation |
| Slow dashboard widgets | Stream independently with `<Suspense fallback={<Skeleton />}>` |

- **Eliminate waterfalls:** Start independent fetches in parallel (`Promise.all([a, b])`).
- **Assets & fonts:** Use `next/image` with explicit `width`/`height` or `fill` + `sizes` (prevents CLS) and `next/font` for self-hosted zero-layout-shift fonts.
- **Route files:** Provide `loading.tsx`, `error.tsx`, and `not-found.tsx` for every major route group.
- **External images:** Explicitly allowlist trusted hosts in `images.remotePatterns`; never allow `*`.
- **Metadata & SEO:** Export `generateMetadata` per route for canonical URLs, OpenGraph, Twitter cards, and `robots` directives (`noindex` on authenticated app routes).

---

## 4. Security & Route Handler Hardening

- Route Handlers (`route.ts`) returning JSON follow [api.md](./api.md) (RFC 9457 errors, pagination caps, CORS allowlist, `Cache-Control: no-store` on private responses).
- Configure strict security headers (`CSP`, `HSTS`, `X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`) in `next.config.*` or response middleware.
- Verify raw body (`await req.text()`) for webhook signature verification before parsing JSON.

---

## 5. Verification Gate
- `next typegen` + `tsc --noEmit` + `eslint` + `next build` succeed with zero errors.
- Bundle inspection confirms no server secrets/SDKs entered client chunks.
- Auth tests verify unauthenticated and cross-tenant calls to Server Actions and Route Handlers fail cleanly.
