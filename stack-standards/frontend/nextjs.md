# Next.js Standard (App Router 15+)

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [Standards Index](../../.ai/standards/README.md).  
> **Canonical Module 3 References:** [nextjs-standards.md](../../.ai/frontend/nextjs-standards.md), [caching-data-fetching.md](../../.ai/frontend/caching-data-fetching.md), [folder-structure.md](../../.ai/frontend/folder-structure.md), [seo.md](../../.ai/frontend/seo.md), [rules/nextjs.md](../../.ai/rules/nextjs.md), [security/headers.md](../../.ai/security/headers.md).  
> **Scope:** Operational execution blueprint for Next.js 15+ App Router covering RSC boundaries, routing, Data Access Layer (DAL), Server Actions, Route Handlers, middleware, streaming, and runtime hardening.

---

## 1. Folder Structure

```text
src/
├── app/
│   ├── (marketing)/              # Public routes (SEO, static/ISR)
│   │   ├── layout.tsx
│   │   └── page.tsx
│   ├── (auth)/                   # Sign-in, MFA, recovery routes
│   │   └── layout.tsx
│   ├── (app)/                    # Authenticated multi-tenant workspace
│   │   ├── layout.tsx            # Shell only — never sole auth gate
│   │   ├── loading.tsx
│   │   ├── error.tsx             # 'use client' segment error boundary
│   │   └── <resource>/
│   │       ├── page.tsx          # Thin RSC composition shell
│   │       ├── [id]/page.tsx
│   │       └── _components/      # Route-only non-reused UI
│   ├── api/
│   │   ├── v1/                   # Versioned external/mobile REST handlers
│   │   └── webhooks/             # Signature-verified webhooks
│   ├── global-error.tsx          # Root error boundary (renders html/body)
│   ├── not-found.tsx
│   ├── robots.ts
│   ├── sitemap.ts
│   └── layout.tsx                # Root html, fonts, theme, providers
├── features/<domain>/server/     # 'server-only' DAL + Server Actions
├── server/
│   ├── auth/                     # Session verification, RBAC/ABAC guards
│   ├── db/                       # Connection pool & transactions
│   └── config/                   # Server-only validated config
├── env.ts                        # Boot-time Zod env validation
└── middleware.ts                 # Lean Edge nonce, headers, locale, redirects
```

- `app/` routes `MUST` remain thin composition shells; domain logic, DB queries, and mutations `MUST` reside in `src/features/<domain>/server/` or `src/server/dal/`.
- `route.ts` and `page.tsx` `MUST NOT` coexist in the same route segment.
- Private route folders (`_components/`, `_lib/`) `MUST` contain only non-reused segment code.
- `public/` `MUST` hold only unauthenticated, publicly cacheable static assets — never private tenant files or exports.

## 2. Naming Convention

| Artifact | Convention | Example |
|---|---|---|
| Route group | `(<name>)` in `kebab-case` | `(marketing)`, `(app)` |
| Dynamic segment | `[<entityId>]` in `camelCase` | `[invoiceId]`, `[tenantSlug]` |
| Special App Router files | Lowercase Next.js reserved names | `page.tsx`, `layout.tsx`, `loading.tsx`, `error.tsx`, `route.ts` |
| Private colocated folder | `_<name>/` | `_components/`, `_lib/` |
| Server DAL module | `<entity>.dal.ts` (imports `server-only`) | `invoice.dal.ts` |
| Server Action module | `<entity>.actions.ts` (`'use server'`) | `invoice.actions.ts` |
| Action function | `<verb><Entity>Action` | `renameProjectAction` |
| Cache tag | `tenant:<tenantId>:<resource>[:<id>]` | `tenant:org_1:invoices` |
| API route path | `/api/v1/<plural-noun>` | `/api/v1/invoices` |

- Public client-safe environment variables `MUST` use `NEXT_PUBLIC_` prefix strictly for non-sensitive values.
- See [standards/naming.md](../../.ai/standards/naming.md) for cross-stack naming invariants.

## 3. Architecture

- **Server-first default:** All components `MUST` default to Server Components (RSC). `'use client'` `MUST` be pushed down to the smallest interactive leaf nodes; `page.tsx` and `layout.tsx` `MUST NOT` declare `'use client'` unless strictly unavoidable and documented.
- **Composition across boundary:** Server Components `SHOULD` be passed into Client Components via `children` or slot props rather than converting the whole subtree to client.
- **Server-only enforcement:** Every DAL module, DB client, crypto helper, auth utility, and server-env module `MUST` import `server-only` at line 1.
- **Async dynamic APIs (Next.js 15+):** `params`, `searchParams`, `cookies()`, and `headers()` `MUST` be awaited and all untrusted route/query inputs `MUST` be validated with Zod before use.
- **DTO serialization:** RSCs `MUST` serialize only explicit, minimal DTOs across the Client Component boundary — never raw ORM entities, tokens, password hashes, or internal fields.
- **DAL centralization:** All server reads and mutations `MUST` flow through a DAL that verifies session, enforces RBAC/ABAC, and scopes every query by `tenantId`. Per-request session verification `SHOULD` be wrapped in React `cache()` for request deduplication.
- **Server Actions vs Route Handlers:** Same-app UI mutations `SHOULD` use Server Actions; external APIs, mobile clients, webhooks, streaming SSE, binary downloads, custom HTTP status codes, and public cacheable `GET` endpoints `MUST` use versioned Route Handlers (`/api/v1/...`).
- **Control flow exceptions:** `redirect()` and `notFound()` `MUST` be called outside `try/catch` blocks (or rethrown explicitly) because Next.js implements them via internal thrown errors.
- **No self-loopback fetch:** Server Components `MUST NOT` call `fetch('/api/...')` to invoke their own app backend; call the DAL directly.
- **Explicit caching semantics:** Cache intent (`no-store`, `revalidate`, or `'use cache'` + `cacheTag`/`cacheLife`) `MUST` be explicitly declared per [caching-data-fetching.md](../../.ai/frontend/caching-data-fetching.md). Never rely on implicit defaults.
- **Runtime selection:** Auth, crypto, ORM, and financial routes `MUST` default to the Node.js runtime unless Edge compatibility is verified.
- **Typed config & Docker:** `next.config.ts` `MUST` set `poweredByHeader: false`, strict `images.remotePatterns` allowlists (no wildcard `*`), and `output: 'standalone'` for containerized deployments.

## 4. Security Rules

- **Defense-in-depth authorization:** `middleware.ts` and `layout.tsx` `MUST NOT` serve as the sole authorization boundary (`layout.tsx` does not re-run on soft navigation). Every DAL call, Server Component data read, Server Action, and Route Handler `MUST` independently verify authentication, authorization, and tenant scope per [security/multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md).
- **Public Server Action posture:** Every exported `'use server'` function compiles to a reachable HTTP `POST` endpoint and `MUST`: (1) authenticate and authorize first, (2) validate all arguments with Zod, (3) derive `userId`/`tenantId`/`role`/prices strictly from session and authoritative DB records (never hidden inputs), and (4) return typed discriminated results without stack traces or internal errors.
- **Route Handler hardening:** External endpoints `MUST` enforce Content-Type checks, body size limits, rate limiting, explicit HTTP method exports, RFC 9457 Problem Details on `4xx`/`5xx`, and explicit `Cache-Control` headers (`private, no-store` for authenticated/PII responses).
- **Webhook verification:** Webhook Route Handlers `MUST` verify raw-body HMAC signature and timestamp window before parsing JSON per [security/webhook-security.md](../../.ai/security/webhook-security.md).
- **Security headers & CSP:** `middleware.ts` `MUST` attach per-request nonce-based CSP, `Strict-Transport-Security`, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `Permissions-Policy`, and `frame-ancestors 'none'` per [security/headers.md](../../.ai/security/headers.md) and [security-frontend.md](../../.ai/frontend/security-frontend.md).
- **Tenant-scoped caching:** Shared server caches `MUST NOT` store user- or tenant-specific data without `tenantId` (and `userId` where private) in the cache key/tag. Routes reading `cookies()`/`headers()` `MUST NOT` leak into unkeyed global caches.
- **Environment secrets:** All env vars `MUST` be validated at boot via Zod (`src/env.ts`). Secrets `MUST NOT` carry the `NEXT_PUBLIC_` prefix or be read via ad-hoc `process.env` calls inside UI components.
- **Middleware restrictions:** `middleware.ts` `MUST` remain lean and stateless (CSP nonce, headers, locale, coarse UX redirect) with explicit `config.matcher` excluding static assets — zero DB queries or heavy Node dependencies.
- **Build safety gates:** `typescript.ignoreBuildErrors`, `eslint.ignoreDuringBuilds`, and `images.unoptimized` `MUST NOT` be enabled in production builds.

## 5. Performance Rules

- **Eliminate waterfalls:** Independent RSC data fetches `MUST` execute concurrently (`Promise.all` or independent sibling async Server Components) — never sequentially awaited.
- **Streaming & Suspense:** Slow independent regions `MUST` be wrapped in granular `<Suspense>` boundaries so root HTML and LCP content stream immediately.
- **Revalidation granularity:** Mutations `MUST` invalidate targeted `revalidateTag()` entries *after* transaction commit rather than calling broad `revalidatePath('/', 'layout')`.
- **Bundle & import hygiene:** Heavy browser-only modules (charts, editors, 3D canvases) `MUST` load via `next/dynamic` (with `ssr: false` only when genuinely browser-dependent). Large icon/utility packages `SHOULD` be configured in `experimental.optimizePackageImports`.
- **Metadata & font optimization:** Fonts `MUST` load through `next/font`; images `MUST` use `next/image` with explicit dimensions/`sizes` and `priority` on the single LCP hero image. Per-request lookups shared by `generateMetadata` and `page.tsx` `MUST` be deduplicated with React `cache()`.
- **HTTP caching tiers:** Public semi-static responses `SHOULD` set `s-maxage` + `stale-while-revalidate`; content-hashed static assets `MUST` remain `immutable`.

## 6. Testing Rules

Follow [frontend/testing.md](../../.ai/frontend/testing.md) and [standards/testing-standards.md](../../.ai/standards/testing-standards.md):

| Layer | Tooling | Mandatory Coverage |
|---|---|---|
| DAL & Server Actions | Vitest (integration) | Unauthenticated (401), forbidden role (403), cross-tenant IDOR attempt, Zod validation failure, happy path |
| Route Handlers | Vitest | Method restrictions, invalid Content-Type, RFC 9457 error shape, `Cache-Control` headers, webhook HMAC rejection |
| Security Headers & Middleware | Playwright / HTTP probe | CSP nonce rotation, HSTS, `nosniff`, matcher excludes static assets |
| Full App Router Flows | Playwright + axe-core | SSR hydration zero errors, streaming fallback resolution, login/logout cache clearing, 404/error boundaries |

- Tests `MUST` verify that `redirect()` and `notFound()` behavior triggers correctly and unauthorized requests never leak sensitive payload fields.
- Production builds (`next build`) `MUST` run cleanly in CI with zero suppressed TS/ESLint build errors.

## 7. Code Review Checklist

- [ ] `'use client'` pushed strictly to interactive leaf components; no unnecessary client `page.tsx`/`layout.tsx`.
- [ ] All server-only modules import `server-only`; zero raw ORM entities or secrets cross the RSC boundary.
- [ ] `params`, `searchParams`, `cookies()`, and `headers()` awaited and validated with Zod.
- [ ] Every DAL call, Server Action, and Route Handler enforces auth, RBAC/ABAC, and `tenantId` scope independently.
- [ ] Server Actions return typed discriminated results with no raw stack traces; `revalidateTag` runs post-commit.
- [ ] `redirect()` and `notFound()` placed outside `try/catch` blocks.
- [ ] Independent server reads parallelized; slow panels isolated inside `<Suspense>`.
- [ ] Cache tags include `tenantId`; authenticated Route Handlers send `Cache-Control: private, no-store`.
- [ ] `middleware.ts` has no DB calls and excludes static assets via `config.matcher`.
- [ ] `next.config.ts` uses strict `images.remotePatterns`, `poweredByHeader: false`, and zero `ignoreBuildErrors`.

## 8. Common Mistakes

| Mistake | Impact | Required Fix |
|---|---|---|
| Authorizing only in `layout.tsx` or `middleware.ts` | Bypassed on soft nav or direct action POST | Re-verify session, RBAC, and tenant scope in every DAL/action/route |
| Passing full DB user/invoice object to Client Component | Leaks PII/secrets in HTML & RSC payload | Map to explicit minimal DTO before returning to Client |
| Trusting hidden fields (`tenantId`, `price`) in Server Actions | Privilege escalation / price tampering | Derive identity from session; recompute totals server-side |
| Calling `fetch('/api/...')` from RSC | Extra network hop, broken cookie/auth forwarding | Call DAL function directly |
| Calling `redirect()` inside `try/catch` | Catch block swallows redirect control flow | Move `redirect()` outside `try/catch` or rethrow |
| Broad `revalidatePath('/', 'layout')` after minor write | Purges entire app cache, spikes DB load | Use targeted `revalidateTag('tenant:<id>:<resource>')` |
| Enabling `ignoreBuildErrors: true` | Ships broken types & runtime crashes to prod | Fix type errors and keep CI build strict |
| Putting secrets in `NEXT_PUBLIC_*` | Bundled publicly to every browser | Keep secrets server-only in validated `src/env.ts` |

## 9. AI Instructions

1. **Inspect Next.js version & config first:** Read `package.json`, `next.config.*`, and [nextjs-standards.md](../../.ai/frontend/nextjs-standards.md) before modifying routes, caching, or middleware.
2. **Treat every Server Action as public HTTP POST:** Never generate a `'use server'` function without explicit session check, authorization check, tenant scoping, Zod input validation, and typed result envelope.
3. **Preserve RSC boundaries:** `MUST NOT` add `'use client'` to a parent layout or page merely to support one button, input, or modal — extract the leaf client component.
4. **Enforce DAL & DTO separation:** Always place DB/service reads in `server-only` modules returning explicit DTOs.
5. **Validate build & security headers:** Run lint, `tsc --noEmit`, unit/integration tests, and `next build` when altering routing, actions, config, or middleware.
6. **Never weaken security configs:** Never add wildcard image hosts, `'unsafe-eval'` CSP, or `ignoreBuildErrors` to bypass failures.

## 10. Production Checklist

- [ ] `next build` succeeds with strict TypeScript and ESLint gates enabled.
- [ ] All env vars validated at startup via `src/env.ts`; zero secret keys prefixed with `NEXT_PUBLIC_`.
- [ ] Security headers (nonce CSP, HSTS, `nosniff`, `Referrer-Policy`, `Permissions-Policy`, `frame-ancestors`) verified on live HTML responses.
- [ ] Every Route Handler and Server Action audited for auth, RBAC, tenant isolation, rate limits, and Zod validation.
- [ ] Webhook routes verify raw-body HMAC signature and reject stale timestamps.
- [ ] Authenticated responses verified to return `Cache-Control: private, no-store`.
- [ ] `global-error.tsx`, segment `error.tsx`, `not-found.tsx`, `robots.ts`, and `sitemap.ts` present and tested.
- [ ] Public source maps disabled or uploaded privately to error tracker and stripped from static output.
- [ ] Core Web Vitals (LCP, INP, CLS, TTFB) and bundle budgets verified against [frontend/performance.md](../../.ai/frontend/performance.md).
- [ ] `output: 'standalone'` verified inside production Docker image with non-root runtime user.
