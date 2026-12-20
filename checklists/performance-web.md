# Web Performance Checklist (Core Web Vitals)

Run before launching or after significant frontend, media, or third-party script changes.

---

## Core Web Vitals Targets (Field p75) `[BLOCKER]`

- [ ] **LCP (Largest Contentful Paint):** `<= 2.5 s` on mobile 4G.
- [ ] **INP (Interaction to Next Paint):** `<= 200 ms`.
- [ ] **CLS (Cumulative Layout Shift):** `<= 0.1`.
- [ ] **TTFB (Time to First Byte):** `<= 800 ms` (target `< 200 ms` for CDN/edge-cached pages).

## Rendering, Bundles & JS Execution `[HIGH]`

- [ ] Heavy client libraries (charts, rich-text editors, PDF viewers, maps, Three.js/R3F) loaded via dynamic import (`next/dynamic` / `React.lazy`) out of initial critical bundle.
- [ ] Next.js Server Components used by default; `'use client'` pushed to small interactive leaf components.
- [ ] Long lists/tables (`> 100` rows) paginated server-side or virtualized.
- [ ] Search/filter inputs debounced; expensive derived transforms guarded where profiler proves impact.
- [ ] Bundle analyzer inspected on major releases; no accidentally bundled full icon packs, locale dumps, or server SDKs.
- [ ] Third-party analytics/chat/pixels loaded asynchronously/deferred after interaction or idle with explicit consent & CSP gating.

## Images, Fonts & Media `[HIGH]`

- [ ] Hero/LCP image uses `next/image` with `priority` (or `<link rel="preload">`), proper `sizes`, WebP/AVIF format, and **never** lazy-loaded.
- [ ] Below-the-fold images lazy-loaded with explicit `width`/`height` or `aspect-ratio` (prevents CLS).
- [ ] Fonts self-hosted (`next/font`) with subsetting, `woff2`, `font-display: swap`, and fallback size-adjust metrics.
- [ ] Video assets avoid massive auto-playing unoptimized MP4s; poster frame provided and muted/respects `prefers-reduced-motion` / `Save-Data`.

## Caching, Network & Backend Support `[STANDARD]`

- [ ] Static hashed assets served from CDN with `Cache-Control: public, max-age=31536000, immutable`.
- [ ] Brotli/Gzip enabled for HTML/CSS/JS/JSON/SVG at edge.
- [ ] Public marketing pages use SSG/ISR or edge caching with explicit invalidation hooks.
- [ ] API waterfalls eliminated (parallel `Promise.all` / server prefetching rather than chained client `useEffect` fetches).
- [ ] Real User Monitoring (RUM / Web Vitals) reporting to observability backend in production.
