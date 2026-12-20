# Project Blueprint: Multi-Tenant Next.js SaaS (App Router)

> **Stack:** Next.js 15+ (App Router), React 19, TypeScript strict, Tailwind CSS, PostgreSQL 16/17 (+ RLS), Redis  
> **Architecture:** Modular monolith with clear `server/` domain boundaries and thin RSC/Route Handlers

---

## 1. Repository Layout

```text
<project-name>/
├── src/
│   ├── app/
│   │   ├── (marketing)/          # Public SSG/ISR pages, SEO metadata, Open Graph
│   │   ├── (auth)/               # Sign-in, sign-up, MFA, password reset
│   │   ├── (app)/                # Authenticated tenant dashboard (noindex)
│   │   │   └── [orgSlug]/
│   │   └── api/
│   │       ├── v1/               # Versioned REST endpoints (OpenAPI + RFC 9457)
│   │       └── webhooks/         # Raw-body HMAC-verified webhook receivers
│   ├── middleware.ts             # Per-request CSP nonce + security headers
│   ├── features/<domain>/        # UI slices, forms, tables, TanStack Query hooks
│   ├── server/
│   │   ├── auth/                 # Session verification, RBAC/ABAC, tenant resolver
│   │   ├── db/                   # Pool, RLS transaction helper, migrations
│   │   ├── modules/<domain>/     # service, repository, DTOs, domain errors
│   │   ├── env.ts                # Fail-fast Zod env schema
│   │   └── logger.ts             # Structured JSON logger with redaction
│   └── components/ui/            # Accessible design-system primitives (WCAG 2.2 AA)
├── db/migrations/                # Expand-contract SQL + RLS policies
└── tests/                        # Vitest unit/integration + Playwright E2E
```

---

## 2. Multi-Tenant & Security Architecture

- **Tenant Resolution:** Derive active tenant from verified session membership (verify user actually belongs to `[orgSlug]` on every request — never trust client `orgId`).
- **Database Isolation:** Pair every repository query with `tenant_id` AND PostgreSQL `FORCE ROW LEVEL SECURITY` (`templates/database/rls-policy-template.sql`).
- **Server Actions:** Treat every `'use server'` function as a public HTTP POST endpoint — validate inputs with Zod, verify session + permission, never leak internal fields in returned props.
- **Billing / Subscriptions:** Verify Stripe/PSP webhook signatures over raw request body, store processed `event_id` idempotently, reconcile via double-entry ledger (`templates/database/double-entry-ledger-template.sql`).

---

## 3. Core SaaS Features Baseline

- Organizations, invitations (hashed expiring tokens), RBAC (`owner`, `admin`, `member`, `viewer`).
- Audit log table recording privileged mutations (`actorId`, `tenantId`, `action`, `requestId`, redacted diff).
- Email verification, MFA/passkey support, rate-limited auth flows, account deletion/export workflow.
- OpenTelemetry traces, Sentry error tracking (PII scrubbed), separate `/api/healthz` & `/api/readyz` routes.

---

## 4. Release Gate Checklist

- [ ] Cross-tenant Playwright + DB RLS isolation tests pass in CI.
- [ ] Nonce CSP enforced with zero `unsafe-eval`.
- [ ] Core Web Vitals green on marketing pages (`LCP < 2.5s`, `CLS < 0.1`, `INP < 200ms`).
- [ ] Reversible migrations tested against staging snapshot before deploy.
