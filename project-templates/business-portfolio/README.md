# Business Portfolio Project Starter Pack

> **Template ID:** `business-portfolio`  
> **Category:** Web Domain (Multi-Page Corporate, Agency, Brand & Case-Study Website)  
> **Authority:** Built on [AGENTS.md](../../AGENTS.md), [Engineering Standards Index](../../.ai/standards/README.md), [Business Portfolio Stack Standard](../../stack-standards/domains/business-portfolio.md), and [Next.js Stack Standard](../../stack-standards/frontend/nextjs.md).

---

## 1. Overview

This starter pack provides the zero-source-code blueprint, operational checklists, environment contract, and machine-readable manifest for production **multi-page business, agency, consultancy, and portfolio websites** featuring **Next.js App Router SSG/ISR**, typed **headless or PostgreSQL CMS block collections** (`services`, `case_studies`, `insights`, `team`, `testimonials`), **multi-locale i18n + RTL**, technical **SEO & Schema.org JSON-LD**, managed **301 redirect maps**, responsive **media pipelines**, **regional consent + cookieless analytics**, and **durable DB-first inquiry/RFP capture**.

For single-page paid-acquisition funnels, zero-flicker edge A/B experiments, and server-side CAPI attribution, use [landing-page](../landing-page/README.md) instead.

---

## 2. Target Stack

| Layer | Standard Choice | Canonical Reference |
|---|---|---|
| Framework & Rendering | Next.js App Router (SSG / ISR with tag-based edge revalidation) | [nextjs.md](../../stack-standards/frontend/nextjs.md) |
| Language & Styling | TypeScript (`strict: true`), Tailwind CSS, semantic design tokens | [typescript.md](../../stack-standards/frontend/typescript.md), [tailwind.md](../../stack-standards/frontend/tailwind.md) |
| Content & Collections | Headless CMS or PostgreSQL CMS module with Zod discriminated block unions | [business-websites.md](../../.ai/domains/business-websites.md) |
| i18n & SEO | Locale-prefixed routes (`/en`, `/es`, etc.), RTL logical CSS, `hreflang`, JSON-LD, `sitemap.xml`, 301 map | [business-portfolio.md](../../stack-standards/domains/business-portfolio.md) |
| Media Pipeline | Edge responsive AVIF/WebP `srcset`, focal points, mandatory alt metadata, facade embeds | [performance-web.md](../../checklists/performance-web.md) |
| Lead & RFP Intake | PostgreSQL DB-first persistence + email outbox + Turnstile + Redis rate limiting + safe upload storage | [postgresql.md](../../stack-standards/database/postgresql.md), [uploads.md](../../.ai/security/uploads.md) |
| Privacy & Analytics | Default-deny regional consent banner + cookieless analytics (Plausible / PostHog EU / Umami) | [business-websites.md](../../.ai/domains/business-websites.md) |
| Accessibility | WCAG 2.2 AA landmarks, keyboard focus traps, contrast, `prefers-reduced-motion` | [accessibility-wcag.md](../../.ai/ui-ux/accessibility-wcag.md) |
| Testing & Audits | Vitest/Jest, Playwright, axe-core, Lighthouse CI (`@lhci/cli`), `lychee` link check | [testing-standards.md](../../.ai/standards/testing-standards.md) |
| Containers & CI | Hardened Next.js Dockerfile, Compose, GitHub Actions CI | [docker-standards.md](../../.ai/standards/docker-standards.md), [ci-nextjs.yml](../../.github/workflows/ci-nextjs.yml) |

---

## 3. Quickstart Workflow

```text
1. Copy this pack's README.md and .env.example to the target repo root,
   and blueprint.md, checklists.md, template.manifest.json to docs/project-template/.
2. Sync AI governance contracts and populate .ai/memory/project-standards.md.
3. Copy .env.example to .env.local and configure CMS, PostgreSQL, Redis, Turnstile,
   SMTP/outbox, and private RFP object-storage placeholders.
4. Define locales, typed CMS block schemas, taxonomy relations, and initial 301 redirect map.
5. Start local backing services via docker-compose.nextjs.yml / postgres / redis as needed.
6. Run quality gates: typecheck, lint, unit tests, schema validation, build.
7. Run Lighthouse CI, axe accessibility audit, and broken-link crawl against the production build.
8. Verify staging basic-auth / noindex isolation, draft previews, and HMAC revalidation webhook.
```

---

## 4. Environment & Secrets Note

Copy [.env.example](./.env.example) to `.env.local` for local development. **Never commit `.env` or `.env.local`.**

- Only `NEXT_PUBLIC_*` variables are exposed to the browser (public site URL, Turnstile site key, public analytics host/ID).
- CMS read/admin tokens, `CMS_REVALIDATE_SECRET`, `CMS_PREVIEW_SECRET`, Turnstile secret key, PostgreSQL/Redis URLs, email API keys, and S3/R2 upload credentials are strictly **server-only** per [secrets.md](../../.ai/security/secrets.md).

---

## 5. Pack Contents & Cross-References

| Artifact | Purpose |
|---|---|
| [blueprint.md](./blueprint.md) | Multi-page CMS/i18n/SEO folder tree, architecture, naming, git/branch strategy, init workflow, AI context skeleton |
| [checklists.md](./checklists.md) | Dependency, security, CWV performance, SEO/a11y/inquiry testing, deployment, docs, and DoD gates |
| [template.manifest.json](./template.manifest.json) | Machine-readable pack metadata, refs, skills tags, CI workflows, Docker templates, and checklists |
| [.env.example](./.env.example) | Placeholder-only CMS, DB, Redis, email, RFP storage, consent analytics, and Turnstile vars |

### Authoritative Standards Links

- **Universal Agent Contract:** [AGENTS.md](../../AGENTS.md)
- **Engineering Standards Index:** [.ai/standards/README.md](../../.ai/standards/README.md)
- **Domain & Stack Standards:** [business-portfolio.md](../../stack-standards/domains/business-portfolio.md) · [business-websites.md](../../.ai/domains/business-websites.md) · [nextjs.md](../../stack-standards/frontend/nextjs.md) · [react.md](../../stack-standards/frontend/react.md) · [tailwind.md](../../stack-standards/frontend/tailwind.md)
- **Security & Compliance:** [xss.md](../../.ai/security/xss.md) · [headers.md](../../.ai/security/headers.md) · [rate-limiting.md](../../.ai/security/rate-limiting.md) · [webhook-security.md](../../.ai/security/webhook-security.md) · [uploads.md](../../.ai/security/uploads.md)
- **Accessibility, Performance & SEO:** [accessibility-wcag.md](../../checklists/accessibility-wcag.md) · [performance-web.md](../../checklists/performance-web.md) · [seo-landing-page.md](../../checklists/seo-landing-page.md) · [frontend-ui.md](../../checklists/frontend-ui.md)
- **Docker & CI References:** [nextjs.Dockerfile](../../docker/nextjs.Dockerfile) · [docker-compose.nextjs.yml](../../docker/docker-compose.nextjs.yml) · [ci-nextjs.yml](../../.github/workflows/ci-nextjs.yml) · [link-check.yml](../../.github/workflows/link-check.yml)
- **AI Skills Registry:** [registry.json](../../.ai/skills/registry.json) · [routing-matrix.md](../../.ai/skills/routing-matrix.md)
