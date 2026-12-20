# High-Conversion Landing Page & Marketing UX Specification

> **Scope:** Editorial hierarchy, conversion architecture, pricing psychology, trust patterns, and Core Web Vitals performance aligned with [UI UX Pro Max Skills](../skills/ui-ux-pro-max-skills.md) and [Emilkowalski Motion Skills](../skills/emilkowalski-skills.md).  
> **Companion:** [typography.md](./typography.md) · [color-contrast.md](./color-contrast.md) · [responsive-design.md](./responsive-design.md)

---

## 1. Conversion Architecture & Above-the-Fold Contract (`MUST`)

A visitor must answer three questions within **5 seconds** without scrolling:
1. **What is this?** (Concrete value proposition — specific outcome & audience, zero vague buzzwords like *"Next-gen AI synergy"*.)
2. **Who is it for / why trust it?** (Subhead + credible proof point, logo strip, metric, or product preview.)
3. **What do I do next?** (One unmistakable primary CTA + optional low-friction secondary CTA.)

### Recommended Section Cadence (B2B SaaS / Business Site)
1. **Navigation bar:** Logo · 3–5 concise nav links · `Sign in` · Primary CTA (single line, sticky with crisp solid/blurred surface on scroll).
2. **Hero section:** Eyebrow (optional concise category) → `H1` (`clamp` display, `<= 10–12` words, `text-wrap: balance`) → 1–2 line lead copy → Primary CTA + Secondary CTA + micro risk-reversal (`No credit card required · Free 14-day trial`) → **High-fidelity product UI screenshot / interactive preview / optimized 3D hero** (with explicit `width`/`height` or `aspect-ratio` to lock CLS = 0).
3. **Social proof bar:** Real customer logos (monochrome muted SVG, balanced optical height) or verified operational metrics.
4. **Problem → Outcome pillars (3 max or alternating feature bands):** Authentic annotated product UI showing real workflows — **not** 6 identical icon-box cards of equal weight.
5. **Deep-dive / Interactive workflow proof:** Tabbed feature tour, before/after comparison, or code/API preview matching buyer persona.
6. **Customer proof / Case studies:** Specific named quotes (name, role, company, concrete metric achieved) — never fabricated testimonials.
7. **Pricing / Engagement tiers:** Clear comparison (see Section 3).
8. **FAQ / Objection handling:** Concise `<details>`/accordion addressing security, migration, contracts, billing, compliance.
9. **Final CTA band:** Restate core value + identical primary CTA.
10. **Footer:** Structured sitemap, legal/privacy links, status page, security/SOC 2 badge, contact.

---

## 2. Anti-Slop Design Rules (`MUST NOT`)

- **No generic purple/cyan neon glow gradients** on pitch-black cards for serious B2B, legal, medical, industrial, or financial brands. Choose palette, photography, and typography anchored to the actual domain.
- **No cookie-cutter card grids** where every section is 3 identical bordered boxes with a Lucide icon in a rounded square. Vary section rhythm (full-bleed showcase, asymmetric 5/7 split, editorial list, interactive preview, table comparison).
- **No fake stats or placeholder stock smiling-handshakes.** If real metrics/logos aren't ready, use explicit structured product capability specs or architecture diagrams.
- **No scroll hijacking** or trapping users in horizontal scroll carousels that swallow vertical wheel events.
- **No auto-playing audio or intrusive popups/exit modals** firing within 3 seconds of page load.

---

## 3. Pricing Page Conversion Standards

- **Max 3–4 tiers**; visually elevate **1 recommended tier** (`Most Popular` / `Best for teams`) with crisp border + subtle badge (not garish rainbow borders).
- **Billing toggle:** `Monthly` vs `Annual (Save 20%)` with accessible `<button role="switch">` or segmented tab — update displayed unit price unambiguously (`$39/user/mo billed annually at $468/yr`).
- **Per-tier scannability:** Name → 1-line audience fit → Large `tabular-nums` price → Primary CTA → 5–7 **differentiating** bullets (`Everything in Starter, plus:` instead of repeating 20 identical checkboxes).
- **Comparison matrix below:** Sticky tier header row on scroll, grouped feature categories, explicit check/minus icons with `sr-only` text (`Included` / `Not included`), concise tooltip explanations for technical limits.
- **Transparent Enterprise tier:** Clear expectations (`Custom volume pricing`, `SSO/SAML`, `Dedicated SLA`, `Contact sales` — no deceptive `$0` fake price).

---

## 4. Form & CTA Micro-Copy Discipline

- **First-person / outcome-oriented CTAs:** `Start free trial`, `Book a 20-min demo`, `Get API key`, `Download spec sheet` — beat vague `Submit`, `Click here`, or `Learn more`.
- **Minimize lead-capture friction:** Ask only for fields needed to route/respond (`Work email` + optional `Company size` or `Message`). Every unnecessary required field measurably reduces conversion.
- **Inline trust signals next to forms:** Response SLA (`We reply within 1 business day`), privacy link, zero-spam promise.
- **Sticky mobile CTA bar** (long sales/product pages): subtle bottom bar keeping primary action reachable with thumb while respecting `env(safe-area-inset-bottom)`.

---

## 5. Core Web Vitals & Motion Discipline

| Metric | Target | Enforcement Rule |
|---|---|---|
| **LCP** | `<= 2.5s` (aim `< 1.8s`) | Hero headline and LCP image **visible immediately on SSR HTML** (`opacity: 1`). Never hide hero text behind JS animation libraries. Mark hero image `fetchPriority="high"` / `priority` and preload critical font. |
| **CLS** | `<= 0.1` (aim `< 0.02`) | Explicit `aspect-ratio` / `width` + `height` on all images, videos, embeds, and 3D canvases. Reserve space for dynamic banners/pricing numbers. |
| **INP** | `<= 200ms` | Code-split heavy interactive tours, charts, and 3D canvases (`dynamic(() => import(...))`, hydrate below fold on intersection). |

- **Scroll reveals:** Use subtle CSS/GPU transforms (`translateY(16px → 0)`) with `viewport={{ once: true, amount: 0.2 }}` **only below the fold**. Never re-hide scrolled content when scrolling back up.
- Respect `prefers-reduced-motion: reduce` globally.

---

## 6. SEO, Metadata & Verification Checklist

- [ ] Exactly one `<h1>` per page; semantic heading outline (`h1` → `h2` → `h3`), landmark tags (`<header>`, `<nav>`, `<main>`, `<footer>`).
- [ ] Open Graph + Twitter Card image (`1200x630`), canonical URL, descriptive `<title>` + `<meta name="description">`, JSON-LD structured data (`Organization`, `Product`, `FAQPage`) where applicable.
- [ ] Hero LCP image/text renders immediately with zero `opacity: 0` flash; WebP/AVIF optimized with responsive `srcset`.
- [ ] Pricing toggle updates numbers cleanly with `tabular-nums` and zero layout jump.
- [ ] Verified at `375px` mobile, `768px` tablet, `1280px` laptop, `1440px` desktop.
