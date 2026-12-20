# Project Blueprint: High-Conversion Business Website & Landing Page

> **Stack:** Next.js App Router (SSG / ISR) or Astro, TypeScript strict, Tailwind CSS, Framer Motion / CSS transitions  
> **Priorities:** Conversion clarity, Core Web Vitals (`95+` Lighthouse), Technical SEO, WCAG 2.2 AA, security headers

---

## 1. Page Architecture & Conversion Flow

1. **Above-the-Fold Hero:** Clear value proposition (`<h1>`), concise supporting subheadline, single primary CTA + secondary low-friction CTA, crisp LCP hero visual (`priority`, explicit dimensions, AVIF/WebP).
2. **Social Proof Bar:** Verifiable customer logos, metrics, or certifications (never fabricated testimonials).
3. **Problem -> Solution / Capabilities:** Outcome-led sections with scannable hierarchy and subtle scroll-linked GPU-composited reveals.
4. **Interactive Demo / Case Study:** Lazy-loaded media or optional R3F 3D scene (`templates/three-d/scene-canvas-template.tsx`) with static fallback poster.
5. **Pricing / Engagement Model:** Transparent comparison cards with accessible toggle and clear FAQ accordion.
6. **Lead Capture / Contact CTA:** Minimal friction form with Zod validation, honeypot/turnstile anti-spam, server-side rate limiting, and explicit consent link.
7. **Footer:** Navigation, legal links (Privacy, Terms, Security), contact details, and accessible social icons.

---

## 2. Core Web Vitals & Performance Budget

| Metric | Target | Primary Tactics |
|---|---|---|
| **LCP** | `< 2.0s` | Static pre-render, preloaded hero image + `next/font`, zero hero client waterfall |
| **CLS** | `< 0.05` | Explicit `width`/`height` or `aspect-ratio` on all images, embeds, and skeletons |
| **INP** | `< 150ms` | Minimal client JS, dynamic-import heavy embeds/3D/chat widgets |
| **Total JS (initial)** | `< 120 KB` gz | Server Components by default; leaf `'use client'` islands only |

---

## 3. Technical SEO & Structured Data

- Semantic landmarks (`<header>`, `<nav>`, `<main>`, `<section>`, `<footer>`) and exactly one `<h1>` per page.
- Unique `<title>`, meta description, canonical URL, `robots.txt`, dynamic `sitemap.xml`.
- Open Graph (`1200x630` image) and Twitter Card tags per route.
- Validated JSON-LD structured data (`Organization`, `SoftwareApplication` / `Service`, `FAQPage`).
- Clean kebab-case URLs with `301` redirects configured for any renamed legacy paths.

---

## 4. Motion, Accessibility & Security

- **Motion:** Animate `transform` and `opacity` only; physics-based spring/ease-out micro-interactions (`<= 250ms` for controls); honor `prefers-reduced-motion: reduce`.
- **Accessibility:** WCAG 2.2 AA contrast (`>= 4.5:1`), visible focus rings, skip link, labeled form fields with `aria-invalid` error linkage.
- **Security:** Strict CSP headers (`templates/security/csp-headers-template.md`), validated form backend with rate limit & anti-spam, zero exposed secret keys, privacy-compliant analytics loaded conditionally.
