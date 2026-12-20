# Folder Structure Blueprint: Next.js (App Router, Full-Stack Enterprise)

> **Scope:** Next.js 15+ App Router TypeScript architecture separating thin routing (`src/app/`), feature modules (`src/features/`), server-only domain/data layers (`src/server/`), and shared UI primitives (`src/components/ui/`).

---

## 1. Canonical Directory Tree

```text
nextjs-app/
├── src/
│   ├── app/                                  # THIN routing, layouts, metadata, RSC composition ONLY
│   │   ├── (marketing)/                      # Public SSG/ISR routes
│   │   │   ├── layout.tsx
│   │   │   └── page.tsx
│   │   ├── (auth)/                           # Login, signup, MFA, SSO callback
│   │   │   └── login/page.tsx
│   │   ├── (app)/                            # Authenticated multi-tenant workspace
│   │   │   ├── layout.tsx                    # Session check + tenant shell
│   │   │   ├── loading.tsx
│   │   │   ├── error.tsx                     # Client Error Boundary
│   │   │   └── invoices/
│   │   │       ├── page.tsx                  # Server Component fetching initial view
│   │   │       └── [invoiceId]/page.tsx
│   │   ├── api/
│   │   │   ├── v1/invoices/route.ts          # External REST / mobile / webhook handlers
│   │   │   ├── webhooks/stripe/route.ts      # Raw body HMAC verification handler
│   │   │   └── health/route.ts               # Liveness/readiness probe
│   │   ├── global-error.tsx
│   │   ├── not-found.tsx
│   │   └── layout.tsx                        # Root font, theme, metadata
│   ├── features/                             # Feature-first UI + actions + query hooks
│   │   └── invoices/
│   │       ├── components/                   # Client & Server UI (keep 'use client' at leaves!)
│   │       │   ├── invoice-list.tsx          # Server Component
│   │       │   └── issue-invoice-button.tsx  # 'use client' leaf component
│   │       ├── actions/                      # Server Actions ('use server') — THIN auth+Zod wrappers
│   │       │   └── issue-invoice.action.ts
│   │       ├── schemas/                      # Shared Zod validation schemas
│   │       │   └── invoice.schema.ts
│   │       └── index.ts
│   ├── server/                               # STRICTLY `import 'server-only'` modules
│   │   ├── config/env.ts                     # Validated server env (NO NEXT_PUBLIC secrets!)
│   │   ├── auth/session.ts                   # Verified session + ActorContext resolver
│   │   ├── db/                               # Drizzle/Prisma client, RLS helper, migrations
│   │   └── modules/
│   │       └── invoicing/                    # Clean Architecture (domain/application/infra)
│   ├── components/
│   │   └── ui/                               # Reusable accessible design system primitives
│   ├── lib/                                  # Pure isomorphism-safe helpers (cn, money format)
│   └── middleware.ts                         # Edge-safe lightweight redirects/security headers ONLY
├── public/                                   # Static immutable assets (never private tenant files!)
├── tests/
│   ├── unit/
│   ├── integration/
│   └── e2e/                                  # Playwright critical journeys
├── next.config.ts                            # CSP headers, images domains, strict typedRoutes
└── package.json
```

---

## 2. Critical Next.js Security & Boundary Rules

| Rule | Rationale |
|---|---|
| **`import 'server-only';` at top of every file in `src/server/`** | Guarantees build-time failure if a Client Component accidentally imports DB/secrets. |
| **Server Actions are public HTTP POST endpoints** | **Always** authenticate, authorize, check tenant scope, and validate inputs with Zod inside every `'use server'` action — never rely on UI hiding or `middleware.ts` alone! |
| **Never rely solely on `middleware.ts` for authz** | Middleware handles fast cookie-presence redirects & CSP headers; actual session verification & RBAC live in Data Access Layer (`src/server/auth/session.ts`) / Use Cases. |
| **Data Access Layer (DAL) + DTO projection** | Never pass raw ORM rows directly to Client Components (leaks password hashes, internal flags, PII in RSC flight payload). Map explicitly to view DTOs. |
| **Keep `'use client'` at leaf nodes** | Push interactivity down to small client components; keep layouts, tables, and data fetching in Server Components to minimize shipped JS. |
| **No secrets in `NEXT_PUBLIC_*`** | Anything prefixed `NEXT_PUBLIC_` is embedded verbatim in public browser bundles. |
| **Explicit cache tags / `no-store`** | Private tenant data must never leak into shared static/ISR caches (`connection()` / `cache: 'no-store'` or tenant-scoped `revalidateTag`). |

---

## 3. Verification Checklist

- [ ] Every file in `src/server/**` starts with `import 'server-only';`.
- [ ] Every Server Action and Route Handler validates input (Zod), authenticates session, checks RBAC + tenant scope, and returns RFC 9457 / typed action result.
- [ ] `src/app/**/page.tsx` files stay thin (< 80 lines), delegating UI to `src/features/` and data/mutations to `src/server/modules/`.
- [ ] `loading.tsx`, `error.tsx`, empty states, and `not-found.tsx` exist for core workspace segments.
- [ ] Security headers (`Content-Security-Policy`, `X-Frame-Options`, `Referrer-Policy`, `X-Content-Type-Options`) configured cleanly in `next.config.ts` / middleware.
