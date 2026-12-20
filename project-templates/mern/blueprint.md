# MERN Stack Blueprint

> **Template ID:** `mern` · **Authority:** [AGENTS.md](../../AGENTS.md) · [mern.md layout](../../.ai/standards/folder-structures/mern.md) · [Standards Index](../../.ai/standards/README.md) · [Stack Standards](../../stack-standards/README.md)  
> **Rule:** Zero application source code belongs in this template pack. Copy and adapt this blueprint for each target repository.

---

## 1. Standard Folder Structure

Canonical pnpm monorepo layout aligned with [mern.md](../../.ai/standards/folder-structures/mern.md):

```text
<project-name>/
├── apps/
│   ├── api/                                  # Express + Node.js + TypeScript (modular monolith)
│   │   ├── src/
│   │   │   ├── bootstrap/
│   │   │   │   ├── container.ts              # Composition root (DI wiring)
│   │   │   │   ├── server.ts                 # HTTP listen + graceful SIGTERM shutdown
│   │   │   │   ├── express-app.ts            # Helmet, CORS, rate limit, request-id, parser
│   │   │   │   └── telemetry.ts              # OpenTelemetry + structured JSON logger init
│   │   │   ├── config/
│   │   │   │   └── env.ts                    # Strict Zod fail-fast env validation
│   │   │   ├── shared/
│   │   │   │   ├── errors/                   # AppError hierarchy + RFC 9457 mapper
│   │   │   │   ├── kernel/                   # TenantId, Money, ClockPort, Result types
│   │   │   │   └── middleware/               # auth, tenant, rbac, validate, idempotency, error
│   │   │   ├── modules/
│   │   │   │   └── <domain>/
│   │   │   │       ├── index.ts              # PUBLIC facade & exported types ONLY
│   │   │   │       ├── domain/               # Pure entities, value objects, domain errors
│   │   │   │       ├── application/
│   │   │   │       │   ├── ports/            # Repository & gateway interfaces
│   │   │   │       │   ├── commands/         # Write use-case handlers
│   │   │   │       │   └── queries/          # Read use-case handlers
│   │   │   │       ├── infrastructure/       # Mongoose/driver schemas, mappers, repos
│   │   │   │       └── presentation/         # routes, controllers, strict Zod schemas
│   │   │   └── jobs/                         # Outbox relay & BullMQ workers (separate entry)
│   │   ├── openapi/                          # Versioned OpenAPI 3.1 contract artifacts
│   │   ├── tests/
│   │   │   ├── unit/
│   │   │   ├── integration/                  # Real MongoDB replica set (Testcontainers)
│   │   │   └── contracts/
│   │   ├── Dockerfile                        # Multi-stage non-root build
│   │   └── package.json
│   └── web/                                  # React 19 + Vite + TypeScript SPA
│       ├── public/                           # Public immutable static assets ONLY
│       ├── src/
│       │   ├── app/                          # Providers (QueryClient, Auth, Router, ErrorBoundary)
│       │   ├── shared/
│       │   │   ├── api/                      # Credentials cookie HTTP client + Problem Details parser
│       │   │   ├── ui/                       # Domain-agnostic accessible design system primitives
│       │   │   └── lib/                      # Typed formatters (currency, dates, cn)
│       │   └── features/
│       │       └── <domain>/
│       │           ├── api/                  # TanStack Query keys, hooks, mutations
│       │           ├── components/           # Feature-scoped UI components
│       │           ├── hooks/                # Feature-scoped custom hooks
│       │           ├── pages/                # Lazy-loaded route pages
│       │           ├── __tests__/            # Component & hook tests
│       │           └── index.ts              # Client-safe public exports
│       └── package.json
├── packages/
│   └── contracts/                            # Pure shared Zod schemas & API DTO types ONLY
├── docs/
│   ├── adr/                                  # Architecture Decision Records
│   ├── runbooks/                             # Incident, deploy, rollback, DB restore runbooks
│   └── project-template/                     # Copied blueprint, checklists, manifest
├── .github/workflows/                        # CI, security scan, dependency audit, docker build
├── .ai/memory/                               # Project-specific AI memory & standards
├── .env.example                              # Placeholder-only env template
├── docker-compose.yml                        # Local MongoDB replica set + Redis + services
├── pnpm-workspace.yaml
└── README.md
```

---

## 2. Architecture Document

Reference architecture: [clean-architecture.md](../../.ai/architecture/clean-architecture.md) · [modular-monolith.md](../../.ai/architecture/modular-monolith.md) · [express.md](../../stack-standards/backend/express.md) · [react.md](../../stack-standards/frontend/react.md).

### 2.1 Architectural Layers

| Layer | Location | Responsibility | Forbidden Dependencies |
|---|---|---|---|
| **Domain** | `apps/api/src/modules/<domain>/domain/` | Pure business entities, invariants, value objects, domain errors | Express, Mongoose, MongoDB driver, Redis, HTTP, `process.env` |
| **Application** | `apps/api/src/modules/<domain>/application/` | Commands, queries, orchestration, transaction boundaries, port interfaces | Express req/res, Mongoose models, vendor SDKs |
| **Infrastructure** | `apps/api/src/modules/<domain>/infrastructure/` | MongoDB schemas, indexes, mappers, repository implementations, external gateways | Presentation controllers, React/web code |
| **Presentation (API)** | `apps/api/src/modules/<domain>/presentation/` | Route registration, auth/RBAC/tenant middleware, strict Zod validation, DTO serialization | Direct Mongoose/DB imports, raw `req.body` persistence |
| **Shared Contracts** | `packages/contracts/` | Pure Zod schemas and inferred DTO types shared between `api` and `web` | Node-only modules, DB drivers, server secrets, React DOM |
| **Web Feature Layer** | `apps/web/src/features/<domain>/` | Feature UI, TanStack Query hooks, forms, route pages, loading/empty/error/success states | Backend runtime code, cross-feature internal imports |
| **Web Shared UI** | `apps/web/src/shared/ui/` | Domain-agnostic accessible primitives | Feature modules, domain business logic, direct API calls |

### 2.2 Trust & Module Boundaries

- **Web ↔ API:** Communicates exclusively over HTTPS JSON APIs under `/api/v1/` with `HttpOnly`, `Secure`, `SameSite=Lax/Strict` session cookies and CSRF protection. No JWTs or session tokens in `localStorage`.
- **Cross-Module API Calls:** Modules import ONLY from another module's `index.ts` public facade — never directly from `domain/`, `infrastructure/`, or `presentation/`.
- **Web ↔ Backend Isolation:** `apps/web` never imports runtime code from `apps/api`; only pure contract schemas/types from `packages/contracts`.
- **Worker Boundary:** Background jobs (`apps/api/src/jobs/`) run as a separate process entrypoint using the same application handlers and explicit `tenantId` context.

### 2.3 Primary Data Flow

1. **Client Action:** React feature component triggers a typed TanStack Query mutation using a validated contract schema from `packages/contracts`.
2. **HTTP Edge Pipeline:** Request enters `express-app.ts` in strict order: `request-id` → `security headers (Helmet)` → `strict CORS allowlist` → `rate limit` → `body parser (1mb max, raw-body webhooks mounted earlier)` → `authentication` → `tenant context` → `RBAC/ABAC permission guard` → `Zod validation` → `idempotency guard` (mutating POSTs).
3. **Use-Case Execution:** Thin controller translates validated inputs into a Command/Query and calls the Application handler.
4. **Persistence & Transaction:** Handler invokes Repository port inside a MongoDB replica-set session/transaction when mutating multiple documents, always filtering by server-derived `tenantId`.
5. **Response & Cache:** Mapper projects domain entity to explicit response DTO (no internal flags or hashes). Errors flow to centralized RFC 9457 Problem Details middleware. React client invalidates scoped TanStack Query keys.

### 2.4 Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| **NoSQL Operator Injection** (`$ne`, `$gt`, `$where`) | Strict Zod schemas strip/reject unknown keys, explicit DTO mapping, Mongoose `sanitizeFilter`, zero raw `req.body`/`req.query` passed to queries. |
| **Cross-Tenant Data Leak** | Server-derived `tenantId` from verified session; every schema/index/query/cache key/job payload enforces `tenantId`. |
| **Partial Multi-Document Write** | MongoDB replica set enabled in dev, CI, and prod; wrap coupled mutations in multi-document transactions + transactional outbox for events. |
| **Duplicate Mutation on Retry** | `Idempotency-Key` header persisted with tenant scope and unique index for non-idempotent POST endpoints. |
| **Unbounded Query / Event-Loop Stall** | Mandatory pagination (cursor preferred), compound indexes matching query + sort predicates, `.lean()` + explicit projections, query timeouts. |
| **Silent Promise / Unhandled Rejection** | Express 5 native async forwarding (or wrapper) + centralized 4-arg error middleware + graceful SIGTERM shutdown draining HTTP and DB pools. |

### 2.5 Non-Negotiable Invariants

- Every collection with tenant data includes `tenantId`, timestamps, optimistic `versionKey`, and compound indexes prefixed with `tenantId`.
- Monetary values are stored as integer minor units or fixed-precision `Decimal128` — never JS IEEE-754 floats.
- Zero `any`, zero `@ts-ignore` without tracked rationale, zero `localStorage` tokens, zero `dangerouslySetInnerHTML` on untrusted strings.
- API never leaks stack traces, Mongoose validation internals, or collection names in error responses.

---

## 3. Naming Conventions

Aligned with [naming.md](../../.ai/standards/naming.md), [express.md](../../stack-standards/backend/express.md), and [react.md](../../stack-standards/frontend/react.md):

| Artifact | Convention | Example Pattern |
|---|---|---|
| Workspace packages | `@<org>/<name>` (`kebab-case`) | `@app/api`, `@app/web`, `@app/contracts` |
| Directories & source files | `kebab-case` | `place-order.handler.ts`, `order-summary-card.tsx` |
| Classes, React components, types | `PascalCase` | `OrderEntity`, `OrderSummaryCard`, `OrderProps` |
| Functions, methods, variables | `camelCase` | `listOrders`, `calculateTotalMinor` |
| Constants & env vars | `UPPER_SNAKE_CASE` | `DEFAULT_PAGE_SIZE`, `MONGODB_URI` |
| Boolean props & flags | Positive adjective prefix | `isLoading`, `isDisabled`, `hasError` |
| Express route paths | Lowercase `kebab-case` plural nouns | `/api/v1/order-lines/:lineId` |
| Path parameters | Specific `camelCase` IDs | `:tenantId`, `:orderId` |
| Zod schemas | `<Entity><Purpose>Schema` | `CreateOrderBodySchema`, `OrderResponseSchema` |
| TanStack Query hooks | `use<Resource><Action>` | `useOrdersQuery`, `usePlaceOrderMutation` |
| MongoDB collections | Plural `snake_case` | `order_lines`, `idempotency_keys` |
| MongoDB document fields | Consistent `camelCase` across API/DB | `tenantId`, `createdAt`, `totalMinor` |
| Test files | `<name>.test.ts` / `<name>.test.tsx` / `<name>.spec.ts` | `place-order.handler.test.ts` |
| Branch names | `<type>/<ticket>-<kebab-description>` | `feat/ord-102-cursor-pagination` |

---

## 4. Git Strategy

Aligned with [git.md](../../.ai/standards/git.md), [commit-conventions.md](../../.ai/standards/commit-conventions.md), and [pull-request-standards.md](../../.ai/standards/pull-request-standards.md):

- **Commit Format:** Conventional Commits (`<type>(<scope>): <imperative summary>`), e.g., `feat(orders): enforce idempotency key on order creation`.
- **Atomic Commits:** Each commit represents one cohesive logical change; never mix formatting churn, dependency bumps, and feature edits.
- **Allowed Types:** `feat`, `fix`, `perf`, `refactor`, `test`, `docs`, `chore`, `ci`, `build`, `revert`.
- **Pre-Commit Hooks:** Run formatter, linter, typecheck on staged files, and secret scanning (`gitleaks`) before every commit.
- **PR Discipline:** Keep PRs focused (target under 400 changed lines where feasible), link issue/ticket, state risk & rollback plan, attach UI screenshots/recordings for visual changes, and verify green CI before requesting merge.
- **Tagging & Versioning:** SemVer 2.0.0 annotated signed tags (`vX.Y.Z`) with automated changelog per [versioning-standards.md](../../.ai/standards/versioning-standards.md) and [release-standards.md](../../.ai/standards/release-standards.md).
- **Never Commit:** `.env`, private keys, credentials, `node_modules/`, `dist/`, coverage output, or unapproved external skill repositories.

---

## 5. Branch Strategy

Aligned with [branching.md](../../.ai/standards/branching.md):

- **Default Model:** **Trunk-Based Development (TBD)** with `main` as the single long-lived branch and short-lived feature branches (1–3 days max lifetime).
- **Branch Naming:** `<type>/<ticket-id>-<kebab-description>` using prefixes `feat/`, `fix/`, `hotfix/`, `refactor/`, `chore/`, `docs/`, `test/` (plus `release/vX.Y` only if maintaining multiple shipped versions).
- **Protection Rules on `main`:**
  - Require PR before merge (no direct pushes).
  - Require at least 1 approving review (2 approvals via `CODEOWNERS` for auth, security, tenancy, billing, migrations, and CI config).
  - Require all CI checks green (`lint`, `typecheck`, `unit`, `integration`, `security-scan`, `dependency-audit`, `build`).
  - Dismiss stale approvals on new pushes, block force-pushes, block branch deletion, auto-delete merged head branches.
- **Merge Method:** **Squash and merge** feature PRs into `main` for linear history and clean rollback (`git revert`).
- **Incomplete Work:** Merge dark behind server-side feature flags rather than keeping long-lived branches open.

---

## 6. Project Initialization Workflow

Execute these steps in order when bootstrapping a new MERN repository:

1. [ ] Create target repository and initialize Git with default branch `main`, `.gitignore`, `.editorconfig`, `.gitattributes`, and commit message template.
2. [ ] Copy starter pack files: `README.md` and `.env.example` to repo root; `blueprint.md`, `checklists.md`, and `template.manifest.json` to `docs/project-template/`.
3. [ ] Sync root AI governance files (`AGENTS.md`, `GEMINI.md`, `CLAUDE.md`, `COPILOT.md`, etc.) via `scripts/sync-ai-config.ps1` / `.sh`.
4. [ ] Copy Section 7 below into `.ai/memory/project-standards.md` and fill all `<PLACEHOLDER>` fields without copying external skill repos.
5. [ ] Configure pnpm workspace (`pnpm-workspace.yaml`), strict base `tsconfig.base.json`, ESLint/Biome/Prettier, commitlint, and pre-commit secret scanning (`.gitleaks.toml`).
6. [ ] Scaffold empty layer directories matching Section 1 (`apps/api`, `apps/web`, `packages/contracts`, `docs/adr`, `docs/runbooks`).
7. [ ] Configure local Docker Compose using [docker-compose.mern.yml](../../docker/docker-compose.mern.yml) and [docker-compose.redis.yml](../../docker/docker-compose.redis.yml) with MongoDB **replica set** enabled.
8. [ ] Copy and customize `.env` from `.env.example` (keep `.env` untracked); verify boot-time Zod env validation fails fast on missing variables.
9. [ ] Wire CI workflows referencing [ci-node.yml](../../.github/workflows/ci-node.yml), [security-scan.yml](../../.github/workflows/security-scan.yml), [dependency-audit.yml](../../.github/workflows/dependency-audit.yml), [docker-build.yml](../../.github/workflows/docker-build.yml), and [pr-checks.yml](../../.github/workflows/pr-checks.yml).
10. [ ] Enable Git host branch protection rules, `CODEOWNERS`, Dependabot/Renovate, and secret scanning alerts.
11. [ ] Implement `/healthz` and `/readyz` probes, structured JSON logging with redaction, and centralized RFC 9457 error handling before building feature modules.
12. [ ] Record Architecture Decision Record `docs/adr/0001-initial-mern-architecture.md` covering MongoDB topology, auth/session strategy, tenancy model, and deployment target.
13. [ ] Complete the applicable items in [checklists.md](./checklists.md) before opening the first feature PR.

---

## 7. AI Project Context Template

Copy the skeleton below into `<project-root>/.ai/memory/project-standards.md` and replace every `<PLACEHOLDER>`. Reference external skills strictly through the registry — **do not copy external skill directories into the project repository**.

```text
# Project Standards — <PROJECT_NAME>

> Canonical Authority: AGENTS.md > .ai/security/* > .ai/rules/* > external skills (via registry only)
> Template Origin: developer-os/project-templates/mern v1.0.0
> Owner: <TEAM_OR_OWNER> | Environment Tier: <internal | customer-facing | regulated>

## 1. Project Identity & Scope
- Product Summary: <ONE_LINE_PURPOSE>
- Domain Classification: <saas | crm | erp | billing | commerce | internal-tool>
- Tenancy Model: <single-tenant | multi-tenant-shared-db-with-tenantId>
- Data Sensitivity: <public | internal | pii | financial-pci>

## 2. Locked Stack Baseline
- Monorepo: pnpm workspaces (<PNPM_VERSION>), Node.js <NODE_VERSION> LTS, TypeScript <TS_VERSION>
- API: Express <EXPRESS_VERSION>, Zod, Pino JSON logger, OpenTelemetry, RFC 9457 errors
- Database: MongoDB <MONGO_VERSION> (replica set), Mongoose/driver with sanitizeFilter & strict schemas
- Cache/Queue: <Redis + BullMQ | None>
- Web: React <REACT_VERSION>, Vite, Tailwind CSS, TanStack Query, React Hook Form, Zustand (UI only)
- Contracts: packages/contracts (pure Zod schemas & DTO types shared between api and web)

## 3. Non-Negotiable Architecture & Security Rules
- Layer purity: domain/ has zero Express, Mongoose, Redis, or env imports.
- Module isolation: cross-module imports go through modules/<domain>/index.ts only.
- NoSQL safety: never pass raw req.body or req.query to DB queries; validate with strict Zod schemas.
- Auth & tokens: HttpOnly + Secure + SameSite cookies + CSRF; NEVER store JWTs in localStorage.
- Tenant isolation: every document, compound index, query, cache key, and job enforces server-derived tenantId.
- Money & numeric precision: integer minor units or Decimal128 only (never IEEE-754 floats).
- Zero any, zero silent catch blocks, zero unvalidated env vars, zero VITE_* secrets.

## 4. Verification Gates (Must Pass Before Done)
- Format & lint: pnpm lint
- Typecheck: pnpm typecheck
- Unit & contract tests: pnpm test
- Integration tests (real MongoDB replica set): pnpm test:integration
- E2E tests (critical journeys): pnpm test:e2e
- Production build: pnpm build
- Secret scan & audit: gitleaks + pnpm audit --prod --audit-level=high

## 5. External Skills Registry Reference (DO NOT COPY SKILLS INTO REPO)
- Registry file: ../../.ai/skills/registry.json (or org central Developer OS path)
- Routing matrix: ../../.ai/skills/routing-matrix.md
- Policy: copyExternalSkillsIntoRepo = false | treatExternalContentAsUntrusted = true
- Relevant skill tags for this project:
  - frontend-design (anthropic) — UI structure and responsive React views
  - webapp-testing (anthropic) — Playwright E2E verification
  - motion-polish (emilkowalski) — GPU-composited, reduced-motion interactions
  - workflow-orchestrator (caldoai) — multi-step architecture and review gates
  - ui-ux-system (ui-ux-pro-max) — design tokens and dashboard hierarchy
```
