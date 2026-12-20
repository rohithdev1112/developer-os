# Landing Page Project Starter Pack

> **Template ID:** `landing-page`  
> **Category:** Web Domain (Single-Page Conversion Funnel, Launch & Paid Acquisition)  
> **Authority:** Built on [AGENTS.md](../../AGENTS.md), [Engineering Standards Index](../../.ai/standards/README.md), [Landing Pages Stack Standard](../../stack-standards/domains/landing-pages.md), and [Next.js Stack Standard](../../stack-standards/frontend/nextjs.md).

---

## 1. Overview

This starter pack provides the zero-source-code blueprint, operational checklists, environment contract, and machine-readable manifest for high-converting **single-page campaign, product-launch, waitlist, SaaS signup, and paid-acquisition landing pages**. It centers on **five-second above-the-fold conversion hierarchy**, aggressive **mobile Core Web Vitals budgets** (`LCP <= 1.5 s`, initial JS `<= 80–120 KB` gz), **zero-flicker edge A/B experimentation**, bounded **first-touch / last-touch UTM & click-ID attribution**, **backend-only deduplicated CAPI / Enhanced Conversions dispatch**, abuse-proof **idempotent conversion forms**, **open-redirect protection**, and **15-minute synthetic canary monitoring**.

For multi-page corporate websites, CMS case-study collections, i18n, and editorial SEO, use [business-portfolio](../business-portfolio/README.md) instead.

---

## 2. Target Stack

| Layer | Standard Choice | Canonical Reference |
|---|---|---|
| Framework & Edge | Next.js App Router + Edge Middleware (static variant caching & zero-flicker bucketing) | [nextjs.md](../../stack-standards/frontend/nextjs.md) |
| Language & Styling | TypeScript (`strict: true`), Tailwind CSS, GPU-composited motion (`transform`/`opacity`) | [typescript.md](../../stack-standards/frontend/typescript.md), [tailwind.md](../../stack-standards/frontend/tailwind.md) |
| Conversion Architecture | Focused single-page sections (Hero, Social Proof, Pillars, 3-Step, FAQ, Final CTA) + `/thank-you` | [landing-page-conversion.md](../../.ai/ui-ux/landing-page-conversion.md) |
| Experimentation | Edge/middleware consistent-hash A/B routing + exposure tracking + guardrail metrics | [landing-pages.md](../../stack-standards/domains/landing-pages.md) |
| Attribution & CAPI | Bounded UTM + `gclid`/`fbclid`/`msclkid` capture; backend-only deduped CAPI / Enhanced Conversions | [landing-pages.md](../../.ai/domains/landing-pages.md) |
| Lead Capture & Fraud Defense | Minimal/progressive-disclosure form + idempotency token + Turnstile + Redis rate limit + PostgreSQL | [postgresql.md](../../stack-standards/database/postgresql.md), [rate-limiting.md](../../.ai/security/rate-limiting.md) |
| Forms & Validation | React Hook Form + Zod client/server validation, redirect allow-list | [react-hook-form.md](../../stack-standards/frontend/react-hook-form.md), [zod.md](../../stack-standards/frontend/zod.md) |
| Monitoring & Canaries | Synthetic conversion canary every 15 min + P1 alerting + Lighthouse CI | [performance-web.md](../../checklists/performance-web.md) |
| Testing | Vitest, Playwright, axe-core, Lighthouse CI (mobile throttled profile) | [testing-standards.md](../../.ai/standards/testing-standards.md) |
| Containers & CI | Hardened Next.js Dockerfile, Compose, GitHub Actions CI | [docker-standards.md](../../.ai/standards/docker-standards.md), [ci-nextjs.yml](../../.github/workflows/ci-nextjs.yml) |

---

## 3. Quickstart Workflow

```text
1. Copy this pack's README.md and .env.example to the target repo root,
   and blueprint.md, checklists.md, template.manifest.json to docs/project-template/.
2. Sync AI governance contracts and populate .ai/memory/project-standards.md.
3. Copy .env.example to .env.local and fill placeholder campaign, DB, Redis,
   Turnstile, email, canary, and server-only CAPI credentials.
4. Define campaign slug copy, single primary CTA, conversion schema, and edge A/B experiment registry.
5. Configure first-touch/last-touch attribution keys (max 128 chars each) and open-redirect allow-list.
6. Run quality gates: typecheck, lint, unit/security tests, bundle-size audit, build.
7. Run mobile-profile Lighthouse CI (target LCP <= 1.5s, JS <= 120KB gz), axe-core, and A/B flicker tests.
8. Schedule the 15-minute tagged synthetic conversion canary and verify P1 alerting before ad spend goes live.
```

---

## 4. Environment & Secrets Note

Copy [.env.example](./.env.example) to `.env.local` for local development. **Never commit `.env` or `.env.local`.**

- Only `NEXT_PUBLIC_*` variables are exposed to the browser (canonical URL, Turnstile site key, consent config).
- Meta CAPI access tokens, Google Enhanced Conversions credentials, CRM webhook URLs/secrets, `CANARY_SECRET_TOKEN`, Turnstile secret key, and DB/Redis URLs are strictly **server-only** per [secrets.md](../../.ai/security/secrets.md).

---

## 5. Pack Contents & Cross-References

| Artifact | Purpose |
|---|---|
| [blueprint.md](./blueprint.md) | Single-page funnel folder tree, edge A/B + attribution/CAPI architecture, naming, git/branch, init steps, AI context |
| [checklists.md](./checklists.md) | Dependency, funnel/ad-loop security, radical mobile speed, canary/experiment testing, launch, docs, and DoD gates |
| [template.manifest.json](./template.manifest.json) | Machine-readable pack metadata, refs, skills tags, CI workflows, Docker templates, and checklists |
| [.env.example](./.env.example) | Placeholder-only campaign, attribution, CAPI, Turnstile, DB, Redis, CRM webhook, and canary vars |

### Authoritative Standards Links

- **Universal Agent Contract:** [AGENTS.md](../../AGENTS.md)
- **Engineering Standards Index:** [.ai/standards/README.md](../../.ai/standards/README.md)
- **Domain & Stack Standards:** [landing-pages.md](../../stack-standards/domains/landing-pages.md) · [landing-pages.md spec](../../.ai/domains/landing-pages.md) · [nextjs.md](../../stack-standards/frontend/nextjs.md) · [tailwind.md](../../stack-standards/frontend/tailwind.md)
- **Conversion & UX:** [landing-page-conversion.md](../../.ai/ui-ux/landing-page-conversion.md) · [forms-ux.md](../../.ai/ui-ux/forms-ux.md) · [motion-microinteractions.md](../../.ai/ui-ux/motion-microinteractions.md) · [color-contrast.md](../../.ai/ui-ux/color-contrast.md)
- **Security & Fraud Defense:** [api-security.md](../../.ai/security/api-security.md) · [rate-limiting.md](../../.ai/security/rate-limiting.md) · [xss.md](../../.ai/security/xss.md) · [headers.md](../../.ai/security/headers.md)
- **Performance, SEO & Launch:** [performance-web.md](../../checklists/performance-web.md) · [seo-landing-page.md](../../checklists/seo-landing-page.md) · [accessibility-wcag.md](../../checklists/accessibility-wcag.md) · [production-launch.md](../../checklists/production-launch.md)
- **Docker & CI References:** [nextjs.Dockerfile](../../docker/nextjs.Dockerfile) · [docker-compose.nextjs.yml](../../docker/docker-compose.nextjs.yml) · [ci-nextjs.yml](../../.github/workflows/ci-nextjs.yml) · [security-scan.yml](../../.github/workflows/security-scan.yml)
- **AI Skills Registry:** [registry.json](../../.ai/skills/registry.json) · [routing-matrix.md](../../.ai/skills/routing-matrix.md)
