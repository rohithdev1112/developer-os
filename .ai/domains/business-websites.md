# Business Websites Domain Engineering Specification

> **Scope:** Production corporate, agency, B2B service, portfolio, and multi-locale business websites — CMS architecture, SEO, Core Web Vitals, accessibility (WCAG 2.2 AA), lead capture security, compliance, and analytics.  
> **Companion Specs:** [landing-pages.md](./landing-pages.md) · [rate-limiting.md](../backend/rate-limiting.md) · [email.md](../backend/email.md)

---

## 1. Architecture & Rendering Strategy

- **Default:** Next.js App Router (or Astro) with **Static Site Generation (SSG)** / **Incremental Static Regeneration (ISR)** for public content pages. Zero unnecessary client-side data fetching waterfalls!
- **CMS Content Model (Headless CMS or PostgreSQL CMS module):**
  - Strictly typed content blocks (`hero`, `services_grid`, `case_study_highlight`, `testimonials`, `faq`, `cta_banner`, `rich_text`) validated with Zod discriminated unions — **never** store raw unescaped HTML blobs rendered via `dangerouslySetInnerHTML`.
  - Support draft/preview tokens (signed, short-lived, `noindex` header on previews), scheduled publishing (`published_at`), revision history, and webhook-driven on-demand cache revalidation (`revalidateTag`/`revalidatePath` with HMAC signature!).
- **Multi-Locale (i18n):** Locale-prefixed paths (`/en/...`, `/es/...`, `/hi/...`), accurate `<link rel="alternate" hreflang="..." />` + `x-default`, server-rendered localized metadata, RTL layout support via CSS logical properties (`ms-*`, `pe-*`, `start-*`).

---

## 2. Performance & Core Web Vitals Budgets (CI-Enforced)

| Metric | Production Budget (p75 Mobile Field / Lab) | Primary Engineering Lever |
|---|---|---|
| **LCP** (Largest Contentful Paint) | `<= 2.0 s` (fail `> 2.5 s`) | Preload hero image (`priority`, AVIF/WebP), inline critical CSS, CDN edge caching |
| **INP** (Interaction to Next Paint) | `<= 150 ms` (fail `> 200 ms`) | Minimize client JS bundle (`<= 150 KB` gz), hydrate only interactive islands |
| **CLS** (Cumulative Layout Shift) | `<= 0.05` (fail `> 0.1`) | Explicit `width`/`height` or `aspect-ratio` on all media/embeds, `font-display: swap` + fallback metrics |
| **Lighthouse** | Perf `>= 95`, A11y `100`, Best Practices `100`, SEO `100` | Automated CI gate (`@lhci/cli`) |

- Self-host fonts (`next/font` / WOFF2 subset) — avoid third-party font DNS/TLS roundtrips and external tracking bloat.
- Lazy-load below-the-fold heavy widgets (maps, video embeds via facade pattern, 3D canvases with static poster fallback).

---

## 3. Technical SEO & Structured Data

- Unique, concise `<title>` (`50–60` chars), meta `description` (`120–155` chars), self-referencing `<link rel="canonical">`.
- Open Graph (`og:title`, `og:description`, `og:image` `1200x630` absolute URL) + Twitter Card tags per page.
- Dynamic `sitemap.xml` (only canonical `200` indexable URLs; exclude drafts/search/filtered pages), clean `robots.txt` blocking staging/admin paths.
- JSON-LD structured data (`Organization`, `LocalBusiness`, `Service`, `BreadcrumbList`, `FAQPage`, `Article`) serialized via safe JSON escaping (`<` → `\u003c`) and validated against Schema.org.
- **301 Redirect Map:** Maintain persistent redirect table in CMS/edge config whenever slugs change so organic backlinks and search rankings never break into `404`s.

---

## 4. Lead Capture, Forms & Backend Security

Public contact/quote/newsletter forms are prime spam, abuse, and injection targets:
1. **Bot defense:** Invisible Cloudflare Turnstile (or reCAPTCHA v3/hCaptcha fallback) verified **server-side** + hidden honeypot field (never fail visibly to screen readers; mark `aria-hidden="true" tabIndex={-1}`).
2. **Rate limiting:** Strict Redis sliding-window (`5 submissions / 10 min per IP`, `3 / hr per normalized email`).
3. **Strict validation:** Zod schema with bounded lengths, normalized email, E.164 phone optional, strip control chars / CRLF (prevents email header injection!).
4. **Durability before email:** Persist lead into PostgreSQL (`leads` table) **first** + enqueue confirmation/sales-alert email via outbox so a temporary mail-provider outage never drops a paying customer inquiry!
5. **Security headers:** Strict CSP (hash/nonce based), HSTS, `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy`.

---

## 5. Accessibility (WCAG 2.2 AA) & Legal Compliance

- Semantic landmarks (`header`, `nav`, `main`, `footer`), single `<h1>` per page, logical heading hierarchy, skip-to-content link.
- Keyboard-accessible menus, accordions, carousels, modals (focus trap + `Esc` close + restore focus); visible focus rings (`>= 3:1` contrast).
- Color contrast `>= 4.5:1` for body text, `>= 3:1` for large text/UI controls; respect `prefers-reduced-motion`.
- **Consent & Privacy (GDPR / ePrivacy / CCPA / DPDP):** Gate non-essential analytics/marketing scripts behind an explicit **consent banner** (default denied — zero cookies/pixels fired before opt-in in regulated regions!). Maintain Privacy Policy, Terms, Cookie Policy, Accessibility Statement, and Imprint/Company Disclosure where required by law.
- **Analytics Hygiene:** Prefer privacy-first server-side / cookieless analytics (Plausible, PostHog EU, Umami) or Consent Mode v2; track real conversions (`lead_submitted`, `phone_clicked`, `calendar_booked`) without sending raw PII to ad networks.

---

## 6. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Spam bots flood sales inbox | Turnstile server verification + honeypot + Redis IP/email rate limit. |
| CMS outage takes entire marketing site down | Static/ISR pages served stale-while-revalidate from CDN edge. |
| Stored XSS via CMS rich text / embed field | Typed block union + strict allow-listed sanitizer (`DOMPurify`/AST) + CSP. |
| Staging site indexed by Google | Basic Auth / VPN + `X-Robots-Tag: noindex, nofollow` + `Disallow: /` outside prod. |
| Broken slugs after redesign kill SEO traffic | Automated 301 redirect map + CI dead-link crawler check (`lychee`). |
