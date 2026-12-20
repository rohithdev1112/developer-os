# Next.js App Router Page Specification: `<PageName>`

> **Route File:** `src/app/(app)/<segment>/page.tsx`  
> **Rendering Strategy:** Dynamic RSC (`no-store`) | Revalidated ISR (`revalidate = N`) | Static SSG  
> **Auth Requirement:** Authenticated (`<permission>`) | Public  
> **SEO Indexing:** `index, follow` | `noindex, nofollow`

---

## 1. Server vs. Client Boundary

- **`page.tsx` (Server Component):** Reads validated `searchParams`, checks session/permission on the server, fetches initial data, renders layout shell + `<Suspense>` boundaries.
- **Interactive Client Islands (`'use client'`):** Kept as leaf components (forms, data table sorting, modals, 3D canvases). Never mark an entire page `'use client'` solely for a single hook.

---

## 2. Companion App Router Files

| File | Responsibility |
|---|---|
| `page.tsx` | Route entry, `generateMetadata()`, auth gate, initial data load |
| `loading.tsx` | Instant streaming skeleton matching page geometry |
| `error.tsx` | `'use client'` route-level error boundary with safe retry (`reset()`) and `digest` reference |
| `not-found.tsx` | Branded 404 UI with recovery navigation |

---

## 3. Metadata & SEO Contract

- Unique `<title>` (`<= 60` chars) and `<meta name="description">` (`<= 160` chars).
- Canonical URL defined cleanly for public/marketing pages.
- Open Graph (`og:title`, `og:description`, `og:image` `1200x630`) + Twitter Card metadata.
- Structured data (`JSON-LD`) serialized safely if public SEO page.
- Authenticated / tenant dashboard routes explicitly set `robots: { index: false, follow: false }`.

---

## 4. Performance & Core Web Vitals Budget

- **LCP:** `< 2.5s` (mark hero image with `priority`, reserve aspect ratio, avoid client-side data waterfalls).
- **CLS:** `< 0.1` (explicit dimensions on images/avatars, matched skeletons).
- **INP:** `< 200ms` (split heavy client bundles via `next/dynamic`, debounce search inputs).
- **Bundle Budget:** Flag any client chunk increase `> 25 KB` gzipped.

---

## 5. Verification Checklist

- [ ] Direct navigation without session redirects cleanly (no flash of protected content).
- [ ] Missing permission renders `403` state without leaking existence of other tenants' resources.
- [ ] Invalid `searchParams` fall back safely via Zod parsing (never unhandled throw).
- [ ] Works cleanly at `375px`, `768px`, `1280px`, and `1440px` viewports.
