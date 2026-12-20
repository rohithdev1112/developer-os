# Frontend Engineering Guide (React 19 / Next.js App Router)

Production standards for web applications built with **React**, **Next.js (App Router)**, **TypeScript strict mode**, and **Tailwind CSS**.

---

## 1. Feature-Sliced Folder Architecture

```text
src/
├── app/                          # Routing, layouts, loading/error boundaries, metadata ONLY
│   ├── (marketing)/              # Public SSR/ISR pages (SEO optimized)
│   ├── (app)/                    # Authenticated app shell (tenant-scoped)
│   └── api/                      # Thin BFF / route handlers (webhooks, auth callbacks)
├── features/
│   └── invoices/
│       ├── api/                  # Typed fetchers, TanStack Query keys/hooks, Server Actions
│       ├── components/           # Feature UI components
│       ├── schemas/              # Shared Zod form/DTO validation
│       └── types.ts
├── components/ui/                # Reusable accessible design-system primitives (Button, Dialog, Table)
├── lib/                          # HTTP client, auth helpers, formatting (Intl), env validation
└── styles/                       # Tailwind theme tokens & CSS variables
```

---

## 2. Server vs Client Component Discipline (Next.js App Router)

- **Default to Server Components (RSC):** Fetch initial data on the server, keep secrets/SDKs server-only (`import 'server-only'`), and ship minimal JS to the browser.
- **Push `'use client'` to leaf nodes:** Only mark interactive islands (forms, charts, modals, drag-and-drop, 3D canvas triggers) as client components.
- **Authoritative Auth Checks:** Never rely solely on Next.js middleware or hidden UI buttons for security. Re-verify session, tenant membership, and RBAC inside **every** Server Component data fetch, Route Handler, and Server Action.
- **Server Actions Hardening:** Treat every Server Action as a **public HTTP POST endpoint**. Re-validate all inputs with Zod, verify authz/tenant scope, handle CSRF/Origin checks, and return typed safe errors (never throw raw DB errors).

---

## 3. Data Fetching, State & Four-State UI Discipline

| State Category | Tool | Rule |
|---|---|---|
| Remote / server state | RSC + TanStack Query | Single source of truth; explicit `staleTime`, invalidation on mutation, scoped query keys `['tenant', tenantId, 'invoices', filters]` |
| URL state (filters, tabs, sort, page) | Search Params (`nuqs` or Next router) | Shareable, reload-safe, back-button friendly |
| Form state | React Hook Form + Zod resolver | Inline accessible field errors, preserve user input on server error, prevent double submit |
| Ephemeral local UI state | `useState` / `useReducer` / Zustand | Never duplicate server records in global client stores unnecessarily |

Every async view **explicitly** renders all four states:
1. **Loading** (dimension-matched skeleton—prevents CLS).
2. **Empty** (clear explanation + primary action CTA).
3. **Error** (actionable message + retry trigger + correlation ID if fatal, wrapped in Error Boundary).
4. **Success** (formatted data using `Intl.NumberFormat` / `Intl.DateTimeFormat`).

---

## 4. Security on the Frontend

- **Never** store access tokens, refresh tokens, or session IDs in `localStorage` or `sessionStorage`. Use `HttpOnly; Secure; SameSite=Lax` cookies issued by the backend/BFF.
- **Zero raw HTML sinks:** Ban `dangerouslySetInnerHTML`, `innerHTML`, and `javascript:` URLs. When rich text/Markdown rendering is required, sanitize strictly with DOMPurify allowlists.
- **Client Env Hygiene:** Only prefix intentionally public values with `NEXT_PUBLIC_`. Never put API keys, DB URLs, or signing secrets in client bundles.
- **Strict CSP:** Nonce-based Content Security Policy, `frame-ancestors 'none'` (or explicit allowlist), `object-src 'none'`, `base-uri 'self'`.
- **Safe Redirects:** Validate `returnTo`/`next` query params to relative same-origin paths only (prevent open redirects).

---

## 5. Performance & Core Web Vitals Budgets

| Metric | Target | Primary Tactics |
|---|---|---|
| **LCP** | `<= 2.5 s` | `next/image` with `priority` on hero, preload critical font, SSR above-the-fold |
| **INP** | `<= 200 ms` | Defer non-critical JS, virtualize large tables, avoid heavy synchronous renders, debounce filters |
| **CLS** | `<= 0.1` | Explicit image/media dimensions, font `display: swap` + fallback metrics, reserved skeleton space |
| **Route JS** | Lean | Dynamic-import heavy libs (charts, editors, PDF viewers, 3D canvas) |

Use `React.memo`/`useMemo`/`useCallback` intentionally based on profiler evidence—not Cargo-Cult everywhere.

---

## 6. Related Guides & Checklists

- [UI Engineering Guide](./ui-engineering.md)
- [3D Web Guide](./three-d-guide.md)
- [Frontend UI Checklist](../checklists/frontend-ui.md)
- [Accessibility WCAG Checklist](../checklists/accessibility-wcag.md)
- [Web Performance Checklist](../checklists/performance-web.md)
- [SEO & Landing Page Checklist](../checklists/seo-landing-page.md)
