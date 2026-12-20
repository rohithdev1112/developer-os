# Context Loader: Next.js Full-Stack (App Router)

> **Purpose:** Compact, high-signal AI context loader for Next.js 15+ App Router SaaS, web apps, and marketing/landing projects.  
> **Deep blueprint:** [../stack/nextjs.md](../stack/nextjs.md) | **Rules:** [security.md](../rules/security.md), [typescript.md](../rules/typescript.md), [nextjs.md](../rules/nextjs.md), [react.md](../rules/react.md), [tailwind.md](../rules/tailwind.md), [database.md](../rules/database.md).

---

## Active Invariants (Always Enforce)

- **RSC by default:** Add `"use client"` strictly at small interactive leaves. Add `import "server-only";` to DB/DAL/secret modules.
- **Zero trust in Middleware alone:** Re-verify session, RBAC permission, and `tenantId` inside **every** Server Component data fetch, DAL function, Server Action, and Route Handler.
- **Server Actions = public POST endpoints:** Authenticate → authorize → Zod `.strict()` validate → rate limit sensitive actions → return safe typed DTO → `revalidatePath`/`revalidateTag`.
- **No secret leakage:** Only non-secret public config uses `NEXT_PUBLIC_*`. Never pass ORM entities or secrets into Client Component props.
- **Database:** PostgreSQL default, parameterized queries, explicit column selection, `tenant_id` scoping + RLS where supported, minor-unit integers/`NUMERIC` for money.
- **UI & Performance:** Semantic Tailwind tokens + `cva`, `next/image` (explicit dimensions/`sizes`), `next/font`, `<Suspense>` streaming, `loading.tsx`/`error.tsx`/`not-found.tsx`, `prefers-reduced-motion`, WCAG 2.2 AA, Core Web Vitals (`LCP <= 2.5s`, `INP <= 200ms`, `CLS <= 0.1`).
- **Headers & Caching:** Explicit `CSP`, `HSTS`, `nosniff`, `Referrer-Policy`; never cache tenant-private responses across users (`no-store` or explicit tenant key).

---

## Pre-Finish Verification

```bash
pnpm exec tsc --noEmit
pnpm lint
pnpm test
pnpm build
```
Verify unauthenticated & cross-tenant calls to Server Actions and Route Handlers fail cleanly and client bundles contain zero server secrets.
