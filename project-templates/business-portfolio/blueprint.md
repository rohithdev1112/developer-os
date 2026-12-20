# Business Portfolio Project Blueprint

> **Template ID:** `business-portfolio`  
> **Canonical Sources:** [AGENTS.md](../../AGENTS.md) · [Standards Index](../../.ai/standards/README.md) · [Business Portfolio Stack Standard](../../stack-standards/domains/business-portfolio.md) · [Business Websites Spec](../../.ai/domains/business-websites.md) · [Next.js Stack Standard](../../stack-standards/frontend/nextjs.md)

---

## 1. Standard Folder Structure

```text
business-portfolio/
├── src/
│   ├── app/
│   │   ├── [locale]/                   # Locale-prefixed SSG/ISR routes (en, es, ar, ...)
│   │   │   ├── layout.tsx              # Lang/dir (RTL), self-hosted fonts, consent provider, landmarks
│   │   │   ├── page.tsx                # Brand homepage rendered from typed CMS blocks
│   │   │   ├── services/               # Service offerings & detail pages
│   │   │   │   └── [slug]/page.tsx
│   │   │   ├── work/                   # Portfolio / case-study index & taxonomy filter
│   │   │   │   └── [slug]/page.tsx     # Case-study detail + related work + structured data
│   │   │   ├── insights/               # Editorial articles, guides, press releases
│   │   │   │   └── [slug]/page.tsx
│   │   │   ├── about/page.tsx          # Brand narrative, leadership/team, values, certifications
│   │   │   ├── contact/page.tsx        # Inquiry / RFP intake page
│   │   │   └── legal/                  # Privacy, Terms, Cookie Policy, Accessibility, Imprint
│   │   ├── api/
│   │   │   ├── revalidate/route.ts     # HMAC-signed CMS on-demand cache revalidation webhook
│   │   │   ├── preview/route.ts        # Signed short-lived draft preview toggle (noindex enforced)
│   │   │   ├── inquiries/route.ts      # Turnstile + rate-limit + Zod + DB-first inquiry & RFP intake
│   │   │   └── health/route.ts         # Readiness & liveness probe
│   │   ├── sitemap.ts                  # Canonical indexable 200 URLs across all locales
│   │   └── robots.ts                   # Environment-aware robots policy (Disallow all on staging)
│   ├── modules/
│   │   ├── cms/                        # Server-only CMS adapter, Zod block unions, preview helpers
│   │   ├── brand/                      # Semantic design tokens, typography scale, theme config
│   │   ├── portfolio/                  # Case-study queries, industry/service taxonomy, related graph
│   │   ├── seo/                        # Metadata builders, canonical/hreflang map, JSON-LD generators
│   │   ├── redirects/                  # Managed 301 redirect lookup table synced from CMS/edge config
│   │   ├── media/                      # Responsive AVIF/WebP pipeline, focal points, alt validation
│   │   ├── inquiries/                  # Inquiry domain service, RFP upload sanitizer, DB repo, outbox
│   │   └── consent/                    # Default-deny regional consent state & cookieless analytics adapter
│   ├── components/
│   │   ├── layout/                     # Header, nav landmarks, breadcrumbs, footer, skip-to-content
│   │   ├── blocks/                     # Typed CMS section renderers (hero, services, work, FAQ, rich_text)
│   │   └── ui/                         # Accessible primitives (disclosure, modal, drawer, form controls)
│   └── lib/                            # Safe JSON-LD serializer, i18n loader, env validator, Redis limiter
├── public/                             # Static brand icons, favicons, manifest, fallback poster media
├── tests/
│   ├── unit/                           # CMS block schema, JSON-LD, redirect, and sanitizer tests
│   ├── integration/                    # Inquiry DB-first + outbox, HMAC webhook, RFP upload safety tests
│   └── e2e/                            # Playwright flows, axe-core a11y audits, RTL/viewport snapshots
├── db/
│   └── migrations/                     # Expand-contract SQL migrations (inquiries, outbox, redirects, cms)
├── docker/                             # Reference Dockerfile/Compose bindings (see repo docker/)
├── .env.example                        # Placeholder-only env template
├── next.config.ts                      # Security headers, image config, redirect hooks
├── tsconfig.json                       # Strict TypeScript config
└── package.json                        # Scripts, deps, pinned packageManager
```

- All CMS fetching, tokens, and preview secrets remain strictly server-side; client JS hydrates only interactive islands (mobile nav drawer, filter tabs, accessible accordion/modal, inquiry form, consent banner).

---

## 2. Architecture Document

### Layers & Responsibilities

| Layer | Directory | Allowed Dependencies | Forbidden Responsibilities |
|---|---|---|---|
| App Router Pages & API | `src/app/` | `src/modules/*`, `src/components/*`, `src/lib/*` | Direct raw SQL, unescaped HTML embeds, client-side CMS waterfalls |
| Domain Modules | `src/modules/*` | `src/lib/*`, database/CMS/storage adapters | UI markup coupling, leaking admin tokens to client components |
| Block & Layout Components | `src/components/*` | `src/modules/brand`, typed block DTOs | Raw un-sanitized rich text, missing alt attributes, direct fetch calls |
| Core Utilities | `src/lib/` | Standard runtime, Zod, Redis/DB clients | Feature-specific copy or route orchestration |

### Trust Boundaries & Data Flow

1. **Public Page Delivery (SSG / ISR):** CMS content is fetched server-side during build or ISR regeneration, validated through strict Zod discriminated block unions (`hero`, `services_grid`, `case_study_highlight`, `testimonials`, `faq`, `cta_banner`, `rich_text`), and served stale-while-revalidate from CDN edge so CMS outages never take the site offline.
2. **Editorial Publish & Draft Preview:** Editors publish changes in the CMS, firing an HMAC-SHA256-signed webhook with timestamp replay protection to `/api/revalidate` to call targeted tag/path invalidation. Draft previews require signed short-lived tokens and return `X-Robots-Tag: noindex, nofollow`.
3. **Multi-Locale SEO & Redirect Governance:** Every page emits locale-prefixed canonical URLs, symmetric `hreflang` alternates plus `x-default`, Open Graph (`1200x630`), and `<`-escaped Schema.org JSON-LD (`Organization`, `LocalBusiness`, `Service`, `BreadcrumbList`, `FAQPage`, `Article`). Retired slugs resolve via a managed `301` redirect table with zero chains or loops.
4. **Inquiry & RFP Intake Pipeline:** Submissions hit `/api/inquiries` -> server-side Turnstile verification + screen-reader-safe hidden honeypot -> Redis sliding-window rate limits (IP + normalized email) -> Zod validation with CRLF/control-char stripping -> optional RFP file signature/MIME/size check stored privately with expiring download links -> **durable PostgreSQL insert** -> outbox worker dispatches sales alert & confirmation email.
5. **Privacy & Consent Gating:** Regional consent banner defaults to **denied** for non-essential categories before opt-in. Privacy-first cookieless analytics records sanitized business events (`inquiry_submitted`, `rfp_uploaded`, `call_booked`) without transmitting raw PII.

### Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| CMS API outage during traffic spike | SSG/ISR cached at CDN edge with stale-while-revalidate serves pages uninterrupted. |
| Stored XSS via CMS rich text or embeds | Typed block unions + strict allow-listed sanitizer + nonce/hash CSP + `<`-escaped JSON-LD. |
| Mail provider outage silently drops client inquiries | DB-first persistence + transactional outbox retries emails safely after recovery. |
| Spam floods inbox or malicious RFP file uploaded | Turnstile server verify + honeypot + Redis rate limit + MIME/magic-byte check + private bucket storage. |
| Redesign breaks historic backlinks and organic SEO | Persistent `301` redirect map + automated CI dead-link crawler (`lychee`). |
| Staging site accidentally indexed by search engines | Basic Auth / VPN + `X-Robots-Tag: noindex, nofollow` + `Disallow: /` in non-prod `robots.ts`. |

### Non-Negotiable Invariants

- Zero raw unescaped HTML rendered from CMS or user inputs.
- Zero non-essential cookies or ad/analytics scripts fired before opt-in in regulated regions.
- Every meaningful image carries alt text and explicit intrinsic dimensions/aspect ratio.
- Staging/preview routes always emit `X-Robots-Tag: noindex, nofollow`.
- Every inquiry persists to PostgreSQL before email or webhook notification runs.

---

## 3. Naming Conventions

| Artifact | Convention | Example Pattern |
|---|---|---|
| Locale-prefixed routes | Lowercase `kebab-case` segments | `/en/work/cloud-platform-modernization` |
| CMS block discriminators | `snake_case` union literal keys | `hero`, `services_grid`, `case_study_highlight`, `faq` |
| Media assets | Descriptive `kebab-case` + intrinsic dimensions | `erp-rollout-overview-1600x900.avif` |
| SEO / JSON-LD builders | `build<Entity>Metadata` / `build<Type>JsonLd` | `buildCaseStudyMetadata`, `buildOrganizationJsonLd` |
| Redirect rules | Source path -> destination path + `301` | `/services/old-slug` -> `/en/services/new-slug` |
| Inquiry outcome events | `snake_case` business milestone | `inquiry_submitted`, `rfp_uploaded`, `call_booked` |
| Translation keys | Namespaced dot notation | `nav.services`, `contact.form.submit_label` |
| Public env vars | `NEXT_PUBLIC_` prefix (non-secret only) | `NEXT_PUBLIC_SITE_URL` |

Refer to [naming.md](../../.ai/standards/naming.md) and [design-tokens.md](../../.ai/ui-ux/design-tokens.md).

---

## 4. Git Strategy

Follow [git.md](../../.ai/standards/git.md) and [commit-conventions.md](../../.ai/standards/commit-conventions.md):

- **Conventional Commits:** `feat:`, `fix:`, `perf:`, `refactor:`, `test:`, `docs:`, `content:`, `build:`, `ci:`, `chore:` with domain scopes (e.g., `feat(cms):`, `feat(seo):`, `fix(inquiries):`, `perf(media):`).
- **Separate schema/redirect migrations from visual edits:** Keep SQL migrations and bulk `301` redirect updates in isolated, reviewable commits.
- **No secrets or raw client dumps:** Gitignore `.env*` (except `.env.example`), uploaded RFP fixtures containing real data, and generated `.next/`/`coverage/` output.
- **PR quality gates:** Enforce secret scan, typecheck, lint, link check, and Lighthouse CI budgets before merge.

---

## 5. Branch Strategy

Follow [branching.md](../../.ai/standards/branching.md) and [branch-strategy.md](../../docs/branch-strategy.md):

- **`main`:** Always deployable to production; protected (PR required, CI green, review required, no force-push). Tag major milestones with SemVer (`vMAJOR.MINOR.PATCH`).
- **Short-lived branches:** `feat/<ticket>-<slug>`, `fix/<ticket>-<slug>`, `seo/<ticket>-<slug>`, `a11y/<ticket>-<slug>`, `chore/<ticket>-<slug>`.
- **Environment mapping:**
  - Feature PRs -> Ephemeral preview deploy protected by auth + `X-Robots-Tag: noindex, nofollow`.
  - `main` merge -> Staging environment (full CMS webhook + inquiry outbox + Lighthouse/axe smoke test).
  - Production release / tag -> Zero-downtime prod deploy + edge cache warming + sitemap ping verification.
- **Hotfix flow:** `hotfix/<ticket>-<slug>` from production tag for urgent broken forms, redirect loops, or security header regressions.

---

## 6. Project Initialization Workflow

- [ ] **1. Copy template pack:** Place `README.md` and `.env.example` at repo root; place `blueprint.md`, `checklists.md`, and `template.manifest.json` under `docs/project-template/`.
- [ ] **2. Sync AI governance:** Run `scripts/sync-ai-config.ps1` (or `.sh`) and copy Section 7 into `.ai/memory/project-standards.md`.
- [ ] **3. Configure toolchain & Next.js:** Pin Node 22 LTS (`.nvmrc`), strict `tsconfig.json`, Tailwind design tokens, self-hosted WOFF2 fonts, and security headers in `next.config.ts`.
- [ ] **4. Model CMS collections & Zod unions:** Define typed schemas for `pages`, `services`, `case_studies`, `industries`, `authors`, `testimonials`, `insights`, `legal_pages`, and `redirects`.
- [ ] **5. Configure i18n & RTL:** Set up supported locales, default locale, `hreflang` generator, `x-default`, and CSS logical properties (`ms-*`, `pe-*`, `start-*`).
- [ ] **6. Configure SEO & redirect layers:** Wire `sitemap.ts`, environment-aware `robots.ts`, safe `<`-escaped JSON-LD builders, OG image templates (`1200x630`), and `301` redirect table.
- [ ] **7. Provision DB, Redis & private storage:** Run expand-contract migrations for `inquiries`, `outbox_events`, and `redirects`; configure Redis rate limiter and private S3/R2 bucket for RFP uploads.
- [ ] **8. Secure CMS preview & webhooks:** Implement HMAC-verified `/api/revalidate` (replay protection) and signed short-lived `/api/preview` returning `noindex`.
- [ ] **9. Add consent & cookieless analytics:** Configure default-deny regional consent banner and wire privacy-first analytics (`inquiry_submitted`, `rfp_uploaded`, `call_booked`).
- [ ] **10. Wire Docker & CI:** Adapt [nextjs.Dockerfile](../../docker/nextjs.Dockerfile), [ci-nextjs.yml](../../.github/workflows/ci-nextjs.yml), [link-check.yml](../../.github/workflows/link-check.yml), and [security-scan.yml](../../.github/workflows/security-scan.yml).
- [ ] **11. Run initial audits:** Verify Lighthouse CI, axe-core WCAG 2.2 AA, broken-link crawl, and inquiry security tests.
- [ ] **12. Complete checklists:** Sign off [checklists.md](./checklists.md) prior to DNS cutover and launch.

---

## 7. AI Project Context Template

Copy the skeleton below into the target repository's `.ai/memory/project-standards.md` and replace `<PLACEHOLDER>` values. **Do not copy external skill repositories into the project;** resolve them through [.ai/skills/registry.json](../../.ai/skills/registry.json).

```text
# Project Standards — <PROJECT_NAME>

## Project Identity
- Template: business-portfolio (Multi-Page Brand / CMS / Case Studies / i18n / SEO)
- Domain: <COMPANY_OR_AGENCY_SUMMARY>
- Locales & RTL: <en, es, ... | RTL: none / ar, he>
- CMS Backend: <Headless CMS Name or PostgreSQL CMS Module>
- Owner / Tech Lead: <TEAM_OR_HANDLE>

## Stack & Architectural Rules
- Framework: Next.js App Router (SSG / ISR with HMAC tag-based revalidation)
- Collections: services, case_studies, insights, team, testimonials, industries, legal_pages
- Content Safety: Typed Zod discriminated block unions; zero raw unescaped HTML
- SEO & Redirects: Unique title/meta, canonical, symmetric hreflang, safe JSON-LD, managed 301 map
- Lead Intake: Turnstile + honeypot + Redis rate limit + PostgreSQL DB-first + email outbox
- Privacy: Default-deny regional consent banner; cookieless analytics; legal disclosures live
- Performance Budgets: LCP <= 2.0s, INP <= 150ms, CLS <= 0.05, initial JS <= 150KB gz

## External AI Skills (Registry References Only — Zero Vendoring)
- Registry Path: .ai/skills/registry.json
- Recommended Skills Tags: frontend, nextjs, ui, design-system, motion, testing, workflow
- Skill IDs to Resolve via load-skill.mjs:
  - frontend-design (anthropic) — fallback: .ai/ui-ux/README.md
  - ui-ux-system (ui-ux-pro-max) — fallback: .ai/ui-ux/design-tokens.md
  - motion-polish (emilkowalski) — fallback: .ai/ui-ux/motion-microinteractions.md
  - webapp-testing (anthropic) — fallback: .ai/testing/e2e-playwright.md
  - workflow-orchestrator (caldoai) — fallback: .ai/workflows/new-feature.md
- Precedence: User request (safe) > AGENTS.md & .ai/security/* > stack-standards/domains/business-portfolio.md > External skills

## Hard Constraints (Never Violate)
- Keep distinct from single-page paid-ad funnels (use landing-page template for A/B + CAPI).
- Never render raw CMS HTML via dangerouslySetInnerHTML or unescaped JSON-LD.
- Never send inquiry email without committing the DB record first.
- Never expose staging/preview environments to search engines.

## Project-Specific Decisions & ADRs
- <ADR-001: CMS choice, editorial workflow & preview auth design>
- <ADR-002: Supported locales, RTL rollout & translation governance>
- <ADR-003: RFP file upload retention, scanning & private storage policy>
- <ADR-004: Privacy consent regions & analytics vendor choice>
```
