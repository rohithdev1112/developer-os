# High-Conversion Landing Pages Engineering Specification

> **Scope:** Campaign, product-launch, SaaS signup, lead-gen, and paid-acquisition landing pages — conversion engineering, speed budgets, A/B experimentation, attribution, fraud defense, and UX rigor.  
> **Companion Specs:** [business-websites.md](./business-websites.md) · [rate-limiting.md](../backend/rate-limiting.md)

---

## 1. Conversion Architecture & Page Anatomy

Every high-converting landing page answers 5 buyer questions in under 8 seconds above the fold and builds progressive conviction down the page:

1. **Above-the-Fold Hero:** Clear outcome-oriented headline (who + value + differentiator), crisp 1–2 line subhead, **one primary CTA** (high contrast, action verb), trust cue/micro-proof directly beneath (e.g., logo strip, rating, "No credit card required"), and sharp product visual / interactive preview.
2. **Social Proof & Authority:** Quantified customer outcomes, verifiable logos, realistic testimonials (role + company + specific metric — never generic fluff).
3. **Problem → Solution / Value Pillars:** Scannable alternating sections connecting buyer pain points to concrete capabilities.
4. **How It Works (3 Steps):** Removes perceived onboarding friction.
5. **Objection Handling & Risk Reversal:** Concise FAQ accordion, transparent pricing/tier anchor, guarantee/security/compliance badges, SLA/privacy reassurance.
6. **Final Conversion Band:** Focused repeat of the primary CTA — **zero** distracting global header/footer nav leakage on paid-ad campaign variants!

---

## 2. Radical Speed & Mobile-First Performance

Paid click traffic is predominantly mobile on variable 4G networks — every `+100 ms` of load delay erodes conversion rate and increases ad CPC (Quality Score penalty):

- **LCP target:** `<= 1.5 s` (hard fail `> 2.2 s`).
- **JS budget:** `<= 80–120 KB` gzipped total on initial route. Ship static HTML/CSS; avoid loading massive UI/chart/animation bundles just for a marketing page.
- **No render-blocking hero video/WebGL:** Show crisp AVIF/WebP hero poster immediately; progressively enhance subtle motion/3D *after* first paint and disable heavy effects on `prefers-reduced-motion`, low-power devices, or Save-Data mode.
- **GPU-composited motion only:** Animate exclusively `transform` and `opacity` (spring/ease-out, `<= 300–500 ms`, never janky scroll-jacking that blocks thumb scrolling on mobile!).

---

## 3. Attribution, Tracking & Form Integrity

### UTM & Attribution Persistence (Privacy-Compliant)
- Capture `utm_source`, `utm_medium`, `utm_campaign`, `utm_term`, `utm_content`, `gclid`/`fbclid`/`msclkid`, `referrer`, and `landing_path` on entry into bounded session storage (or consent-gated first-party cookie) — sanitize length/chars (max 128 chars each) before submitting alongside the lead/signup.
- Preserve **first-touch** and **last-touch** attribution fields on the persisted `leads` / `signups` DB row for honest CAC/ROAS reporting.
- **Server-side conversion events:** Fire conversion events (e.g., Meta CAPI, Google Enhanced Conversions) **from the backend after DB commit** with a shared `event_id` deduplication key (and hashed SHA-256 normalized email only when user consented!) so ad-blockers never blind attribution and double-firing never inflates ROAS.

### Frictionless, Abuse-Proof Conversion Forms
- Ask the **minimum viable fields** (email alone, or name + work email + single qualifier). Multi-step progressive disclosure forms boost completion for high-intent B2B demos.
- Native HTML attributes (`type="email"`, `autocomplete="email"`, `inputMode="tel"`) for instant mobile keyboards; inline client + server Zod validation with accessible `aria-invalid` / `aria-describedby` errors.
- **Disable submit + show spinner** on submit + attach idempotency token so frantic double-taps on mobile never create duplicate leads/charges.
- Server-side Turnstile verification + Redis rate limiting + durable PostgreSQL write **before** sending confirmation email or firing Slack/CRM webhooks.
- Show an explicit **thank-you state** (or dedicated `/thank-you` route when tracking requires) with clear next-step expectation ("We'll respond within 2 business hours" or immediate embedded calendar booking).

---

## 4. Experimentation & A/B Testing (Zero Flicker)

- Assign experiment variants **at the edge / server middleware** (consistent hashed bucketing cookie + `Vary` or variant-specific cached path) — **never** client-side JS swapping headlines after mount (causes CLS/flicker and corrupts data!).
- Log exposure event (`experiment_key`, `variant`, `session_id`) only when the user actually reaches the tested surface.
- Require **pre-calculated minimum sample size** and full weekly cycle before calling winners; pair primary conversion rate with **guardrail metrics** (bounce rate, LCP, lead-to-qualified-opportunity rate — a clickbait headline increases cheap form fills while tanking actual revenue!).
- Clean up losing experiment flags and dead CSS/components immediately after rollout.

---

## 5. Accessibility, Security & Failure Modes

| Failure Mode | Mitigation |
|---|---|
| Client-side A/B tool causes massive CLS/flicker | Edge/server variant routing with zero-JS swap. |
| Paid campaign ad-spend wasted on broken form | Synthetic end-to-end canary submitting a tagged test lead every 15 min + P1 alert on failure! |
| Script bloat from 12 marketing pixels tanks LCP | Load non-essential pixels after consent + defer/partytown; audit third-party JS monthly. |
| Open redirect via `?next=` / `?redirect=` after signup | Validate redirect targets strictly against relative single-slash paths or host allow-list. |
| Fake/bot leads poison ad algorithm feedback loop | Turnstile + honeypot + qualify leads server-side before firing CAPI conversion event. |
| Unreadable hero copy over background media | Enforce scrim/gradient overlay guaranteeing WCAG 2.2 AA `>= 4.5:1` contrast across all viewports. |
