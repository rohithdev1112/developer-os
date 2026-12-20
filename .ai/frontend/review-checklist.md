# Frontend PR & Production Review Checklist

> **Scope:** Actionable Staff/Principal Engineer merge gate covering architecture, React/Next.js boundaries, TypeScript, security, accessibility, performance, UX states, and tests.  
> **Companion:** [../../AGENTS.md](../../AGENTS.md), [../memory/forbidden-patterns.md](../memory/forbidden-patterns.md), and all sibling specs in `.ai/frontend/`.

Classify every finding as **`BLOCKER`**, **`HIGH`**, **`MEDIUM`**, **`LOW`**, or **`NIT`** with `file:line`, failure/exploit scenario, and exact remediation.

---

## 1. Security & Auth (Zero Exceptions — `BLOCKER` if Violated)

- [ ] No auth tokens, JWTs, refresh tokens, or PII stored in `localStorage`, `sessionStorage`, or URL query strings.
- [ ] Every Server Action and Route Handler independently verifies session, RBAC/ABAC, `tenantId` scope, and object ownership (never trusting hidden inputs or client-supplied `role`/`tenantId`/`price`).
- [ ] Server Actions and HTTP inputs validated with **Zod** at runtime.
- [ ] No `dangerouslySetInnerHTML`, `innerHTML`, `eval`, `new Function`, or unvalidated `javascript:`/`data:` URLs in `href`/`src`/`window.open`. (JSON-LD `<script>` escapes `<` as `\u003c`; rich HTML uses strict `DOMPurify` allowlist.)
- [ ] Post-login `returnTo` / `next` redirects validated strictly via `sanitizeReturnTo()`.
- [ ] External `target="_blank"` links include `rel="noopener noreferrer"`.
- [ ] No secrets, internal URLs, or private keys exposed via `NEXT_PUBLIC_*`.
- [ ] Multi-tenant caches (RSC tags, TanStack Query keys) include `tenantId`; sign-out and tenant switch execute `queryClient.clear()` + client store resets.
- [ ] CSP nonces, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `frame-ancestors`, and cookie flags (`HttpOnly; Secure; SameSite`) preserved.
- [ ] Logout and all state mutations use `POST`/`PATCH`/`DELETE` (never `GET`).
- [ ] Error telemetry and UI error states never leak stack traces, SQL errors, or secrets/PII.

---

## 2. React 19 & Next.js App Router Architecture

- [ ] Server Components used by default; `'use client'` pushed to smallest interactive leaf nodes.
- [ ] No `'server-only'` / DB / ORM / raw user secrets imported into or serialized across the Client Component boundary.
- [ ] `params` and `searchParams` awaited and validated with Zod (Next.js 15+).
- [ ] Independent server fetches run in parallel (`Promise.all` / `<Suspense>`), zero accidental request waterfalls, zero RSC `fetch('/api/...')` self-calls.
- [ ] No `useEffect` data fetching, no prop-to-state mirroring, no derived state stored in `useState`.
- [ ] Every `useEffect` returns proper cleanup and passes `react-hooks/exhaustive-deps` without suppression.
- [ ] React 19 `ref` passed as a normal prop (no unnecessary `forwardRef`).
- [ ] `redirect()` and `notFound()` called outside generic `try/catch` blocks.
- [ ] Stable domain keys (`item.id`) used on dynamic lists; no components defined inside render bodies.
- [ ] Feature-first import direction respected (`components/ui/` and `lib/` free of `features/` imports; no circular deps).

---

## 3. TypeScript & Data Integrity

- [ ] Zero `any`, `@ts-ignore`, `@ts-nocheck`, unsafe double-casts, or silent `catch {}`.
- [ ] External API responses parsed with Zod (or validated generated OpenAPI contract), not blindly cast `as DTO`.
- [ ] Discriminated unions used for mutually exclusive UI states (no boolean soup); exhaustive `switch` uses `assertNever`.
- [ ] Monetary values handled as integer minor units or fixed-precision decimal strings (zero float arithmetic like `parseFloat(x) * 100`).
- [ ] Non-idempotent financial/order mutations send a stable `Idempotency-Key` and never use optimistic UI.

---

## 4. State, Forms & API Resilience

- [ ] State lives in the right tier (URL for filters/pagination/sort, TanStack Query for server state, RHF for forms, local state for ephemeral UI).
- [ ] TanStack Query `queryFn` forwards `signal` and throws typed errors instead of returning empty arrays on failure.
- [ ] Forms set `noValidate`, associate `<label htmlFor>`, wire `aria-invalid` + `aria-describedby`, preserve values on error, prevent double submit, and map server field errors cleanly.
- [ ] Explicit handling of all states: **loading** (geometry-matched skeleton), **refetching/stale**, **empty** (first-use vs filtered vs restricted), **error** (actionable + Retry + `traceId`), and **success**.

---

## 5. Accessibility (WCAG 2.2 AA) & Responsive Design

- [ ] Semantic HTML elements used (`<button>`, `<a href>`, `<main>`, `<nav>`, `<table>`); zero clickable `<div>`/`<span>`.
- [ ] Exactly one `<h1>` per page; no skipped heading levels; skip link present.
- [ ] Full keyboard operability, visible `:focus-visible` rings (>= 3:1 contrast), focus trap + Escape + focus restoration on overlays.
- [ ] Icon-only buttons carry `aria-label`; decorative SVGs carry `aria-hidden="true"`.
- [ ] Text contrast >= 4.5:1 (UI/focus >= 3:1) in **both** light and dark themes; status never conveyed by color alone.
- [ ] Target sizes >= 24×24 px (44×44 px on touch); mobile inputs >= 16px (`text-base md:text-sm`).
- [ ] Zero horizontal page overflow at `320px`, `375px`, `768px`, `1024px`, `1280px`, and `1920px` (and at 200% browser zoom).
- [ ] Animations restricted to `transform`/`opacity` and respect `prefers-reduced-motion`; zero `transition-all`.

---

## 6. Styling, Theme, SEO & Performance

- [ ] Semantic design tokens used (no hardcoded hex colors or dynamic Tailwind class interpolation like `bg-${c}-500`).
- [ ] `color-scheme` and dark mode verified with zero FOUC on hard reload.
- [ ] `tabular-nums` applied on monetary values, counters, and numeric table columns.
- [ ] `next/image` includes intrinsic sizing + accurate `sizes`; only the single LCP hero uses `priority`.
- [ ] Heavy browser-only libraries code-split via `next/dynamic`; no wildcard icon imports (`import * as Icons`).
- [ ] Public routes define canonical URL, unique title/description, OG image, and safe JSON-LD; private/auth routes set `robots: noindex`.

---

## 7. Testing & Verification Gate

- [ ] Unit tests cover new pure logic, Zod schemas, currency edge cases, and security helpers (Vitest).
- [ ] Component/integration tests cover user flows, error/empty states, and accessible queries via RTL + MSW.
- [ ] Critical journeys (auth, billing, tenant isolation, primary mutations) covered in Playwright E2E with `@axe-core/playwright`.
- [ ] `pnpm typecheck`, `pnpm lint`, `pnpm test`, and `pnpm build` all pass with zero warnings/errors.
- [ ] Minimal scoped diff inspected (`git diff`) — zero stray `console.log`, commented dead code, or unrelated formatting churn.
