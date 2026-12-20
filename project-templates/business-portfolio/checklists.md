# Business Portfolio Production Checklists

> **Template ID:** `business-portfolio`  
> **Companion Checklists:** [seo-landing-page.md](../../checklists/seo-landing-page.md) · [performance-web.md](../../checklists/performance-web.md) · [accessibility-wcag.md](../../checklists/accessibility-wcag.md) · [frontend-ui.md](../../checklists/frontend-ui.md) · [production-launch.md](../../checklists/production-launch.md)

---

## 1. Dependency Checklist

- [ ] Node.js LTS pinned in `.nvmrc` and package manager lockfile installed with frozen lockfile in CI.
- [ ] CMS SDK, Zod, sanitizer, Redis client, Postgres driver, and upload SDK pinned with zero critical/high vulnerabilities (`dependency-audit.yml`).
- [ ] Heavy UI, animation, or map/3D packages audited for initial JS impact (budget `<= 150 KB` gzipped per route).
- [ ] Fonts self-hosted as subsetted WOFF2 files (zero third-party font DNS/TLS blocking requests).
- [ ] Only approved, actively maintained HTML/AST sanitizers used where rich text is unavoidable.

## 2. Security Checklist

- [ ] CMS rich-text/embed fields rendered via typed block unions or strict allow-listed sanitizer paired with strict nonce/hash CSP.
- [ ] JSON-LD serialized with `<` escaped to prevent script-tag breakout.
- [ ] Security headers verified on edge responses: strict CSP, HSTS, `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy`.
- [ ] CMS revalidation webhook (`/api/revalidate`) enforces HMAC signature verification and timestamp replay protection.
- [ ] Draft preview endpoint (`/api/preview`) enforces signed short-lived tokens and `X-Robots-Tag: noindex, nofollow`.
- [ ] Staging and preview deployments protected behind Auth/VPN plus `X-Robots-Tag: noindex, nofollow` and `Disallow: /` in `robots.ts`.
- [ ] Inquiry form verifies Turnstile server-side, checks hidden screen-reader-safe honeypot, enforces Redis sliding-window rate limits (IP + normalized email), and strips CRLF/control chars.
- [ ] Inquiries persisted durably in PostgreSQL **before** outbox dispatches sales alerts or confirmation emails.
- [ ] RFP file uploads validate MIME allow-list, file signatures, and max size; stored privately with expiring download links (never public web root).
- [ ] Regional privacy consent banner defaults to **denied**; zero non-essential cookies/pixels fire before opt-in.
- [ ] Server-only secrets (CMS token, DB, Redis, SMTP, S3/R2, Turnstile secret) absent from client bundles and `.env.example` audit green.

## 3. Performance Checklist

- [ ] Mobile p75 Core Web Vitals meet CI budgets: `LCP <= 2.0 s` (hard fail `> 2.5 s`), `INP <= 150 ms` (hard fail `> 200 ms`), `CLS <= 0.05` (hard fail `> 0.1`).
- [ ] Lighthouse CI scores verified on mobile profile: Performance `>= 95`, Accessibility `100`, Best Practices `100`, SEO `100`.
- [ ] Initial route client JS payload stays `<= 150 KB` gzipped; interactive islands hydrated minimally.
- [ ] Hero image preloaded (`priority`, AVIF/WebP); explicit `width`/`height` or `aspect-ratio` set on all media and embeds.
- [ ] Below-the-fold heavy widgets (maps, video embeds via facade, 3D showcases with poster fallback) lazy-loaded.
- [ ] Immutable hashed static assets cached long-term; public SSG/ISR HTML served from CDN edge with stale-while-revalidate.
- [ ] Transitions GPU-composited (`transform`/`opacity`) and respect `prefers-reduced-motion`.

## 4. Testing Checklist

- [ ] Strict TypeScript check (`tsc --noEmit`), ESLint, and unit tests pass across CMS block schemas, unknown-block fallback, JSON-LD builders, sanitizers, and redirect rules.
- [ ] SEO checks confirm unique `<title>` (`50–60` chars), meta descriptions (`120–155` chars), self-referencing canonicals, absolute `1200x630` OG images, symmetric `hreflang` + `x-default`, and valid Schema.org JSON-LD.
- [ ] Automated crawler (`lychee`) verifies zero broken internal links, zero redirect chains/loops, and working `301` mappings for retired slugs.
- [ ] Automated axe-core plus manual keyboard navigation, skip-to-content, focus-trap/modal restore, single `<h1>`, landmark order, and WCAG 2.2 AA `>= 4.5:1` contrast verified.
- [ ] Inquiry integration tests cover invalid/replayed Turnstile, honeypot trip, `429` rate limiting, CRLF injection rejection, unsafe RFP upload rejection, and DB persistence when mail dispatch fails.
- [ ] Consent tests confirm zero non-essential cookies or third-party requests fire prior to opt-in.
- [ ] Visual/responsive regression checked across mobile, tablet, desktop, and RTL locales (when enabled).

## 5. Deployment Checklist

- [ ] Docker image built from hardened non-root multi-stage [nextjs.Dockerfile](../../docker/nextjs.Dockerfile) and scanned in CI (`docker-build.yml`, `security-scan.yml`).
- [ ] Database migrations applied using reversible expand-contract pattern prior to traffic cutover.
- [ ] Production `sitemap.xml` includes only canonical `200` indexable URLs; `robots.txt` blocks admin/preview/staging paths.
- [ ] Production CMS webhook secret, preview secret, Turnstile keys, SMTP/outbox worker, and private RFP bucket verified end-to-end.
- [ ] Legal disclosure pages live and linked: Privacy Policy, Terms of Service, Cookie Policy, Accessibility Statement, and Imprint/Company Disclosure.
- [ ] DNS, TLS/HSTS, apex-to-www (or reverse) canonical `301` redirect, and edge caching verified.
- [ ] Rollback plan and outbox retry monitoring verified with on-call owner before DNS cutover.

## 6. Documentation Checklist

- [ ] Target repo `README.md` documents local setup, CMS modeling, i18n/RTL conventions, preview workflow, and deployment commands.
- [ ] `.env.example` stays synchronized with all server and `NEXT_PUBLIC_*` variables (placeholders only).
- [ ] Editorial CMS guide documents block types, image aspect/alt-text requirements, scheduled publishing, and `301` redirect management.
- [ ] `.ai/memory/project-standards.md` populated with brand locales, CMS backend, external skill registry refs, and ADRs.
- [ ] Runbook covers CMS outage degradation, stuck inquiry outbox recovery, redirect rollbacks, and secret rotation.

## 7. Definition of Done Checklist

- [ ] All acceptance criteria met with minimal, surgical diffs and typed CMS contracts (zero hard-coded marketing bypasses or raw HTML injection).
- [ ] All CI checks green (`typecheck`, `lint`, `test`, `build`, `link-check`, Lighthouse CI, axe-core, `security-scan`, `dependency-audit`).
- [ ] Peer code review completed against [business-portfolio.md](../../stack-standards/domains/business-portfolio.md) Section 7 checklist.
- [ ] Staging verified with real CMS content, multi-locale switching, draft preview, revalidation webhook, and end-to-end inquiry + RFP flow.
- [ ] Production headers, `sitemap.xml`, `robots.txt`, JSON-LD, analytics consent gating, and error monitoring verified post-launch.
