# Frontend Folder Structure (Feature-First)

> **Scope:** Canonical directory topology, module boundaries, import-direction rules, and file-naming conventions for React / Next.js App Router applications.  
> **Companion:** [nextjs-standards.md](./nextjs-standards.md), [components.md](./components.md), [api-layer.md](./api-layer.md).

---

## 1. Guiding Architecture

Organize code by **business domain (feature-first)**, not by technical layer alone. Routes (`src/app/`) are thin composition shells; domain logic, UI, schemas, queries, and server DAL live inside `src/features/<feature>/`.

### Recommended `src/` Topology

```text
src/
├── app/                          # Next.js App Router (thin shells only)
│   ├── (marketing)/              # Public marketing routes + layout
│   │   ├── layout.tsx
│   │   └── page.tsx
│   ├── (auth)/                   # Sign-in, MFA, password reset routes
│   │   ├── layout.tsx
│   │   └── login/page.tsx
│   ├── (app)/                    # Authenticated multi-tenant workspace
│   │   ├── layout.tsx            # Shell only; auth enforced in DAL + guard
│   │   ├── error.tsx
│   │   ├── loading.tsx
│   │   └── invoices/
│   │       ├── page.tsx
│   │       ├── [invoiceId]/page.tsx
│   │       └── _components/      # Route-only non-reused pieces
│   ├── api/
│   │   ├── v1/                   # Versioned REST endpoints & BFF handlers
│   │   └── webhooks/             # Signature-verified external webhooks
│   ├── global-error.tsx
│   ├── not-found.tsx
│   ├── robots.ts
│   ├── sitemap.ts
│   └── layout.tsx                # Root <html>, fonts, theme, global providers
│
├── features/                     # Self-contained vertical business slices
│   ├── invoices/
│   │   ├── components/           # Feature UI (InvoiceTable, InvoiceForm)
│   │   ├── hooks/                # Feature hooks (useInvoiceFilters)
│   │   ├── api/                  # Client query keys, fetchers, mutations
│   │   ├── server/               # 'server-only' DAL + Server Actions
│   │   ├── schemas/              # Zod schemas & inferred types (shared)
│   │   ├── utils/                # Pure domain helpers (no React/DOM)
│   │   ├── __tests__/            # Unit/integration tests colocated
│   │   └── index.ts              # Public API barrel (client-safe only!)
│   └── billing/
│
├── components/                   # Domain-agnostic reusable UI only
│   ├── ui/                       # Design system primitives (Button, Dialog)
│   ├── layout/                   # AppShell, Sidebar, Topbar, Breadcrumbs
│   └── feedback/                 # ErrorState, EmptyState, ConfirmDialog
│
├── lib/                          # Framework-agnostic infrastructure helpers
│   ├── http/                     # Typed fetch wrapper, ProblemDetails parser
│   ├── format/                   # Currency (minor units), date/time, numbers
│   ├── security/                 # Safe URL/redirect validators, sanitizers
│   ├── observability/            # Logger, error reporter, correlation IDs
│   └── cn.ts                     # clsx + tailwind-merge helper
│
├── server/                       # Global 'server-only' infrastructure
│   ├── auth/                     # Session verification, RBAC/ABAC guards
│   ├── db/                       # Connection pool, transactions
│   └── config/                   # Server-only validated env & feature flags
│
├── hooks/                        # Truly generic cross-feature hooks
├── styles/                       # Tailwind entry CSS, @theme tokens
├── types/                        # Shared ambient/global branded types
├── env.ts                        # Zod-validated runtime environment schema
└── middleware.ts                 # Lean Edge header/nonce/locale middleware
```

---

## 2. Import Direction & Dependency Boundaries

Enforce unidirectional imports via ESLint (`eslint-plugin-boundaries` or `no-restricted-imports`):

```text
app  ──▶  features  ──▶  components / hooks / lib / types
 │            │
 └────▶  server (only from RSC, Server Actions, Route Handlers)
```

| Rule | Rationale |
|---|---|
| `components/ui/` **cannot** import from `features/` or `server/` | Keeps design system reusable and cycle-free |
| `lib/` **cannot** import from `features/`, `components/`, or React | Keeps infrastructure pure and trivially unit-testable |
| Cross-feature imports must go through `@/features/<name>` public `index.ts` | Prevents tight coupling to internal feature files |
| Never re-export `server/` modules from a feature's root `index.ts` | Prevents accidental bundling of server-only code into Client Components |
| No circular dependencies (`madge --circular` / ESLint `import/no-cycle`) | Avoids TDZ runtime errors and brittle build graphs |
| Never import `env.server` or `src/server/*` from any `'use client'` file | Prevents secret leakage and build failures |

---

## 3. Naming Conventions

| Artifact | Convention | Example |
|---|---|---|
| Folders / route segments | `kebab-case` | `invoice-templates/`, `credit-notes/` |
| React component files | `PascalCase.tsx` or `kebab-case.tsx` (pick **one** per repo; default `kebab-case.tsx` matching Next/shadcn) | `invoice-table.tsx` exporting `InvoiceTable` |
| Hooks | `use-<name>.ts` | `use-invoice-filters.ts` exporting `useInvoiceFilters` |
| Schemas | `<entity>.schema.ts` | `invoice.schema.ts` |
| Server DAL / Actions | `<entity>.dal.ts` / `<entity>.actions.ts` | `invoice.actions.ts` |
| Query hooks / API | `<entity>.queries.ts` / `<entity>.api.ts` | `invoice.queries.ts` |
| Tests | `<file>.test.ts(x)` / E2E in `tests/e2e/*.spec.ts` | `invoice-table.test.tsx` |
| Constants | `UPPER_SNAKE_CASE` | `MAX_PAGE_SIZE`, `INVOICE_STATUS` |

---

## 4. Barrel File & Co-location Rules

- Keep **`index.ts` shallow and intentional**: only use barrels at the **feature boundary** (`features/<domain>/index.ts`), never inside `components/ui/index.ts` or `lib/index.ts` where deep imports improve tree-shaking and HMR speed.
- **Promote on the third reuse (Rule of Three):** keep a helper or component inside its route/feature until two or more unrelated features genuinely share the exact same contract. Premature abstraction into `components/` or `lib/` creates accidental coupling.
- Delete empty placeholder folders and unused starter files immediately.
- Store static assets in `public/` only when unauthenticated/publicly cacheable (never place private invoices, tenant exports, or unoptimized source PSDs in `public/`).

---

## 5. Anti-Patterns (Review Rejections)

- Dumping 40+ unrelated components into a flat `src/components/` directory.
- Putting business rules, SQL queries, or Zod mutations directly inside `src/app/**/page.tsx`.
- Creating catch-all `utils.ts`, `helpers.ts`, or `common.ts` god-files.
- Re-exporting server actions, DB schemas, or credentials from a barrel consumed by client modules.
- Mixing feature A's internal paths (`@/features/billing/components/internal-row`) directly into feature B.
