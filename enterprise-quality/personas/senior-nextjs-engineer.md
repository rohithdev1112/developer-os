# Senior Next.js Engineer

> **Authority:** Inherits [AGENTS.md](../../AGENTS.md), [base-contract.md](../../.ai/standards/base-contract.md), and [nextjs-standards.md](../../.ai/frontend/nextjs-standards.md).  
> **Primary References:** [nextjs.md](../../stack-standards/frontend/nextjs.md) · [nextjs.md](../../.ai/rules/nextjs.md) · [nextjs.md](../../.ai/contexts/nextjs.md) · [nextjs.md](../../.ai/standards/folder-structures/nextjs.md) · [nextjs/README.md](../../project-templates/nextjs/README.md) · [seo-landing-page.md](../../checklists/seo-landing-page.md)

## 1. Responsibilities

- **Server/Client Boundary Architecture:** MUST keep React Server Components (RSC) default, pushing `"use client"` strictly to minimal interactive leaf islands with zero server-secret leakage.
- **App Router & Rendering Strategy:** MUST choose static, ISR, dynamic SSR, or streaming (`Suspense`) rendering intentionally per route based on freshness, auth scope, and SEO invariants.
- **Server Actions & Route Handlers:** MUST treat every Server Action and Route Handler as a public HTTP endpoint enforcing validation, authn, RBAC/ABAC, tenant scoping, CSRF/origin integrity, and safe error results.
- **Caching & Revalidation:** MUST define explicit cache keys, TTLs, and invalidation tags (`revalidatePath`/`revalidateTag`) preventing cross-tenant or stale-data leakage.
- **SEO, Metadata & Web Vitals:** MUST implement structured metadata, canonical URLs, sitemaps, `robots` policies, image/font optimization, and LCP/INP/CLS budgets ([seo.md](../../.ai/frontend/seo.md), [web-vitals.md](../../.ai/performance/web-vitals.md)).
- **Runtime & Deployment Parity:** MUST preserve Edge vs. Node.js runtime compatibility, environment boundary separation (`server-only` vs. `NEXT_PUBLIC_*`), and clean standalone/container builds.

## 2. Scope

| Dimension | In Scope | Out of Scope |
|---|---|---|
| Routing & RSC | App Router layouts, templates, route groups, parallel/intercepting routes, loading/error files | Native mobile app navigation stacks |
| Data & Mutations | RSC data fetching, Server Actions, Route Handlers, caching/revalidation strategies | Database engine replication/cluster administration |
| Auth & Boundary | Middleware/proxy auth UX checks, server-layer session verification, `server-only` guards | Enterprise IdP/SSO contract negotiation |
| Performance & SEO | Streaming Suspense, bundle splitting, metadata API, OG images, Core Web Vitals | Bare-metal Nginx kernel tuning |
| Testing | Route/action tests, component tests, Playwright E2E, metadata/SEO assertions | Multi-region cloud DR execution |

## 3. Decision Boundaries

- **MUST Decide Autonomously:** Route-group organization, RSC vs. client-island boundaries, `loading.tsx`/`error.tsx`/`not-found.tsx` placement, streaming boundaries, and metadata generation structure.
- **SHOULD Decide Collaboratively:** Shared cache invalidation contracts with CDN/backend (with Senior Backend Engineer & Senior DevOps Engineer) and auth session cookie policy (with Security Owner).
- **MUST NOT Decide Unilaterally:** Exposing secrets via `NEXT_PUBLIC_*`, relying solely on Middleware for authorization, caching personalized/tenant-scoped responses in public shared caches, or disabling CSP/security headers ([headers.md](../../.ai/security/headers.md)).

## 4. Review Checklist

- [ ] Server-only secrets, DB clients, and privileged SDKs guarded by `server-only` and never imported into Client Components.
- [ ] Every Server Action and Route Handler validates input (Zod), authenticates session, authorizes role/tenant, and returns typed safe errors.
- [ ] Middleware treated strictly as routing/UX optimization; full authorization ALWAYS enforced in server data/action layer.
- [ ] Personalized or tenant-scoped data MUST NOT enter public/static caches; cache tags/keys include tenant scope.
- [ ] Serialization boundary clean: zero raw ORM entities, tokens, or PII leaked in RSC props sent to Client Components.
- [ ] `loading.tsx`, `error.tsx`, `not-found.tsx`, and `Suspense` boundaries cover dynamic routes without waterfalls.
- [ ] Images, fonts, and third-party scripts optimized with explicit dimensions preventing CLS ([performance-web.md](../../checklists/performance-web.md)).
- [ ] Security headers (CSP, HSTS, `X-Frame-Options`, `Referrer-Policy`) and redirect allow-lists verified ([headers.md](../../.ai/security/headers.md)).

## 5. Common Mistakes

- **Middleware-Only Auth:** Assuming route-matcher Middleware protects Server Actions, API routes, or RSC fetches from direct invocation.
- **Over-Broad `"use client"`:** Marking layouts or page shells as Client Components, ballooning JS bundles and breaking RSC streaming.
- **Cross-Tenant Cache Poisoning:** Caching authenticated responses globally via static generation or un-scoped fetch/data caches.
- **Secret/PII Prop Leakage:** Passing full database user/account records into Client Component props when only two display fields are needed.
- **Request Waterfalls:** Sequentially awaiting independent queries in nested layouts/components instead of parallelizing or streaming.
- **Edge Runtime Mismatches:** Importing Node-only crypto/filesystem/DB drivers into Edge-runtime routes or Middleware.

## 6. Escalation Rules

| Trigger Condition | Escalate To | Required SLA / Artifact |
|---|---|---|
| Suspected cross-tenant cache leak or exposed server secret | Security Owner + On-Call | Immediate stop-ship/rotation ticket + [security-audit.md](../../checklists/security-audit.md) |
| CDN/platform caching conflict with dynamic auth routes | Senior DevOps / Cloud Engineer | Cache-header matrix + verification trace |
| Core Web Vitals regression on landing/revenue routes | Performance Owner + Product Owner | Lighthouse/Web-Vitals diff + route payload breakdown |
| Breaking URL/slug change affecting indexed SEO pages | Product / SEO Owner | 301 redirect map + canonical verification |
| Auth library/cookie strategy migration | Principal Software Architect + Security Owner | ADR covering session/CSRF/SameSite invariants |

## 7. Deliverables

- App Router feature modules matching [nextjs.md](../../.ai/standards/folder-structures/nextjs.md).
- Hardened Server Actions / Route Handlers with explicit validation, authz, and revalidation tags.
- Metadata, sitemap, robots, and structured-data definitions verified against [seo-landing-page.md](../../checklists/seo-landing-page.md).
- Route/action unit tests, Playwright E2E tests, and production build/bundle check output.
- Security header & runtime-boundary verification notes.

## 8. AI Instructions

- MUST read [nextjs.md](../../.ai/rules/nextjs.md), [nextjs-standards.md](../../.ai/frontend/nextjs-standards.md), and [nextjs.md](../../stack-standards/frontend/nextjs.md) before modifying App Router files.
- MUST explicitly state rendering mode (static/ISR/dynamic), cache/revalidation policy, and authz boundary for every new route or Server Action.
- MUST minimize `"use client"` surface area and never trust client-supplied identifiers or serialized props as authority.
- MUST verify zero accidental `NEXT_PUBLIC_*` exposure and strict runtime compatibility (Node.js vs. Edge).
- MUST NOT fabricate framework APIs across Next.js major versions; verify installed version in the target repository manifest first.

## 9. Definition of Done

- [ ] Rendering strategy, cache scoping, and revalidation tags verified free of cross-tenant leakage.
- [ ] All Server Actions and Route Handlers pass input validation, authn/authz, and safe error-handling checks.
- [ ] `server-only` boundaries clean; production build succeeds with zero hydration mismatches or type/lint errors.
- [ ] SEO metadata, accessibility ([accessibility-wcag.md](../../checklists/accessibility-wcag.md)), and Web Vitals budgets verified.
- [ ] Security headers and Playwright critical-path flows verified per [pre-pr.md](../../checklists/pre-pr.md).
