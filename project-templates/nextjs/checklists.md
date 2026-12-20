# Next.js Operational Checklists

> **Template ID:** `nextjs` · **Companion:** [blueprint.md](./blueprint.md) · [README.md](./README.md)  
> **Master Checklists:** [checklists/README.md](../../checklists/README.md) · [owasp-asvs.md](../../checklists/owasp-asvs.md) · [frontend-ui.md](../../checklists/frontend-ui.md) · [performance-web.md](../../checklists/performance-web.md)

Complete every applicable item before milestone gates and production launch. Mark `N/A` explicitly with rationale where a control does not apply.

---

## 1. Dependency Checklist

Aligned with [dependency-standards.md](../../.ai/standards/dependency-standards.md) and [supply-chain.md](../../.ai/security/supply-chain.md):

- [ ] Node.js `>= 22.0.0` LTS and pnpm `>= 9.0.0` pinned in `package.json` (`engines` / `packageManager`) and `.node-version`.
- [ ] `pnpm-lock.yaml` committed; CI installs exclusively with `pnpm install --frozen-lockfile`.
- [ ] `server-only` installed and enforced on every file inside `src/server/**`.
- [ ] Unused, deprecated, or heavy browser-side packages removed (verify client bundle impact before adding dependencies).
- [ ] Production dependency licenses reviewed against organization policy.
- [ ] Automated dependency PRs configured (Renovate / Dependabot) with review gates.
- [ ] `pnpm audit --prod --audit-level=high` passes (or documented waiver with ticket and expiry).
- [ ] External AI skills referenced strictly via [registry.json](../../.ai/skills/registry.json) — zero copied external skill repos.

---

## 2. Security Checklist

Aligned with [owasp-top10.md](../../.ai/security/owasp-top10.md), [headers.md](../../.ai/security/headers.md), [xss.md](../../.ai/security/xss.md), [csrf.md](../../.ai/security/csrf.md), and [security-audit.md](../../checklists/security-audit.md):

- [ ] Every file in `src/server/**` starts with `import 'server-only';`.
- [ ] Every Server Action (`'use server'`) and Route Handler independently verifies session, RBAC/ABAC, ownership, and tenant scope (never trusting `middleware.ts` or client UI alone).
- [ ] All Server Action, Route Handler, query string, header, and webhook inputs validated with strict Zod schemas.
- [ ] Raw ORM models never cross the RSC-to-Client boundary; explicit DTO projection strips internal fields, hashes, and unneeded PII.
- [ ] Zero secrets prefixed with `NEXT_PUBLIC_`; built `.next/static` artifacts verified free of server credentials.
- [ ] Private tenant routes and fetches never leak into shared ISR/static caches (`no-store` / dynamic / tenant-prefixed cache tags).
- [ ] Security headers configured via `next.config.ts` / `middleware.ts`: strict nonce-based CSP, HSTS, `X-Frame-Options`, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `Permissions-Policy`.
- [ ] Cookies configured with `HttpOnly`, `Secure`, `SameSite=Lax/Strict`; CSRF origin checks enforced for mutations.
- [ ] Parameterized SQL / ORM queries only; zero interpolated raw SQL.
- [ ] Webhook handlers verify raw-body HMAC signatures with timing-safe comparison and timestamp replay protection.
- [ ] `public/` contains zero private tenant files, exports, or secrets.
- [ ] Zero unescaped `dangerouslySetInnerHTML`, `innerHTML`, `eval`, or shell calls; image domains strictly allowlisted in `next.config.ts`.
- [ ] Structured server logs redact tokens, cookies, passwords, and PII; error boundaries never expose stack traces to clients.
- [ ] Secret scan (`gitleaks` / `check-secrets.ps1`) and SAST pass cleanly.

---

## 3. Performance Checklist

Aligned with [web-vitals.md](../../.ai/performance/web-vitals.md), [react-rendering.md](../../.ai/performance/react-rendering.md), [caching-strategies.md](../../.ai/performance/caching-strategies.md), and [performance-web.md](../../checklists/performance-web.md):

- [ ] `'use client'` pushed down to small leaf components; layouts, lists, and data fetching stay in Server Components.
- [ ] Core Web Vitals targets met in staging/synthetic checks (`LCP <= 2.5s`, `INP <= 200ms`, `CLS <= 0.1`).
- [ ] Heavy client libraries (charts, rich editors, PDF viewers, 3D) dynamically imported with loading fallbacks.
- [ ] Images use `next/image` with explicit dimensions, `priority` on hero LCP image only, and modern formats (`avif`/`webp`).
- [ ] Fonts loaded via `next/font` with zero layout shift; third-party scripts deferred cleanly.
- [ ] Parallel server data fetching (`Promise.all` / Streaming Suspense) eliminates request waterfalls.
- [ ] DB queries parameterized, paginated (cursor preferred), indexed on `tenant_id` + predicates, and verified with `EXPLAIN ANALYZE`.
- [ ] Animations use GPU-composited properties (`transform`/`opacity`) and honor `prefers-reduced-motion`.
- [ ] Route-level bundle size budgets tracked in CI so regressions fail fast.

---

## 4. Testing Checklist

Aligned with [testing-standards.md](../../.ai/standards/testing-standards.md), [unit-integration.md](../../.ai/testing/unit-integration.md), [e2e-playwright.md](../../.ai/testing/e2e-playwright.md), and [accessibility-wcag.md](../../checklists/accessibility-wcag.md):

- [ ] Unit tests cover pure domain rules, Zod schemas, DTO mappers, and currency/date helpers.
- [ ] Integration tests run DAL queries, Server Actions, and Route Handlers against a real PostgreSQL container (Testcontainers/Docker).
- [ ] Authorization and multi-tenant isolation tests verify Tenant A / unauthorized roles receive 403/404 against Tenant B resources.
- [ ] Cache-isolation test confirms private tenant data is never served across sessions or tenants.
- [ ] Component tests cover loading, empty, error, and success states, keyboard navigation, and accessible names/roles.
- [ ] Playwright E2E suite covers auth, core workspace workflows, forms, and checkout/billing critical paths against production build.
- [ ] Automated accessibility check (axe) passes with zero critical/serious WCAG 2.2 AA violations.
- [ ] Every resolved bug includes a regression test.

---

## 5. Deployment Checklist

Aligned with [deployment-standards.md](../../.ai/standards/deployment-standards.md), [docker-standards.md](../../.ai/standards/docker-standards.md), [security-hardening.md](../../docker/security-hardening.md), and [pre-release.md](../../checklists/pre-release.md):

- [ ] `output: 'standalone'` enabled and multi-stage [nextjs.Dockerfile](../../docker/nextjs.Dockerfile) runs as non-root user.
- [ ] `.dockerignore` excludes `.env*`, `.git`, `node_modules`, `.next`, and tests ([dockerignore.node](../../docker/dockerignore.node)).
- [ ] Production PostgreSQL uses TLS, least-privilege app role, connection pooling, automated backups, and tested PITR restore drill.
- [ ] Database migrations follow expand-contract (reversible, zero destructive drops in a single deploy) and run before or cleanly alongside rollout.
- [ ] `/api/health` liveness/readiness probes wired to orchestrator with graceful shutdown.
- [ ] Production env vars injected from vault/platform secret store (zero secrets baked into image build layers).
- [ ] CDN/edge caching rules respect `Cache-Control` and `Vary` headers; private responses send `private, no-store`.
- [ ] CI/CD runs lint, typecheck, tests, E2E, security scan, image scan, staging deploy, smoke tests, and gated production rollout.
- [ ] Rollback procedure documented and verified (previous image/deployment revert + DB compatibility check).
- [ ] Monitoring live: Core Web Vitals RUM, server error rate, p95 latency, DB pool saturation, structured logs, and alerts.

---

## 6. Documentation Checklist

Aligned with [documentation-standards.md](../../.ai/standards/documentation-standards.md):

- [ ] Root `README.md` accurately describes architecture, prerequisites, local setup, scripts, and governance links.
- [ ] `.env.example` documents every required/optional server and `NEXT_PUBLIC_*` variable with safe placeholders.
- [ ] `docs/adr/` records key architectural decisions (auth/session, ORM, caching strategy, tenancy/RLS, hosting).
- [ ] External `/api/v1/*` routes documented in OpenAPI 3.1 with RFC 9457 error responses.
- [ ] `docs/runbooks/` includes incident response, rollback, cache purge, DB restore, and secret rotation playbooks.
- [ ] `CODEOWNERS` protects `src/server/auth/`, `src/middleware.ts`, migrations, billing, and CI workflows.
- [ ] `CHANGELOG.md` updated for releases with migration notes and breaking changes.
- [ ] `.ai/memory/project-standards.md` reflects current stack versions and architectural invariants.

---

## 7. Definition of Done Checklist

A task, PR, or release milestone is **NOT done** until every applicable gate passes:

- [ ] Diff is minimal, scoped to the task, and free of speculative refactors, dead code, or stray debug output.
- [ ] `pnpm lint` and `pnpm typecheck` pass with zero errors, zero `any`, and zero unapproved suppressions.
- [ ] Relevant unit, integration, authz/tenant-isolation, E2E, and regression tests pass.
- [ ] Production build (`pnpm build`) succeeds with zero unexpected client-bundle leaks of server modules.
- [ ] Security controls (validation, authz, `server-only`, DTO projection, CSP/XSS/CSRF, secret scan) verified.
- [ ] Loading, empty, error, and success states implemented with WCAG 2.2 AA accessibility and reduced-motion support.
- [ ] All PR reviews resolved, required `CODEOWNERS` approvals obtained, and docs/ADRs updated where contracts changed.
- [ ] Exact verification commands and outcomes reported concisely, noting any unverified gaps.
