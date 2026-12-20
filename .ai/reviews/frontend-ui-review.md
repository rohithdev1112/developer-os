# Frontend & UI/UX Review Rubric

> **Purpose:** Audit React 19 / Next.js App Router / Tailwind / CSS changes for XSS safety, RSC boundaries, UI state completeness, WCAG 2.2 AA accessibility, Core Web Vitals, motion craft, and responsive fidelity.  
> **Enforced by:** [../agents/frontend.md](../agents/frontend.md), [../agents/ui-ux.md](../agents/ui-ux.md), and [../agents/reviewer.md](../agents/reviewer.md).

---

## 1. Security, RSC Boundaries & Data Integrity

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | `dangerouslySetInnerHTML`, `innerHTML`, `eval`, or unsanitized `href={userUrl}` (`javascript:` XSS) (`S8`) | Require React JSX escaping, URL protocol allowlist (`http:`/`https:`/`/`), strict `DOMPurify` only if required |
| `BLOCKER` | Secrets, admin keys, or internal tokens placed in `NEXT_PUBLIC_*` or leaked into Client Component props (`S12`) | Inspect `NEXT_PUBLIC_*` references and RSC → Client serialized props |
| `BLOCKER` | Tokens/JWTs stored in `localStorage`/`sessionStorage` (`S6`) or client-only RBAC hiding real unprotected API | Verify HttpOnly cookies + server-side authz backing every Server Action/API |
| `HIGH` | Unvalidated external JSON cast with `as Type` or `any` leaking runtime crashes across UI | Verify Zod / generated OpenAPI schema validation at API layer |
| `HIGH` | Server Action missing authentication, authorization, tenant scope, or input validation | Treat every `'use server'` export as a public HTTP endpoint |
| `MEDIUM` | Root layout or data-heavy page unnecessarily marked `'use client'` | Push `'use client'` down to leaf interactive islands |
| `MEDIUM` | `useEffect` data fetching without abort/race cancellation or leaking tenant cache across account switch (`Q3`) | Prefer RSC / TanStack Query with `tenantId` in query key and cache clear on logout |

---

## 2. UI States, Forms & Error Resilience

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `HIGH` | Missing **loading**, **empty**, or **error** state on async view/table/detail page | Exercise slow response, 0-item list, and `500`/network error explicitly |
| `HIGH` | Form allows double submission, clears user input on failure, or swallows server validation errors | Verify disabled/pending submit button, retained input, and RFC 9457 field error binding |
| `MEDIUM` | Hydration mismatch masked with `suppressHydrationWarning` (dates, locale, `Math.random()`, `window` in render) | Render SSR + client check for zero console hydration warnings |
| `MEDIUM` | Missing `key` or array index `key` on reorderable/filterable/mutable list | Use stable domain ID as `key` |
| `LOW` | Raw error codes or unformatted `1000000` currency values (missing `tabular-nums` / locale formatter) | Confirm consistent number/date formatting and clear error copy |

---

## 3. Accessibility (WCAG 2.2 AA) & Responsive Craft

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `HIGH` | Interactive `<div>`/`<span>` click handler without keyboard semantics (`<button>`/`<a>`) or trapped/lost focus in dialog/drawer | Tab through entire flow using keyboard only + `Escape` close + focus return |
| `HIGH` | Missing form `<label>` (placeholder-only), missing `alt` on informative image, or contrast `< 4.5:1` (`< 3:1` large/UI) | Check automated axe/Playwright a11y + computed light/dark contrast |
| `HIGH` | Removed focus ring (`outline-none` without `focus-visible:` replacement) | Verify visible focus indicator across all controls |
| `MEDIUM` | Horizontal overflow at `320px`, clipped text at `200%` zoom, or touch target `< 44px` on mobile | Test `320px`, `768px`, `1280px`, `1440px` viewports |
| `MEDIUM` | Status indicated by color alone (red/green dot with no label/icon) or missing `aria-live` for async toasts/errors | Inspect screen-reader announcements & non-color cue |
| `LOW` | Hardcoded hex colors/magic spacing bypassing semantic design tokens | Align with [../ui-ux/design-tokens.md](../ui-ux/design-tokens.md) |
| `NIT` | Minor optical alignment or spacing polish (<= 3 per PR) | Non-blocking |

---

## 4. Motion & Core Web Vitals

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `HIGH` | Ignoring `prefers-reduced-motion: reduce` on continuous or large-displacement animations (`Q7`) | Toggle reduced-motion preference in browser/Playwright |
| `HIGH` | CLS `>= 0.1` from unsized media/embeds/skeletons or LCP hero lacking priority | Confirm `width`/`height` or `aspect-*` and hero image prioritization |
| `MEDIUM` | Animating layout properties (`width`, `height`, `top`, `left`, `margin`) instead of `transform`/`opacity` | Audit CSS transitions and motion props |
| `LOW` | Unnecessary wrapper divs or un-split heavy modal/chart code | Check `next build` route JS delta |

---

## 5. Required Verification Evidence

- [ ] Loading, empty, error, and success states verified.
- [ ] Keyboard navigation (`Tab`, `Shift+Tab`, `Enter`, `Space`, `Escape`) + zero axe-core critical/serious violations.
- [ ] Light/dark mode contrast and `320px` → `1440px` responsive checks clean.
- [ ] `prefers-reduced-motion` honored; zero hydration warnings in console.
- [ ] Production `next build` passes with acceptable route JS bundle sizes.
