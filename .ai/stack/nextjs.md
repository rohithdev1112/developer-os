# Stack Blueprint: Next.js Full-Stack (App Router)

> **Purpose:** End-to-end production architecture for multi-tenant SaaS, CRM/ERP/Billing web apps, and SEO-optimized sites built with Next.js 15+, React 19, TypeScript, Tailwind v4, and PostgreSQL.  
> **Quick loader:** [../contexts/nextjs.md](../contexts/nextjs.md).

---

## 1. Reference Structure

```text
src/
├── app/
│   ├── (marketing)/              # Public SEO/static/ISR routes (landing, pricing, docs)
│   ├── (auth)/                   # Sign-in, sign-up, MFA, password reset (noindex)
│   ├── (app)/                    # Authenticated workspace (layout checks session + tenant)
│   │   ├── layout.tsx
│   │   ├── loading.tsx
│   │   ├── error.tsx
│   │   └── billing/
│   │       ├── page.tsx          # Server Component (calls DAL / use case)
│   │       └── _components/      # Small "use client" interactive leaves
│   ├── api/
│   │   ├── health/route.ts
│   │   ├── webhooks/[provider]/route.ts  # Raw body HMAC verification
│   │   └── v1/[...]/route.ts     # Public/mobile REST API (RFC 9457)
│   ├── global-error.tsx
│   ├── not-found.tsx
│   ├── robots.ts
│   └── sitemap.ts
├── modules/<domain>/             # Clean Architecture slice (domain/app/infra/actions/schemas)
├── lib/
│   ├── env.ts                    # Server/client validated env
│   ├── auth/                     # session.ts ("server-only"), rbac.ts, password.ts
│   ├── db/                       # pool.ts ("server-only"), tenant-tx.ts (SET LOCAL RLS)
│   └── logger.ts                 # Pino JSON + redaction
└── components/ui/                # Owned accessible primitives (Radix + Tailwind + cva)
```

---

## 2. Data Access Layer (DAL) Pattern (`MUST`)

Centralize every database read/write behind `import "server-only";` DAL/use-case functions:
- Require explicit `ActorContext` (`{ tenantId, userId, permissions }`).
- Run inside tenant-scoped transaction (`SET LOCAL app.tenant_id = $1`) when PostgreSQL RLS is enabled.
- Return narrow, serializable DTOs — never expose `passwordHash`, raw ORM models, or internal tokens to RSC props.

---

## 3. Rendering & Security Matrix

| Concern | Production Standard |
|---|---|
| Rendering | Static/ISR for marketing; dynamic + `<Suspense>` streaming for tenant dashboards |
| Mutations | Server Actions (internal UI) or `/api/v1/*` Route Handlers (external/mobile/webhooks) |
| Security Headers | Nonce CSP, HSTS, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `frame-ancestors 'none'` |
| Caching | Explicit `revalidateTag` for public content; `no-store` or tenant-keyed cache for private data |
| Assets | `next/image` (allowlisted `remotePatterns`, explicit sizes) + `next/font` self-hosted |
| Background Jobs | Offload heavy emails, PDFs, exports, and webhooks to BullMQ/Inngest/Trigger queue worker |
| Deployment | `output: "standalone"` multi-stage non-root Docker (or Vercel) with separate DB migration step |

---

## 4. Operational Readiness Checklist
- [ ] Zero server secrets inside `NEXT_PUBLIC_*` or client bundle chunks.
- [ ] Migrations run as a dedicated pre-deploy step (never inside app boot on N replicas simultaneously).
- [ ] Auth + cross-tenant tests cover **every** Server Action and Route Handler.
- [ ] OpenTelemetry + Sentry source maps uploaded securely (not served publicly in prod).
