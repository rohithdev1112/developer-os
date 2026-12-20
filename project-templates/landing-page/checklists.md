# Landing Page Production Checklists

> **Template ID:** `landing-page`  
> **Companion Checklists:** [seo-landing-page.md](../../checklists/seo-landing-page.md) · [performance-web.md](../../checklists/performance-web.md) · [accessibility-wcag.md](../../checklists/accessibility-wcag.md) · [production-launch.md](../../checklists/production-launch.md)

---

## 1. Dependency Checklist

- [ ] Node.js LTS pinned in `.nvmrc` and package manager lockfile installed with frozen lockfile in CI.
- [ ] Initial route JS dependencies strictly budgeted to `<= 80–120 KB` gzipped (no bloated chart/UI/animation bundles on landing routes).
- [ ] Third-party marketing pixels inventoried, deferred/offloaded behind consent, and scheduled for monthly weight audit.
- [ ] Zero critical/high vulnerabilities reported by `dependency-audit.yml`.
- [ ] Losing experiment packages, unused assets, and dead CSS pruned promptly after test conclusion.

## 2. Security Checklist

- [ ] `?next=` / `?redirect=` post-conversion targets validated strictly against relative single-slash paths or explicit host allow-list (open-redirect safe).
- [ ] All query/UTM parameters sanitized, bounded (`<= 128` chars, control chars stripped), and never echoed raw into HTML (reflected XSS safe).
- [ ] Server-side Turnstile verification, hidden screen-reader-safe honeypot, and Redis IP/email rate limiting run **before** conversion acceptance and CAPI dispatch.
- [ ] Conversion endpoints attach and enforce idempotency tokens so rapid double-taps cannot create duplicate leads or double-counted ad events.
- [ ] Backend CAPI / Enhanced Conversions payloads hash normalized emails (SHA-256) and transmit **only** when applicable user consent is granted.
- [ ] Synthetic canary endpoint (`/api/canary`) authenticated with `CANARY_SECRET_TOKEN`, tagged `canary_synthetic_check`, and excluded from ROAS/CRM spam.
- [ ] Security headers enforced: strict CSP, HSTS, `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy`.
- [ ] All ad-network tokens (Meta CAPI, Google Ads), CRM webhook secrets, Turnstile secret, and DB/Redis creds kept strictly server-side (never `NEXT_PUBLIC_*`).

## 3. Performance Checklist

- [ ] Mobile p75 targets verified (4G throttled lab & field): `LCP <= 1.5 s` (hard fail `> 2.2 s`), `INP <= 150 ms`, `CLS <= 0.05`.
- [ ] Initial route client JS bundle stays `<= 80–120 KB` gzipped.
- [ ] Above-the-fold hero serves a crisp preloaded AVIF/WebP poster immediately — zero render-blocking hero video or WebGL.
- [ ] Subtle motion/3D progressively enhances *after* first paint and disables under `prefers-reduced-motion`, low-power mode, or Save-Data headers.
- [ ] Animations use exclusively GPU-composited `transform` and `opacity` (`<= 300–500 ms`); zero scroll-jacking blocking mobile thumb scrolling.
- [ ] Variant HTML served from CDN edge cache with variant-aware cache keys (`Vary` / rewritten path) and minimal dynamic compute.
- [ ] Hero text over background media guarantees WCAG 2.2 AA `>= 4.5:1` contrast via scrims/gradients across all breakpoints.

## 4. Testing Checklist

- [ ] TypeScript strict typecheck (`tsc --noEmit`), ESLint, and unit tests pass across bucketing determinism, UTM truncation, redirect allow-list, and `event_id` dedup.
- [ ] Edge A/B routing tests verify sticky variant cookie, proper cache variance, zero layout shift/flicker on load, and exposure logging only when rendered.
- [ ] Attribution & CAPI integration tests verify first-touch/last-touch DB persistence, shared `event_id` deduplication across retries, and suppression when consent is denied or lead fails qualification.
- [ ] Form UX tests verify native mobile keyboards (`type="email"`, `inputMode="tel"`, `autocomplete`), accessible errors (`aria-invalid`/`aria-describedby`), disabled loading button, double-tap idempotency, and `/thank-you` transition.
- [ ] Adversarial security tests cover open-redirect payloads on `?next=`, reflected XSS via UTM values, invalid Turnstile, honeypot trip, and `429` rate limit.
- [ ] Accessibility audit (axe-core + keyboard navigation + contrast scrims + `prefers-reduced-motion`) passes across mobile and desktop viewports.
- [ ] Live canary smoke test confirmed writing tagged row cleanly while bypassing CRM alerts and CAPI dispatch.

## 5. Deployment Checklist

- [ ] Hardened non-root Docker image built from [nextjs.Dockerfile](../../docker/nextjs.Dockerfile) and scanned in CI (`docker-build.yml`, `security-scan.yml`).
- [ ] Database migrations (`conversions`, `exposures`, `capi_outbox`) deployed reversibly before traffic cutover.
- [ ] Synthetic end-to-end conversion canary scheduled every **15 minutes** with P1 alerting wired and tested before paid ad spend starts.
- [ ] Pre-calculated sample size, full weekly cycle rule, and guardrail metrics (bounce rate, LCP, lead-to-qualified rate) documented in active experiment brief.
- [ ] Dedicated `/thank-you` route (or inline state) states explicit next-step expectation (response SLA or immediate scheduler embed).
- [ ] Paid-ad campaign routes verified free of distracting global header/footer nav leakage.
- [ ] Ad platform test event verification completed (Meta Events Manager / Google Ads test ping) confirming `event_id` dedup works cleanly.
- [ ] Immediate rollback and ad-pause runbook verified with growth & on-call owners.

## 6. Documentation Checklist

- [ ] Target repo `README.md` documents funnel setup, edge A/B registry, attribution keys, CAPI testing, and canary triage.
- [ ] `.env.example` synchronized with every public, server-only, CAPI, and canary variable (placeholders only).
- [ ] Active experiment sheet documents hypothesis, variants, primary + guardrail metrics, sample size, start date, and cleanup owner.
- [ ] `.ai/memory/project-standards.md` populated with campaign goals, CAPI destinations, external skill registry refs, and ADRs.
- [ ] Runbook covers P1 canary failure triage, pausing ad campaigns, CAPI outbox replay, and winning-variant promotion/cleanup.

## 7. Definition of Done Checklist

- [ ] Acceptance criteria met with minimal, surgical diffs and zero unverified claims, fake urgency timers, or dead experiment code.
- [ ] All CI checks green (`typecheck`, `lint`, `test`, `build`, bundle budget, mobile Lighthouse CI, axe-core, `security-scan`, `dependency-audit`).
- [ ] Peer code review completed against [landing-pages.md](../../stack-standards/domains/landing-pages.md) Section 7 checklist.
- [ ] End-to-end attribution, idempotency, consent gating, and CAPI dedup validated in staging.
- [ ] 15-minute synthetic canary passing in production with P1 alerting active prior to scaling paid acquisition traffic.
