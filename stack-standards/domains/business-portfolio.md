# Business Portfolio Domain Stack Standard

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [README.md](../../.ai/standards/README.md).  
> **Canonical Domain Specs:** [business-websites.md](../../.ai/domains/business-websites.md) · [seo-landing-page.md](../../checklists/seo-landing-page.md) · [accessibility-wcag.md](../../.ai/ui-ux/accessibility-wcag.md) · [performance-web.md](../../checklists/performance-web.md)  
> **Scope:** Multi-page corporate, agency, consultancy, B2B service, and portfolio websites — brand architecture, CMS & case-study collections, multi-locale SEO/structured data, accessibility, media pipelines, editorial workflows, and durable inquiry capture. For single-page paid-acquisition funnels and A/B conversion experiments, use [landing-pages.md](./landing-pages.md).

---

## 1. Folder Structure

```text
business-portfolio/src/
├── app/
│   └── [locale]/               # Locale-prefixed SSG/ISR routes (home, services, work, about, insights, contact)
│       ├── work/[slug]/        # Dynamic case-study collection detail routes
│       └── insights/[slug]/    # Editorial articles, guides, and press releases
├── modules/
│   ├── cms/                    # Headless/DB CMS client, typed block union schemas, draft preview tokens
│   ├── brand/                  # Design tokens, semantic typography, theme config, brand assets
│   ├── portfolio/              # Case-study collection queries, taxonomy filters, related work graph
│   ├── seo/                    # Canonical URLs, hreflang map, Open Graph, JSON-LD generators, sitemaps
│   ├── redirects/              # Managed 301 redirect map synced from CMS/edge config
│   ├── media/                  # Responsive image/video pipelines, poster frames, focal points, alt metadata
│   ├── inquiries/              # Contact/RFP/newsletter intake, bot defense, DB-first persistence, outbox
│   └── consent/                # Regional privacy consent gating and cookieless analytics adapter
├── components/
│   ├── layout/                 # Header, nav landmarks, breadcrumbs, footer, skip-to-content
│   ├── blocks/                 # Typed CMS section renderers (hero, services, case-study grid, FAQ)
│   └── ui/                     # Accessible primitives (disclosure, modal, drawer, form controls)
└── lib/                        # Safe JSON-LD serializer, i18n loader, env validator, rate limiter
```

- Keep CMS data fetching strictly server-side with typed block contracts; never leak CMS admin tokens or preview secrets into client bundles.
- Separate reusable brand/layout primitives from collection-specific routes per [folder-structure.md](../../.ai/standards/folder-structure.md).

---

## 2. Naming Convention

| Artifact | Convention | Example Pattern |
|---|---|---|
| Locale-prefixed routes | Lowercase `kebab-case` segments | `/en/work/enterprise-cloud-migration`, `/es/servicios` |
| CMS content types / blocks | `snake_case` discriminator keys | `hero`, `services_grid`, `case_study_highlight`, `faq`, `rich_text` |
| Brand & media assets | Descriptive `kebab-case` + intrinsic dimensions | `fintech-platform-dashboard-1600x900.avif` |
| SEO / schema builders | `build<Entity>Metadata` / `build<Type>JsonLd` | `buildCaseStudyMetadata`, `buildOrganizationJsonLd` |
| Redirect rules | Source path -> canonical destination + HTTP status | `301` permanent slug migration record |
| Inquiry events | `snake_case` business outcome | `inquiry_submitted`, `rfp_uploaded`, `call_booked` |

- Defer general code and token naming to [naming.md](../../.ai/standards/naming.md) and [design-tokens.md](../../.ai/ui-ux/design-tokens.md).

---

## 3. Architecture

- **SSG / ISR-first rendering:** Render all public brand, service, team, case-study, and insight pages via Static Site Generation or Incremental Static Regeneration so CDN edge delivery survives CMS outages cleanly via stale-while-revalidate.
- **Typed CMS block architecture:** Validate every CMS payload (headless CMS or PostgreSQL CMS module) against strict discriminated block unions. Support revision history, scheduled publishing, signed short-lived draft preview tokens (`noindex` header enforced), and HMAC-verified on-demand cache revalidation webhooks.
- **Multi-page brand & collection taxonomy:** Model structured relationships across `services`, `case_studies`, `industries`, `authors`, `testimonials`, and `insights` to enable crawlable internal linking, breadcrumbs, and consistent brand storytelling.
- **Multi-locale (i18n) & RTL:** Use locale-prefixed URLs, server-rendered localized metadata, complete `hreflang` alternates including `x-default`, and CSS logical properties (`start`/`end` spacing) for RTL language readiness.
- **Persistent 301 redirect governance:** Record every slug change or site migration in a managed redirect table/edge map so historic backlinks and search equity never degrade into `404`s.
- **Media optimization pipeline:** Serve AVIF/WebP responsive `srcset` variants via an edge image pipeline with intrinsic aspect ratios, editorial focal points, mandatory alt-text fields on meaningful imagery, and facade lazy-loading for heavy video/map embeds.
- **Reference docs:** [responsive-design.md](../../.ai/ui-ux/responsive-design.md), [typography.md](../../.ai/ui-ux/typography.md), and [api-standards.md](../../.ai/standards/api-standards.md).

---

## 4. Security Rules

- **Safe CMS rich-text & embed rendering:** Never inject raw untrusted HTML from CMS fields or third-party embeds. Render typed AST/block unions or pass rich text strictly through an allow-listed sanitizer paired with strict CSP per [xss.md](../../.ai/security/xss.md) and [headers.md](../../.ai/security/headers.md).
- **Safe JSON-LD serialization:** Escape `<` characters in serialized JSON-LD payloads to prevent script-tag breakout.
- **Hardened inquiry & RFP capture:** Verify bot defense (Turnstile or equivalent) server-side, include screen-reader-safe hidden honeypot fields, apply Redis sliding-window rate limits per IP and normalized email, validate bounded lengths and strip CRLF/control characters to prevent email header injection per [rate-limiting.md](../../.ai/security/rate-limiting.md) and [api-security.md](../../.ai/security/api-security.md).
- **Durability before email delivery:** Persist validated inquiries to the database first and dispatch confirmation/sales notifications asynchronously via an outbox so mail-provider outages never lose leads.
- **Secure RFP file uploads:** Restrict allowed MIME/extensions, scan/verify file signatures, cap size, and store privately with expiring download links — never serve user uploads from the public site origin per [uploads.md](../../.ai/security/uploads.md).
- **Signed preview & revalidation webhooks:** Authenticate CMS revalidation webhooks with HMAC signatures and replay protection; guard draft previews with signed short-lived tokens plus `X-Robots-Tag: noindex, nofollow` per [webhook-security.md](../../.ai/security/webhook-security.md).
- **Staging isolation:** Protect non-production deployments with authentication/VPN and `noindex` headers/robots rules so staging never pollutes search indexes.
- **Consent & legal compliance:** Gate non-essential analytics/marketing scripts behind explicit regional consent (default denied prior to opt-in) and publish Privacy, Terms, Cookie, Accessibility, and legal imprint disclosures.

---

## 5. Performance Rules

- **Core Web Vitals budgets (CI-enforced):** Target mobile p75 `LCP <= 2.0 s`, `INP <= 150 ms`, `CLS <= 0.05`, and Lighthouse scores of Perf `>= 95`, A11y `100`, Best Practices `100`, SEO `100` per [performance-web.md](../../checklists/performance-web.md).
- **Minimal client JS:** Hydrate only interactive islands (navigation drawer, filter tabs, inquiry form); cap initial route JS payload (`<= 150 KB` gzipped).
- **Media & font discipline:** Self-host subsetted WOFF2 fonts with fallback metrics to prevent layout shift; preload the primary hero image; reserve explicit dimensions/aspect ratios on every image, video, and embed; lazy-load below-the-fold media and heavy widgets (maps, 3D showcases with static poster fallback).
- **Edge caching & stale-while-revalidate:** Cache immutable static assets long-term with hashed URLs and serve ISR HTML from CDN edge with targeted tag revalidation on publish.
- **Scroll & motion restraint:** Keep brand transitions GPU-composited (`transform`/`opacity`) and honor `prefers-reduced-motion` per [motion-microinteractions.md](../../.ai/ui-ux/motion-microinteractions.md).

---

## 6. Testing Rules

- **CMS contract & schema tests:** Validate every content block type and missing-optional-field permutation against strict Zod schemas; verify unknown block types fail safely rather than crashing builds.
- **SEO & structured-data checks:** Assert unique `<title>` (`50–60` chars), meta descriptions (`120–155` chars), self-referencing canonicals, valid `hreflang` symmetry, `sitemap.xml` completeness, and Schema.org-valid JSON-LD (`Organization`, `Service`, `BreadcrumbList`, `Article`, `FAQPage`).
- **Automated link & redirect tests:** Crawl built output for zero broken internal links, zero redirect chains/loops, and expected `301` mappings for retired slugs.
- **Accessibility audits:** Run automated axe checks plus manual keyboard navigation, focus-trap/modal restore, screen-reader landmark, and WCAG 2.2 AA contrast verification across templates per [accessibility-wcag.md](../../checklists/accessibility-wcag.md).
- **Inquiry security & durability tests:** Test invalid/replayed CAPTCHA, honeypot trigger, rate-limit `429`, CRLF injection rejection, invalid RFP file rejection, and DB persistence when mail dispatch fails.
- **Consent-gating tests:** Verify zero non-essential cookies or third-party tracking requests fire prior to opt-in consent.
- **Visual & responsive regression:** Snapshot core brand templates across mobile, tablet, desktop, and RTL locales (when enabled).

---

## 7. Code Review Checklist

- [ ] Public routes use SSG/ISR with tag-based HMAC-authenticated revalidation (no unnecessary client fetch waterfalls).
- [ ] CMS payloads validate against strict typed block unions (no raw unescaped HTML rendering).
- [ ] Every page has unique title/description, self-referencing canonical, absolute `1200x630` OG image, and safe JSON-LD.
- [ ] Multi-locale pages include symmetric `hreflang` links and `x-default`, with RTL-safe logical CSS properties.
- [ ] Slug changes include persistent `301` redirects without chains or loops.
- [ ] Images define explicit dimensions/aspect ratios, responsive `srcset`, modern formats, and accurate alt text.
- [ ] Inquiry endpoints enforce server-side bot verification, honeypot, rate limits, CRLF stripping, and DB-first persistence.
- [ ] Non-essential scripts stay blocked until explicit user consent; no raw PII leaks to analytics tools.
- [ ] Semantic landmarks, single `<h1>`, visible focus rings, `>= 4.5:1` contrast, and reduced-motion rules hold per [color-contrast.md](../../.ai/ui-ux/color-contrast.md).
- [ ] Core Web Vitals and JS bundle budgets pass CI gates per [frontend-ui.md](../../checklists/frontend-ui.md).

---

## 8. Common Mistakes

| Mistake | SEO / Security / UX Impact | Required Remediation |
|---|---|---|
| Treating a corporate site like a single-page funnel | Weak organic search depth and poor case-study discovery | Build structured multi-page collections and internal links |
| Client-fetching CMS content after page load | Poor LCP, indexing issues, and loading flashes | Render via SSG/ISR at build/edge time |
| Rendering raw CMS HTML without sanitization | Stored XSS through editorial or embed fields | Use typed block unions + allow-listed sanitizer + strict CSP |
| Changing URLs during redesign without 301s | Lost backlinks and sharp organic traffic drop | Maintain persistent redirect table and crawl links in CI |
| Sending contact emails without DB persistence | Silent lead loss during SMTP/provider outage | Persist inquiry row first, dispatch email via outbox |
| Firing analytics pixels before consent check | GDPR/ePrivacy compliance violation | Default-deny consent banner gating non-essential tags |
| Omitting image dimensions or alt text | CLS spikes and WCAG accessibility failures | Require intrinsic ratios and editorial alt-text validation |
| Allowing staging preview URLs to be indexed | Duplicate content penalties and leaked draft brand copy | Gate staging with Auth + `X-Robots-Tag: noindex, nofollow` |

---

## 9. AI Instructions

- **Read first:** Load [business-websites.md](../../.ai/domains/business-websites.md), [seo-landing-page.md](../../checklists/seo-landing-page.md), and [accessibility-wcag.md](../../.ai/ui-ux/accessibility-wcag.md) before modifying portfolio or corporate web modules.
- **Keep distinct from landing pages:** Focus on brand architecture, reusable CMS collections, multi-page SEO/schema, accessibility, media pipelines, and durable inquiries — delegate paid-ad single-page funnels, A/B testing, and CAPI attribution to [landing-pages.md](./landing-pages.md).
- **Never skip CMS typing or safety:** Do NOT emit raw HTML template injection, unvalidated embeds, missing alt text, or hard-coded marketing strings bypassing the CMS/i18n contract.
- **Protect performance & accessibility:** Validate font loading, image ratios, heading hierarchy, focus management, and reduced-motion behavior on every new section block.
- **Verify empirically:** Run build, Lighthouse/CWV check, axe accessibility scan, link check, and inquiry security tests before finishing.

---

## 10. Production Checklist

- [ ] CI Lighthouse gates passing (Perf `>= 95`, A11y `100`, Best Practices `100`, SEO `100`) on mobile profile.
- [ ] Security headers (strict CSP, HSTS, `nosniff`, `Referrer-Policy`, `Permissions-Policy`) verified on edge responses.
- [ ] `sitemap.xml` lists only canonical `200` indexable URLs; `robots.txt` blocks admin/preview/staging paths.
- [ ] Schema.org JSON-LD validated across homepage, services, case studies, insights, and contact pages.
- [ ] 301 redirect map verified with zero broken links or redirect chains.
- [ ] CMS draft preview auth, scheduled publishing, and HMAC revalidation webhooks tested end-to-end.
- [ ] Inquiry form bot defense, rate limits, DB-first persistence, RFP upload safety, and outbox email alerts verified.
- [ ] Regional consent banner, cookieless/privacy analytics, and legal disclosure pages live and audited.
- [ ] Completed [accessibility-wcag.md](../../checklists/accessibility-wcag.md), [performance-web.md](../../checklists/performance-web.md), [seo-landing-page.md](../../checklists/seo-landing-page.md), and [production-launch.md](../../checklists/production-launch.md).
