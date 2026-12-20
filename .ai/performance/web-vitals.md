# Performance: Core Web Vitals (LCP, INP, CLS & TTFB)

> **Purpose:** Engineering standards, root-cause fixes, and CI/RUM governance for Google Core Web Vitals across modern web apps (Next.js App Router, React, SSR/CSR sites).  
> **Companions:** [README.md](./README.md), [react-rendering.md](./react-rendering.md), [caching-strategies.md](./caching-strategies.md).

---

## 1. Metric Targets (75th Percentile Real User Monitoring)

| Metric | Good | Needs Improvement | Poor | Measures |
|---|---|---|---|---|
| **LCP** (Largest Contentful Paint) | `<= 2.5s` | `2.5–4.0s` | `> 4.0s` | Above-the-fold primary visual readiness |
| **INP** (Interaction to Next Paint) | `<= 200ms` | `200–500ms` | `> 500ms` | Worst-case input responsiveness across full session |
| **CLS** (Cumulative Layout Shift) | `<= 0.10` | `0.10–0.25` | `> 0.25` | Visual stability during load & interaction |
| **TTFB** (Time to First Byte) | `<= 800ms` | `800ms–1.8s` | `> 1.8s` | Edge/origin HTML generation latency |

---

## 2. LCP Playbook (Sub-2.5s Always)

Break LCP into four sub-parts (**TTFB + Resource Load Delay + Resource Load Duration + Element Render Delay**):

- **Never lazy-load the LCP image.** Set `loading="eager"` and `fetchpriority="high"` (`priority` prop in Next.js `Image`). Remove `decoding="async"` if it defers first hero paint.
- **Serve modern formats & exact responsive widths:** AVIF / WebP via CDN (`srcset` + `sizes`). Never serve a 4000px hero banner to a 390px phone.
- **Eliminate render-blocking CSS/JS:** Inline critical styles (handled automatically by Next.js/Vite extraction); mark third-party scripts `defer`/`async` or load via idle facade.
- **Preload the exact hero resource & primary WOFF2 font subset** (`<link rel="preload" as="font" type="font/woff2" crossorigin>`). Restrict to 1–2 font weights above the fold.
- **Avoid CSR waterfalls for hero content:** Stream HTML from SSR/RSC or prefetch critical API data on the server so hero markup arrives in the initial response.

---

## 3. INP Playbook (Sub-200ms Responsiveness)

Every interaction has three phases: **Input Delay + Processing Duration + Presentation Delay**.

- **Break up Long Tasks (`> 50ms`)** on the main thread: yield via `scheduler.yield()` (with `setTimeout(0)` fallback) during heavy loops, CSV parsing, or large table filtering.
- **Use React concurrent transitions (`startTransition` / `useDeferredValue`)** for non-urgent UI updates (search result grids, filter recalculations) so keystrokes paint immediately.
- **Keep DOM size lean:** Target `< 1,500` total DOM nodes (max depth `< 32`). Virtualize tables/lists > 100 rows (`@tanstack/react-virtual`).
- **Audit third-party tags ruthlessly:** Chat widgets, session replay, tag managers, and ad scripts are the #1 cause of 400ms+ Input Delay. Load lazily after user interaction or first idle window; move analytics forwarding server-side where feasible.
- **Offload heavy CPU work** (JSON diffing, encryption, PDF/image processing, regex over large docs) to **Web Workers**.

---

## 4. CLS Playbook (Near-Zero Layout Shift)

- **Always reserve intrinsic space** on images, videos, iframes, and ad/embed slots (`width` + `height` attributes or CSS `aspect-ratio`).
- **Match webfont fallback metrics:** Use `next/font` (`adjustFontFallback`) or explicit `size-adjust` / `ascent-override` / `descent-override` with `font-display: swap` (or `optional` for body text) so FOUT never reflows paragraphs.
- **Never inject dynamic banners/cookie bars above existing content** without reserved height; anchor transient notices via `position: fixed` or overlay bottom sheets.
- **Animate `transform` and `opacity` only** — never animate `top`, `left`, `height`, or `margin`, which trigger layout recalculation and contribute to unexpected shifts.

---

## 5. Measurement & CI Governance

- **Field Data (Source of Truth):** Collect real `web-vitals` (`onLCP`, `onINP`, `onCLS`, `onTTFB` + attribution build!) forwarded to your telemetry backend, segmented by route template, device class, and network type.
- **Lab Data (PR Gate):** Run **Lighthouse CI** (`@lhci/cli`) against production builds with mobile throttling on top 3–5 representative routes (home, listing, detail, checkout). Note: lab TBT proxies INP but never replaces real-user INP telemetry.
- **Initial JS Bundle Budget (gzipped):** Marketing/public landing pages `<= 150 KB` JS; interactive SaaS app shell `<= 250 KB` initial route JS (code-split heavy charts, editors, and 3D canvases).
