# Frontend Performance Standards

> **Scope:** Core Web Vitals budgets, JS bundle hygiene, RSC streaming, image/font optimization, rendering efficiency, virtualization, and empirical profiling rules.  
> **Companion:** [nextjs-standards.md](./nextjs-standards.md), [caching-data-fetching.md](./caching-data-fetching.md), [animations.md](./animations.md), [react-standards.md](./react-standards.md).

---

## 1. Core Web Vitals & Performance Budgets

Measure real-user telemetry (RUM via `useReportWebVitals` / OpenTelemetry) at the **p75** percentile alongside CI Lighthouse checks:

| Metric | Target (Good) | Primary Levers |
|---|---|---|
| **LCP** (Largest Contentful Paint) | **<= 2.5s** | Stream RSC, `priority` on hero `<Image>`, avoid client fetch waterfalls, inline critical fonts |
| **INP** (Interaction to Next Paint) | **<= 200ms** | Minimize main-thread blocking JS, `startTransition`, virtualize long lists, debounce expensive work |
| **CLS** (Cumulative Layout Shift) | **<= 0.1** (target `0`) | Explicit image dimensions/`aspect-*`, geometry-matched skeletons, `next/font` metric overrides |
| **TTFB** (Time to First Byte) | **<= 800ms** | Parallel DB queries, edge/CDN caching for public routes, streaming `<Suspense>` |
| **Initial Route JS** (gzipped) | Target **<= 150–200 KB** | Keep `'use client'` at leaves, lazy-load heavy libs, audit bundle per PR |

---

## 2. JavaScript Bundle Hygiene

1. **Audit before shipping:** run bundle analysis (`@next/bundle-analyzer` or `next experimental-analyze`) on significant feature PRs and before releases.
2. **Code-split heavy client-only modules** with `next/dynamic`: rich text editors (TipTap/Monaco), PDF viewers, charting suites, mapping SDKs, CSV/XLSX generators, and 3D WebGL/R3F canvases.
3. **Avoid bloated legacy libraries:**
   - Replace `moment` (300 KB+) with `Intl.DateTimeFormat` / `date-fns` / Temporal polyfill.
   - Replace full `lodash` default imports with native JS or targeted subpath imports.
   - Move heavy Markdown/syntax highlighting/PDF generation strictly to **Server Components** or server workers.
4. **Configure `optimizePackageImports`** in `next.config.ts` for icon and utility barrels (`lucide-react`, `date-fns`, `@radix-ui/*`).
5. **Prefetch thoughtfully:** disable aggressive Next.js `<Link prefetch={false}>` inside huge paginated tables (100+ links) to avoid saturating client bandwidth and server capacity.

---

## 3. Images, Fonts & Media

- **Images:** always use `next/image` (configured with strict `images.remotePatterns` allowlist) providing explicit `width`/`height` or `fill` + parent `aspect-*` + accurate `sizes`.
  - Set `priority` (or `fetchPriority="high"`) on the **single** above-the-fold LCP hero image **only**—never slap `priority` on every card image.
  - Serve modern formats (AVIF/WebP) with responsive srcset generation.
  - Lazy-load below-the-fold images (default behavior) and video embeds (facade pattern for YouTube/Vimeo embeds).
- **Fonts:** load via `next/font/google` or `next/font/local` (self-hosted at build time, zero external DNS/CLS flicker). Subset strictly to needed scripts/weights (`latin`, variable font when smaller than 4 static weights).

---

## 4. React Rendering Efficiency

- **Measure before memoizing:** profile slow interactions with React DevTools Profiler before adding `useMemo`/`useCallback`/`React.memo` blindly.
- **Push state down:** isolate rapidly changing state (search input, timer, hover highlight, live slider) into a small child component instead of re-rendering an entire page tree.
- **Virtualize large collections:** any list or table displaying **> 100–200** DOM-heavy rows must use windowing/virtualization (`@tanstack/react-virtual`) combined with server-side cursor pagination.
- **Offload expensive client CPU work:** heavy CSV parsing, image resizing, or cryptographic hashing on large client blobs belongs in a **Web Worker** (or server), never blocking the main UI thread.
- **Keep third-party scripts off the critical path:** load analytics/support widgets via `next/script` with `strategy="afterInteractive"` or `"lazyOnload"` (and consent gating).

---

## 5. Memory Leak Prevention

- Clean up every `addEventListener`, `setInterval`, `IntersectionObserver`, `ResizeObserver`, `BroadcastChannel`, WebSocket, and `URL.createObjectURL()`.
- Dispose WebGL / Three.js geometries, materials, textures, and renderers on unmount.
- Avoid unbounded module-level arrays/Maps accumulating session telemetry or request logs.

---

## 6. Anti-Patterns (Review Rejections)

- Marking top-level pages `'use client'` and shipping entire data-formatting/Markdown libraries to the browser.
- Using unoptimized `<img>` tags for hero/product photos without width/height/sizes (hurts LCP & CLS).
- Rendering 2,000+ table rows directly into the DOM without pagination or virtualization.
- Sequential `await` waterfalls inside Server Components instead of `Promise.all` / `<Suspense>`.
- Putting `priority` on every image in a grid.
- Importing `moment`, full `lodash`, or entire icon barrels.
- Prematurely wrapping trivial primitives in `useMemo`/`useCallback` without profiling evidence.
