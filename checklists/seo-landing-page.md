# SEO & High-Conversion Landing Page Checklist

Verify before launching public marketing websites, product pages, or B2B conversion funnels. Pair with [Web Performance](./performance-web.md) and [Accessibility (WCAG 2.2 AA)](./accessibility-wcag.md).

---

## Technical SEO `[BLOCKER]`

- [ ] Server-rendered HTML (SSR/SSG/ISR) delivers full headline, copy, links, and metadata without requiring client JS execution.
- [ ] Unique `<title>` (`50–60` chars), meta description (`120–160` chars), and canonical URL (`<link rel="canonical">`) on every indexable page.
- [ ] `robots.txt` and dynamic XML `sitemap.xml` reachable, valid, and exclude staging/private/auth/app routes (`noindex` on non-prod!).
- [ ] Single semantic `<h1>` aligned with primary search intent; clean descending heading hierarchy (`h1 → h2 → h3`).
- [ ] Clean lowercase kebab-case URLs with `301` redirects for any moved legacy slugs (zero redirect chains).
- [ ] Valid JSON-LD structured data (`Organization`, `Product`/`SoftwareApplication`, `FAQPage`, `BreadcrumbList` where accurate) tested cleanly.
- [ ] Proper `hreflang` tags if serving multi-locale/multi-region pages.

## Social & Brand Previews `[STANDARD]`

- [ ] Open Graph tags (`og:title`, `og:description`, `og:type`, `og:url`, `og:image` `1200×630px` compressed) verified.
- [ ] Twitter/X card tags (`summary_large_image`) set.
- [ ] Favicon pack, Apple touch icon, web manifest, and brand metadata consistent.

## Conversion Architecture & Trust `[HIGH]`

- [ ] Above-the-fold value proposition answers **What / Who for / Why better** within 5 seconds with one dominant primary CTA.
- [ ] Social proof (verified customer logos, quantified outcomes, case studies, security/compliance badges—never fabricated!) supports the CTA.
- [ ] Clear pricing/plan expectations, friction-reducing microcopy ("No credit card required" only if true), and FAQ addressing real objections.
- [ ] Lead-capture forms request minimal fields, validate inline, protect against spam/abuse (rate limit + honeypot/Turnstile), and confirm submission cleanly.
- [ ] Privacy-respecting analytics & conversion events fire accurately (gated by cookie consent where GDPR/ePrivacy applies).

## Quality & Resilience `[HIGH]`

- [ ] Core Web Vitals green on mobile (`LCP <= 2.5s`, `INP <= 200ms`, `CLS <= 0.1`).
- [ ] Zero broken internal/external links, missing images, or placeholder copy.
- [ ] Legal footer links live (Privacy Policy, Terms of Service, Cookie Preferences, Contact/Company Info).
- [ ] Custom `404` page keeps navigation and recovery CTA intact.
