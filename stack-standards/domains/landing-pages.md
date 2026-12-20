# Landing Pages Domain Stack Standard

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [README.md](../../.ai/standards/README.md).  
> **Canonical Domain Specs:** [landing-pages.md](../../.ai/domains/landing-pages.md) · [landing-page-conversion.md](../../.ai/ui-ux/landing-page-conversion.md) · [seo-landing-page.md](../../checklists/seo-landing-page.md) · [performance-web.md](../../checklists/performance-web.md)  
> **Scope:** Single-page campaign, product-launch, waitlist, SaaS signup, and paid-acquisition landing pages — conversion hierarchy, ultra-fast mobile budgets, zero-flicker edge A/B experimentation, UTM/click-ID attribution, server-side conversion APIs, and abuse-proof conversion capture. For multi-page brand/CMS/case-study websites, use [business-portfolio.md](./business-portfolio.md).

---

## 1. Folder Structure

```text
landing-pages/src/
├── middleware/                 # Edge A/B variant bucketing, geo/consent flags, header policies
├── app/
│   ├── (campaigns)/[slug]/     # Focused single-page campaign routes (zero distracting nav chrome)
│   └── thank-you/              # Dedicated post-conversion route with next-step CTA / calendar embed
├── sections/
│   ├── hero/                   # Above-the-fold headline, subhead, primary CTA, micro-proof, poster visual
│   ├── social-proof/           # Quantified outcomes, verified logos, role-attributed testimonials
│   ├── value-pillars/          # Pain-to-solution scannable alternating blocks
│   ├── how-it-works/           # Three-step low-friction onboarding sequence
│   ├── risk-reversal/          # FAQ accordion, pricing anchor, compliance/guarantee badges
│   └── final-cta/              # Focused conversion close repeating the single primary action
├── modules/
│   ├── experiments/            # Edge variant registry, consistent hashing, exposure event logger
│   ├── attribution/            # Bounded UTM/referrer/click-ID capture (first-touch & last-touch)
│   ├── conversion/             # Minimal progressive-disclosure form, idempotency, DB-first submit
│   └── capi-dispatch/          # Backend-only server-side ad conversion dispatch with event dedup
└── lib/                        # Redirect allow-list validator, Turnstile verifier, rate limiter
```

- Isolate each campaign's copy, experiment definitions, and conversion schema so retiring losing experiments leaves zero dead code in shared layouts.
- Defer base layout conventions to [folder-structure.md](../../.ai/standards/folder-structure.md).

---

## 2. Naming Convention

| Artifact | Convention | Example Pattern |
|---|---|---|
| Campaign routes | Short `kebab-case` intent slug | `/lp/zero-downtime-migrations`, `/launch/v2` |
| Experiment keys | `exp_<page>_<hypothesis>_<YYYYQN>` | `exp_signup_hero_cta_2026q1` |
| Variant IDs | Explicit control + descriptive treatment | `control`, `variant_short_form`, `variant_video_poster` |
| Attribution fields | Standard UTM & click-ID keys (bounded) | `utm_source`, `utm_medium`, `utm_campaign`, `gclid`, `fbclid`, `msclkid` |
| Conversion events | `snake_case` funnel milestone + shared `event_id` | `hero_cta_clicked`, `lead_converted`, `demo_booked` |
| Canary tags | Reserved synthetic identifier excluded from ROAS | `canary_synthetic_check` |

- Defer shared naming rules to [naming.md](../../.ai/standards/naming.md).

---

## 3. Architecture

- **Five-second conversion hierarchy:** Above the fold `MUST` answer who the offer serves, the concrete outcome, the differentiator, one unmistakable primary CTA, and immediate trust proof without requiring scrolling. Paid-ad variants `MUST` omit distracting global header/footer navigation links that leak traffic away from conversion.
- **Progressive conviction flow:** Sequence sections deliberately: Hero -> Social Proof & Authority -> Problem/Solution Value Pillars -> 3-Step How It Works -> Objection Handling & Risk Reversal (FAQ/pricing/guarantees) -> Final Conversion Band.
- **Zero-flicker edge A/B experimentation:** Assign experiment variants exclusively at the edge or server middleware using consistent hashed bucketing cookies and variant-aware cache keys — never swap headlines/CTAs in client-side JS after mount. Log exposure events only when the user actually reaches the tested surface.
- **Guardrail-paired experiment evaluation:** Pre-calculate minimum sample size and run full weekly cycles before declaring winners. Pair primary conversion rate with guardrail metrics (bounce rate, LCP, lead-to-qualified-opportunity rate) to avoid optimizing for low-intent junk fills.
- **First-touch & last-touch attribution:** Capture `utm_*`, ad click IDs, `referrer`, and `landing_path` on entry with bounded character sanitization; store both first-touch and last-touch snapshots on the persisted lead/signup record.
- **Backend-only deduplicated conversion APIs:** Fire ad-network conversion events (CAPI / Enhanced Conversions) strictly server-side *after* durable DB commit using a shared `event_id` deduplication key so ad blockers never blind attribution and retries never double-count ROAS.
- **Clean experiment retirement:** Remove losing variants, flags, and orphaned CSS immediately once a winner ships.

---

## 4. Security Rules

- **Open-redirect protection:** Validate `?next=` / `?redirect=` post-conversion targets strictly against relative single-slash paths or an explicit host allow-list per [api-security.md](../../.ai/security/api-security.md).
- **Bot & ad-loop poisoning defense:** Verify Cloudflare Turnstile (or equivalent) server-side, add screen-reader-safe hidden honeypot fields, apply Redis IP/email rate limiting, and qualify leads server-side *before* firing CAPI conversion events so bot traffic cannot corrupt ad-bidding algorithms per [rate-limiting.md](../../.ai/security/rate-limiting.md).
- **Idempotent double-tap prevention:** Attach an idempotency token, disable the submit button with loading feedback immediately on submit, and persist leads durably before firing confirmation emails or CRM webhooks.
- **Consent-compliant hashed attribution:** Hash normalized emails (SHA-256) and transmit ad-network conversion payloads only when the user has granted applicable consent; sanitize all attribution parameters (bounded max length, control chars stripped) prior to persistence or forwarding.
- **Strict input validation & XSS hygiene:** Validate form inputs on client and server with strict schemas, render zero untrusted query-string values directly into HTML (prevents reflected XSS), and enforce CSP/HSTS/`nosniff` headers per [xss.md](../../.ai/security/xss.md) and [headers.md](../../.ai/security/headers.md).
- **Canary endpoint isolation:** Authenticate or tag synthetic health-check submissions cleanly so they verify the funnel without triggering sales spam or inflating paid attribution metrics.

---

## 5. Performance Rules

- **Aggressive mobile-first budgets:** Target mobile p75 `LCP <= 1.5 s` (hard fail `> 2.2 s`), `INP <= 150 ms`, `CLS <= 0.05`, and initial route JS `<= 80–120 KB` gzipped so paid clicks on variable 4G networks never bounce or incur Quality Score penalties.
- **Poster-first hero media:** Serve a crisp preloaded AVIF/WebP hero poster immediately. Defer non-essential animations, video playback, or 3D canvases until after first paint and disable heavy effects under `prefers-reduced-motion`, low-power mode, or Save-Data headers.
- **GPU-composited motion only:** Animate exclusively `transform` and `opacity` with short interruptible transitions (`<= 300–500 ms`) per [motion-microinteractions.md](../../.ai/ui-ux/motion-microinteractions.md). Never use scroll-jacking that fights mobile thumb scrolling.
- **Third-party pixel discipline:** Defer non-essential marketing scripts behind consent and worker/partytown offloading where supported; audit pixel weight monthly to eliminate script bloat.
- **Edge static delivery:** Serve variant HTML from CDN edge caches with minimal dynamic compute per [performance-web.md](../../checklists/performance-web.md).

---

## 6. Testing Rules

- **Synthetic conversion canary:** Run an automated end-to-end canary every 15 minutes submitting a tagged synthetic lead through live production forms and verifying DB persistence; fire P1 alerts immediately on failure so ad spend never burns into a broken funnel.
- **Edge A/B routing tests:** Verify deterministic variant assignment, cookie persistence, cache variance (`Vary`/variant path separation), zero layout shift on variant render, and exposure firing only when rendered.
- **Attribution & CAPI dedup tests:** Verify first-touch/last-touch preservation, bounded query-param truncation, shared `event_id` deduplication across retries, and suppression of unconsented CAPI dispatches.
- **Form UX & validation tests:** Test mobile keyboards (`type="email"`, `inputMode="tel"`, `autocomplete`), accessible error states (`aria-invalid`/`aria-describedby`), rapid double-tap idempotency, and dedicated thank-you state transition.
- **Security adversarial tests:** Test open-redirect payloads on `?next=`, reflected XSS via UTM parameters, invalid CAPTCHA rejection, honeypot filtering, and rate-limit enforcement.
- **Contrast & reduced-motion tests:** Verify text overlays over hero media meet WCAG 2.2 AA (`>= 4.5:1`) via scrims/gradients across all viewports per [color-contrast.md](../../.ai/ui-ux/color-contrast.md).

---

## 7. Code Review Checklist

- [ ] Above-the-fold layout presents one clear outcome headline, crisp subhead, single primary CTA, and trust proof.
- [ ] Paid-ad campaign variant strips distracting top-level navigation leakage.
- [ ] Mobile LCP stays `<= 1.5 s` (hard limit `2.2 s`) with initial JS `<= 120 KB` gzipped and no blocking hero video/WebGL.
- [ ] A/B variant selection occurs at edge/server middleware with zero client-side text swap or CLS flicker.
- [ ] Attribution captures sanitized first/last-touch UTMs and click IDs with bounded lengths.
- [ ] Conversion events fire server-side after DB commit with shared `event_id` dedup and consent check.
- [ ] Form asks minimum viable fields, prevents double-submit with idempotency token, and displays clear thank-you expectation.
- [ ] Post-submit redirect parameters validate strictly against relative paths or host allow-list.
- [ ] Bot defense (Turnstile + honeypot + rate limit) executes server-side before CAPI dispatch.
- [ ] Hero copy over images/video guarantees `>= 4.5:1` contrast via overlay scrims across mobile and desktop breakpoints.

---

## 8. Common Mistakes

| Mistake | Conversion / Spend / Security Impact | Required Remediation |
|---|---|---|
| Client-side JS A/B testing swapping headlines | Massive CLS/flicker and corrupted experiment metrics | Assign variants at edge/server middleware |
| Leaving full corporate header nav on paid-ad pages | Distracted clicks tank paid ROAS | Strip global navigation on campaign variants |
| Unthrottled 10-field signup form on cold traffic | Severe mobile abandonment | Ask minimum viable fields or progressive multi-step |
| Loading a dozen tracking pixels synchronously | Bloated LCP and higher CPC from ad platforms | Gate via consent, defer/offload, audit monthly |
| Firing CAPI events before DB commit or on bot hits | Double-counted ROAS and poisoned ad bidding | Persist + verify + qualify before backend CAPI send |
| Unvalidated `?redirect=` or echoed UTM values | Open-redirect phishing or reflected XSS | Allow-list redirects and escape all query inputs |
| Running tests without guardrail metrics or sample math | False winners producing junk leads | Require sample calc, full week, and qualified-lead guardrail |
| Shipping without synthetic canary monitoring | Silent form outage burns thousands in ad spend | Run 15-min canary submission with P1 alerting |

---

## 9. AI Instructions

- **Read first:** Load [landing-pages.md](../../.ai/domains/landing-pages.md), [landing-page-conversion.md](../../.ai/ui-ux/landing-page-conversion.md), and [forms-ux.md](../../.ai/ui-ux/forms-ux.md) before modifying campaign landing pages.
- **Keep distinct from corporate sites:** Optimize single-page conversion hierarchy, mobile speed, zero-flicker edge A/B tests, and server-side attribution — route multi-page brand/CMS/case-study architecture to [business-portfolio.md](./business-portfolio.md).
- **Never hurt LCP or trust:** Do NOT introduce client-side headline swaps, render-blocking hero media, unverified testimonial claims, fake urgency timers, or unvalidated redirect params.
- **Confirm campaign inputs:** Ask before inventing pricing anchors, SLA response guarantees, conversion event names, ad-platform CAPI destinations, or consent jurisdictions.
- **Verify empirically:** Check bundle size, mobile LCP/CLS, edge variant stability, attribution persistence, double-submit idempotency, and contrast scrims.

---

## 10. Production Checklist

- [ ] Mobile p75 lab/field targets verified: `LCP <= 1.5 s` (max `2.2 s`), `INP <= 150 ms`, `CLS <= 0.05`, JS `<= 120 KB` gz.
- [ ] Synthetic end-to-end canary lead check scheduled every 15 min with P1 paging wired.
- [ ] Edge A/B variant bucketing, exposure tracking, and losing-variant cleanup runbook verified.
- [ ] First-touch/last-touch UTM & click-ID capture verified end-to-end into persisted DB rows and CRM sync.
- [ ] Server-side conversion APIs (CAPI/Enhanced Conversions) verified deduplicated and consent-gated.
- [ ] Turnstile server verification, honeypot, rate limiting, and open-redirect protection tested against adversarial inputs.
- [ ] Thank-you page/state displays clear next-step expectation (response SLA or embedded scheduler).
- [ ] WCAG 2.2 AA contrast (including scrims over media), keyboard navigation, and `prefers-reduced-motion` verified.
- [ ] Completed [seo-landing-page.md](../../checklists/seo-landing-page.md), [performance-web.md](../../checklists/performance-web.md), and [production-launch.md](../../checklists/production-launch.md).
