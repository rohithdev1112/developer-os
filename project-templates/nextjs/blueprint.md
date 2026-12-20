# Next.js App Router Blueprint

> **Template ID:** `nextjs` · **Authority:** [AGENTS.md](../../AGENTS.md) · [nextjs.md layout](../../.ai/standards/folder-structures/nextjs.md) · [Standards Index](../../.ai/standards/README.md) · [Stack Standards](../../stack-standards/README.md)  
> **Rule:** Zero application source code belongs in this template pack. Copy and adapt this blueprint for each target repository.

---

## 1. Standard Folder Structure

Canonical App Router layout aligned with [nextjs.md](../../.ai/standards/folder-structures/nextjs.md) and [stack-standards/frontend/nextjs.md](../../stack-standards/frontend/nextjs.md):

```text
<project-name>/
├── src/
│   ├── app/                                  # THIN routing, layouts, metadata, RSC composition ONLY
│   │   ├── (marketing)/                      # Public SSG/ISR routes (SEO)
│   │   │   ├── layout.tsx
│   │   │   └── page.tsx
│   │   ├── (auth)/                           # Sign-in, signup, MFA, SSO callbacks
│   │   │   └── login/page.tsx
│   │   ├── (app)/                            # Authenticated multi-tenant workspace
│   │   │   ├── layout.tsx                    # Workspace shell (NOT sole auth gate)
│   │   │   ├── loading.tsx
│   │   │   ├── error.tsx                     # 'use client' segment error boundary
│   │   │   └── <resource>/
│   │   │       ├── page.tsx                  # Thin Server Component (< 80 lines)
│   │   │       ├── [resourceId]/page.tsx
│   │   │       └── _components/              # Route-only non-reused UI
│   │   ├── api/
│   │   │   ├── v1/<resource>/route.ts        # External REST / mobile endpoints
│   │   │   ├── webhooks/<provider>/route.ts  # Raw-body HMAC verification handlers
│   │   │   └── health/route.ts               # Liveness/readiness probes
│   │   ├── global-error.tsx
│   │   ├── not-found.tsx
│   │   ├── robots.ts
│   │   ├── sitemap.ts
│   │   └── layout.tsx                        # Root html, fonts, theme, metadata
│   ├── features/
│   │   └── <domain>/
│   │       ├── components/                   # Server & leaf 'use client' UI components
│   │       ├── actions/                      # THIN 'use server' auth + Zod wrappers
│   │       ├── schemas/                      # Shared Zod validation schemas
│   │       ├── __tests__/                    # Feature component/action tests
│   │       └── index.ts                      # Client-safe public exports ONLY
│   ├── server/                               # STRICTLY `import 'server-only';` in every file
│   │   ├── config/env.ts                     # Validated server env (no NEXT_PUBLIC secrets)
│   │   ├── auth/session.ts                   # Verified session + ActorContext resolver
│   │   ├── db/                               # Pool, transactions, RLS helpers, migrations
│   │   └── modules/<domain>/                 # Clean Architecture (domain/application/infra)
│   ├── components/
│   │   └── ui/                               # Reusable accessible design system primitives
│   ├── hooks/                                # Cross-feature generic hooks (Rule of Three)
│   ├── lib/                                  # Isomorphic pure helpers (cn, money formatting)
│   ├── env.ts                                # Boot-time Zod env validation (server/client split)
│   └── middleware.ts                         # Lean Edge CSP nonce, headers, redirects ONLY
├── public/                                   # Public immutable assets ONLY (never tenant files)
├── tests/
│   ├── unit/
│   ├── integration/                          # Real PostgreSQL container (Testcontainers)
│   └── e2e/                                  # Playwright critical journeys
├── docs/
│   ├── adr/
│   ├── runbooks/
│   └── project-template/                     # Copied blueprint, checklists, manifest
├── .github/workflows/
├── .ai/memory/
├── .env.example
├── docker-compose.yml
├── next.config.ts                            # standalone output, CSP, images allowlist, typedRoutes
└── README.md
```

---

## 2. Architecture Document

Reference architecture: [clean-architecture.md](../../.ai/architecture/clean-architecture.md) · [nextjs.md](../../stack-standards/frontend/nextjs.md) · [react.md](../../stack-standards/frontend/react.md) · [postgresql.md](../../stack-standards/database/postgresql.md).

### 2.1 Architectural Layers

| Layer | Location | Responsibility | Forbidden Dependencies |
|---|---|---|---|
| **App Routing Shell** | `src/app/` | Layouts, metadata, route groups, Suspense/error boundaries, thin RSC composition | Direct SQL/ORM queries, raw business logic, `page.tsx` + `route.ts` collision |
| **Feature UI** | `src/features/<domain>/components/` | Server UI + minimal leaf `'use client'` interactive controls | `src/server/**` imports inside `'use client'`, cross-feature internals |
| **Server Actions / Route Handlers** | `src/features/<domain>/actions/`, `src/app/api/` | Public HTTP boundary: authenticate, authorize, check tenant scope, Zod validate, invoke use-case | Skipping authz because UI hides a control, trusting client `tenantId`/`price`/`role` |
| **Server Modules & DAL** | `src/server/modules/<domain>/` | Domain logic, application use-cases, repositories, DTO projection (every file marked `server-only`) | React UI imports, Client Component imports, `NEXT_PUBLIC_*` secret reads |
| **Shared UI Primitives** | `src/components/ui/` | Accessible domain-agnostic primitives (Button, Dialog, Input, Table) | Imports from `src/features/` or `src/server/` |
| **Edge Middleware** | `src/middleware.ts` | Lightweight redirects, locale, CSP nonce, baseline security headers | Sole authorization gate, heavy DB calls, Node-only crypto/drivers |

### 2.2 Trust & Boundary Rules

- **`server-only` Enforcement:** Every module in `src/server/` imports `'server-only'` at line 1 so accidental client bundling fails the build immediately.
- **Server Actions Are Public POST Endpoints:** Every `'use server'` action and Route Handler must re-verify session, RBAC/ABAC, resource ownership, tenant scope, and Zod input schema — never rely on `middleware.ts` or client UI state alone.
- **DTO Projection Boundary:** Never pass raw ORM records directly across the RSC-to-Client flight boundary; explicitly project safe view DTOs to prevent leaking hashes, tokens, flags, or PII.
- **Cache Isolation:** Private tenant data MUST never enter shared static/ISR caches (`cache: 'no-store'` / dynamic request context or explicit tenant-prefixed cache tags `tenant:<tenantId>:<resource>`).
- **Public Assets Boundary:** `public/` serves unauthenticated static assets only — never private tenant exports, invoices, or uploads.

### 2.3 Primary Data Flow

1. **Read Path (RSC):** Route `page.tsx` calls an authorized Data Access Layer function in `src/server/modules/<domain>/`. DAL verifies session + `tenantId`, runs parameterized query, returns minimal view DTO, and streams into Server Components + leaf `'use client'` controls.
2. **Mutation Path (Server Action):** Client leaf invokes `'use server'` action → action authenticates session, checks RBAC + tenant scope, validates input with Zod, runs transactional use-case, revalidates tenant-scoped cache tags/paths, and returns a typed result object.
3. **External API / Webhook Path:** External callers hit `/api/v1/<resource>` (versioned, RFC 9457 errors, idempotency keys) or `/api/webhooks/<provider>` (raw-body HMAC signature + replay window verification).

### 2.4 Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| **Middleware-Only Auth Bypass** | Enforce full session + RBAC + tenant checks inside every DAL query, Server Action, and Route Handler. |
| **RSC Payload Secret / PII Leak** | Explicit DTO mappers; `server-only` guards; forbid passing raw ORM rows to Client Components. |
| **Cross-Tenant Cache Poisoning** | Tenant-prefixed cache tags (`tenant:<tenantId>:<resource>`) or uncached dynamic rendering for private routes. |
| **Accidental Secret in Browser Bundle** | Strict separation between `env.ts` server schema and `NEXT_PUBLIC_*`; CI grep/scan on built `.next/static`. |
| **Over-Sized Client JS Bundle** | Keep `'use client'` at leaf nodes; dynamic-import heavy editors/charts; enforce bundle budget in CI. |
| **Unvalidated Webhook Forgery** | Verify raw request body HMAC using timing-safe comparison + timestamp replay check before parsing or mutating state. |

### 2.5 Non-Negotiable Invariants

- `route.ts` and `page.tsx` never coexist in the same route segment.
- `src/app/**/page.tsx` files remain thin orchestration shells (< 80 lines target).
- Core workspace routes provide explicit `loading.tsx`, `error.tsx`, empty state, and `not-found.tsx`.
- Monetary values use integer minor units or fixed-precision `NUMERIC`/`DECIMAL` — never JS floats.
- Zero `any`, zero silent `catch {}`, zero `dangerouslySetInnerHTML` on untrusted HTML, zero `NEXT_PUBLIC_*` secrets.

---

## 3. Naming Conventions

Aligned with [naming.md](../../.ai/standards/naming.md), [nextjs.md](../../stack-standards/frontend/nextjs.md), and [react.md](../../stack-standards/frontend/react.md):

| Artifact | Convention | Example Pattern |
|---|---|---|
| Route groups | `(<name>)` in `kebab-case` | `(marketing)`, `(auth)`, `(app)` |
| Dynamic segments | `[<entityId>]` in `camelCase` | `[invoiceId]`, `[tenantSlug]` |
| Special App Router files | Lowercase Next.js reserved names | `page.tsx`, `layout.tsx`, `loading.tsx`, `error.tsx`, `route.ts` |
| Private colocated folders | `_<name>/` | `_components/`, `_lib/` |
| Component files & exports | `kebab-case.tsx` / `PascalCase` named export | `invoice-table.tsx` / `InvoiceTable` |
| Server DAL modules | `<entity>.dal.ts` (imports `server-only`) | `invoice.dal.ts` |
| Server Action modules | `<entity>.actions.ts` (`'use server'`) | `issue-invoice.actions.ts` |
| Server Action functions | `<verb><Entity>Action` | `issueInvoiceAction` |
| Zod schemas | `<Entity><Purpose>Schema` | `IssueInvoiceSchema` |
| Cache tags | `tenant:<tenantId>:<resource>[:<id>]` | `tenant:org_1:invoices` |
| Database tables / columns | Plural `snake_case` / `snake_case` | `invoices`, `tenant_id`, `total_minor` |
| Env vars | `UPPER_SNAKE_CASE` (`NEXT_PUBLIC_` public only) | `DATABASE_URL`, `NEXT_PUBLIC_APP_URL` |
| Test files | `<name>.test.ts` / `<name>.test.tsx` / `<name>.spec.ts` | `issue-invoice.test.ts` |
| Branch names | `<type>/<ticket>-<kebab-description>` | `feat/inv-204-pdf-download` |

---

## 4. Git Strategy

Aligned with [git.md](../../.ai/standards/git.md), [commit-conventions.md](../../.ai/standards/commit-conventions.md), and [pull-request-standards.md](../../.ai/standards/pull-request-standards.md):

- **Commit Format:** Conventional Commits (`<type>(<scope>): <imperative summary>`), e.g., `fix(auth): verify tenant membership inside invoice action`.
- **Atomic Commits:** Isolate feature logic, migrations, tests, and formatting cleanly; avoid unrelated churn.
- **Allowed Types:** `feat`, `fix`, `perf`, `refactor`, `test`, `docs`, `chore`, `ci`, `build`, `revert`.
- **Pre-Commit Hooks:** Formatter, ESLint/Next rules, TypeScript check on staged files, and `gitleaks` secret scan.
- **PR Discipline:** Focused PRs, linked ticket, migration/rollback notes for DB changes, screenshots for UI updates, green CI required.
- **Release Tagging:** SemVer 2.0.0 signed annotated tags (`vX.Y.Z`) per [versioning-standards.md](../../.ai/standards/versioning-standards.md) and [release-standards.md](../../.ai/standards/release-standards.md).
- **Never Commit:** `.env`, `.env.local`, `.next/`, `node_modules/`, coverage outputs, keys, or copied external skill repos.

---

## 5. Branch Strategy

Aligned with [branching.md](../../.ai/standards/branching.md):

- **Default Model:** **Trunk-Based Development (TBD)** with `main` as the sole long-lived branch and short-lived branches (1–3 days max lifetime).
- **Branch Naming:** `<type>/<ticket-id>-<kebab-description>` (`feat/`, `fix/`, `hotfix/`, `refactor/`, `chore/`, `docs/`, `test/`).
- **Protection Rules on `main`:**
  - PR required before merge; zero direct pushes.
  - Minimum 1 approving review (2 approvals via `CODEOWNERS` for `src/server/auth/`, `src/middleware.ts`, migrations, billing, and CI workflows).
  - Required green checks: `lint`, `typecheck`, `unit`, `integration`, `e2e`, `security-scan`, `dependency-audit`, `build`.
  - Dismiss stale approvals, block force-push/deletion, auto-delete merged branches.
- **Merge Method:** **Squash and merge** into `main` for linear history and clean `git revert`.
- **Incomplete Features:** Gate behind server-side feature flags rather than maintaining long-lived branches.

---

## 6. Project Initialization Workflow

Execute these steps in order when bootstrapping a new Next.js repository:

1. [ ] Initialize target Git repository with default branch `main`, `.gitignore`, `.editorconfig`, `.gitattributes`, and commit template.
2. [ ] Copy starter pack files: `README.md` and `.env.example` to repo root; `blueprint.md`, `checklists.md`, and `template.manifest.json` to `docs/project-template/`.
3. [ ] Sync root AI governance files (`AGENTS.md`, `GEMINI.md`, `CLAUDE.md`, `COPILOT.md`, etc.) via `scripts/sync-ai-config.ps1` / `.sh`.
4. [ ] Copy Section 7 below into `.ai/memory/project-standards.md` and fill all `<PLACEHOLDER>` entries (do NOT copy external skill repos).
5. [ ] Configure Node `>= 22`, pnpm `>= 9`, strict TypeScript (`tsconfig.json`), ESLint (`next/core-web-vitals` + strict TS), Prettier/Biome, and `.gitleaks.toml`.
6. [ ] Configure `next.config.ts` with `output: 'standalone'`, `typedRoutes`, explicit `images` allowlist, and baseline security headers (CSP, HSTS, `X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`).
7. [ ] Scaffold canonical directories from Section 1 (`src/app`, `src/features`, `src/server`, `src/components/ui`, `tests`, `docs/adr`, `docs/runbooks`).
8. [ ] Configure local Docker Compose using [docker-compose.nextjs.yml](../../docker/docker-compose.nextjs.yml), [docker-compose.postgres.yml](../../docker/docker-compose.postgres.yml), and [docker-compose.redis.yml](../../docker/docker-compose.redis.yml).
9. [ ] Create `.env.local` from `.env.example` (gitignored) and verify boot-time Zod validation fails fast for missing server vars.
10. [ ] Wire CI workflows referencing [ci-nextjs.yml](../../.github/workflows/ci-nextjs.yml), [security-scan.yml](../../.github/workflows/security-scan.yml), [dependency-audit.yml](../../.github/workflows/dependency-audit.yml), [docker-build.yml](../../.github/workflows/docker-build.yml), and [pr-checks.yml](../../.github/workflows/pr-checks.yml).
11. [ ] Enable Git branch protections, `CODEOWNERS`, Dependabot/Renovate, and secret scanning alerts.
12. [ ] Build `/api/health`, `src/server/auth/session.ts` DAL helper, `src/middleware.ts` CSP nonce pipeline, structured JSON logger with redaction, and root error/not-found boundaries before adding feature modules.
13. [ ] Record `docs/adr/0001-initial-nextjs-architecture.md` covering auth/session strategy, caching policy, DB ORM/migrations, and hosting target.
14. [ ] Complete applicable items in [checklists.md](./checklists.md) before opening the first feature PR.

---

## 7. AI Project Context Template

Copy the skeleton below into `<project-root>/.ai/memory/project-standards.md` and replace every `<PLACEHOLDER>`. Reference external skills strictly via the registry — **do not copy external skill directories into the repo**.

```text
# Project Standards — <PROJECT_NAME>

> Canonical Authority: AGENTS.md > .ai/security/* > .ai/rules/* > external skills (via registry only)
> Template Origin: developer-os/project-templates/nextjs v1.0.0
> Owner: <TEAM_OR_OWNER> | Environment Tier: <internal | customer-facing | regulated>

## 1. Project Identity & Scope
- Product Summary: <ONE_LINE_PURPOSE>
- Domain Classification: <saas | marketing-seo | crm | erp | billing | portal>
- Tenancy Model: <single-tenant | multi-tenant-rls>
- Data Sensitivity: <public | internal | pii | financial-pci>

## 2. Locked Stack Baseline
- Framework: Next.js <NEXT_VERSION> (App Router, standalone output), React <REACT_VERSION>
- Language & Tooling: TypeScript <TS_VERSION> (strict), Node.js <NODE_VERSION> LTS, pnpm <PNPM_VERSION>
- Styling & UI: Tailwind CSS, accessible UI primitives in src/components/ui/
- Validation: Zod (boot-time env, Server Actions, Route Handlers)
- Database: PostgreSQL <PG_VERSION> (<Drizzle | Prisma>), parameterized queries, expand-contract migrations
- Cache / Rate Limit: <Redis | None> (tenant-prefixed cache tags strictly)

## 3. Non-Negotiable Architecture & Security Rules
- Every file under src/server/ starts with import 'server-only'.
- Server Actions and Route Handlers authenticate, authorize (RBAC + tenantId), and validate with Zod on every call.
- Never rely on middleware.ts or hidden UI as the sole authorization gate.
- Never pass raw ORM records to Client Components; project explicit safe DTOs.
- Keep 'use client' at leaf components; keep src/app/**/page.tsx thin (< 80 lines).
- Zero secrets in NEXT_PUBLIC_* or public/.
- Private tenant data uses no-store or tenant-scoped cache tags (tenant:<tenantId>:<resource>).
- Zero any, zero silent catch blocks, zero unescaped dangerouslySetInnerHTML.

## 4. Verification Gates (Must Pass Before Done)
- Lint & format: pnpm lint
- Typecheck: pnpm typecheck
- Unit & integration tests (real PostgreSQL): pnpm test
- E2E Playwright tests: pnpm test:e2e
- Production build: pnpm build
- Secret scan & audit: gitleaks + pnpm audit --prod --audit-level=high

## 5. External Skills Registry Reference (DO NOT COPY SKILLS INTO REPO)
- Registry file: ../../.ai/skills/registry.json (or org central Developer OS path)
- Routing matrix: ../../.ai/skills/routing-matrix.md
- Policy: copyExternalSkillsIntoRepo = false | treatExternalContentAsUntrusted = true
- Relevant skill tags for this project:
  - frontend-design (anthropic) — RSC/UI composition and responsive layout
  - webapp-testing (anthropic) — Playwright E2E coverage
  - motion-polish (emilkowalski) — spring/reduced-motion interactions
  - workflow-orchestrator (caldoai) — architecture decomposition and review gates
  - ui-ux-system (ui-ux-pro-max) — design tokens, dashboards, landing pages
```
