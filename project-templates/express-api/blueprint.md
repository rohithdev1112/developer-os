# Express API Blueprint

> **Template ID:** `express-api` · **Authority:** [AGENTS.md](../../AGENTS.md) · [express.md](../../stack-standards/backend/express.md) · [nodejs.md](../../stack-standards/backend/nodejs.md) · [Standards Index](../../.ai/standards/README.md)  
> **Rule:** Zero application source code belongs in this template pack. Copy and adapt this blueprint for each target repository.

---

## 1. Standard Folder Structure

Canonical API service layout aligned with [stack-standards/backend/express.md](../../stack-standards/backend/express.md):

```text
<project-name>/
├── src/
│   ├── app.ts                                # Pure createApp(deps) factory (NO .listen())
│   ├── server.ts                             # Env load, DI wiring, listen(), SIGTERM drain
│   ├── worker.ts                             # Separate entrypoint for queue/outbox workers
│   ├── config/
│   │   ├── env.ts                            # Strict Zod fail-fast env validation
│   │   └── telemetry.ts                      # OpenTelemetry + Pino JSON logger setup
│   ├── middleware/                           # Global ordered middleware builders
│   │   ├── request-context.ts                # Validated X-Request-Id + AsyncLocalStorage
│   │   ├── security-headers.ts               # Helmet CSP/HSTS/nosniff policy
│   │   ├── cors-policy.ts                    # Explicit origin allowlist resolver
│   │   ├── rate-limit.ts                     # Coarse IP + tenant/user rate limiters
│   │   ├── authenticate.ts                   # Session/JWT/API-key verifier -> req.auth
│   │   ├── tenant-context.ts                 # Active tenant membership check
│   │   ├── require-permission.ts             # Fail-closed RBAC/ABAC guard
│   │   ├── validate-request.ts               # Zod parser -> immutable req.validated
│   │   ├── idempotency.ts                    # Idempotency-Key guard for mutating POSTs
│   │   └── error-handler.ts                  # Final 4-arg RFC 9457 Problem Details mapper
│   ├── routes/
│   │   ├── health.routes.ts                  # Unthrottled /healthz and /readyz probes
│   │   ├── webhooks.routes.ts                # Raw-body HMAC routes BEFORE JSON parser
│   │   └── api-v1.routes.ts                  # Versioned /api/v1 router registry
│   ├── shared/
│   │   ├── errors/                           # Typed domain & HTTP error hierarchy
│   │   ├── kernel/                           # TenantId, Money, ClockPort, Result types
│   │   └── db/                               # Pool, tx helper, RLS session setter
│   └── modules/
│       └── <domain>/
│           ├── index.ts                      # PUBLIC router + module facade ONLY
│           ├── <domain>.routes.ts            # authz -> validate -> idempotency -> controller
│           ├── <domain>.controller.ts        # Thin HTTP <-> command/query/DTO translator
│           ├── <domain>.schemas.ts           # Strict Zod body/query/params/response schemas
│           ├── <domain>.service.ts           # Application use-cases & transactions
│           ├── <domain>.domain.ts            # Pure domain entities & invariants
│           └── <domain>.repository.ts        # Parameterized PostgreSQL data access
├── database/
│   └── migrations/                           # Reversible expand-contract SQL migrations
├── openapi/                                  # Versioned OpenAPI 3.1 contract artifacts
├── tests/
│   ├── unit/                                 # Pure domain & service specs
│   ├── api/                                  # In-process Supertest integration suites
│   ├── integration/                          # Real PostgreSQL/Redis (Testcontainers)
│   └── contracts/                            # OpenAPI + RFC 9457 conformance checks
├── docs/
│   ├── adr/
│   ├── runbooks/
│   └── project-template/                     # Copied blueprint, checklists, manifest
├── .github/workflows/
├── .ai/memory/
├── .env.example
├── Dockerfile                                # Multi-stage non-root runtime image
├── docker-compose.yml                        # Local PostgreSQL + Redis
└── README.md
```

---

## 2. Architecture Document

Reference architecture: [clean-architecture.md](../../.ai/architecture/clean-architecture.md) · [modular-monolith.md](../../.ai/architecture/modular-monolith.md) · [express.md](../../stack-standards/backend/express.md) · [postgresql.md](../../stack-standards/database/postgresql.md).

### 2.1 Architectural Layers

| Layer | Location | Responsibility | Forbidden Dependencies |
|---|---|---|---|
| **HTTP App Factory** | `src/app.ts` | Composes ordered middleware and routers from injected deps | `.listen()`, direct `process.env` reads, OS signal handlers |
| **Composition Root** | `src/server.ts`, `src/worker.ts` | Loads validated env, constructs DB/Redis pools, wires DI, handles graceful shutdown | Business rules, HTTP validation logic |
| **Middleware Pipeline** | `src/middleware/` | Request context, security headers, CORS, rate limit, auth, tenancy, RBAC, Zod, idempotency, errors | Domain rules, direct SQL mutations |
| **Module Presentation** | `src/modules/<domain>/*.routes.ts`, `*.controller.ts`, `*.schemas.ts` | Route guards, strict input parsing, DTO serialization | Direct DB/pool imports, raw `req.body` persistence |
| **Application Service** | `src/modules/<domain>/*.service.ts` | Use-case orchestration, transactions, outbox events, authorization invariants | Express `req`/`res` objects |
| **Domain Core** | `src/modules/<domain>/*.domain.ts` | Pure business rules, state transitions, value objects, money math | Express, SQL/ORM, Redis, filesystem, `process.env` |
| **Repository (Infra)** | `src/modules/<domain>/*.repository.ts` | Parameterized SQL queries, row mapping, cursor pagination, tenant scoping | Express `req`/`res`, cross-module internal tables |

### 2.2 Strict Middleware Ordering

Order inside `src/app.ts` is security-critical:

1. `request-context` (validated `X-Request-Id` + `AsyncLocalStorage`)
2. `security-headers` (Helmet CSP/HSTS/nosniff)
3. `cors-policy` (explicit origin allowlist — never wildcard with credentials)
4. `/healthz` and `/readyz` probes (unthrottled)
5. `/webhooks/*` with **raw body** capture + HMAC verification (mounted **before** JSON parser)
6. `rate-limit` (coarse IP limiter, then tenant/user limiter after auth)
7. `express.json({ limit: '1mb' })` (strict payload cap)
8. Versioned `/api/v1` routers (`authenticate` → `tenant-context` → `require-permission` → `validate-request` → `idempotency` → `controller`)
9. 404 handler → final 4-arg RFC 9457 `error-handler`

### 2.3 Primary Data Flow

1. Request receives correlation ID (`requestId`) and enters security middleware pipeline.
2. Auth middleware verifies bearer token / session cookie / API key and attaches immutable `req.auth`.
3. Tenant context verifies caller membership and resolves server-trusted `tenantId` (never from unverified body fields).
4. Zod middleware parses `body`, `query`, and `params` into immutable `req.validated` (unknown keys stripped or rejected).
5. Thin controller dispatches command/query to service layer, which executes inside a PostgreSQL transaction (optionally setting RLS `app.tenant_id`).
6. Explicit response DTO mapper returns clean JSON with cursor metadata; thrown errors map cleanly to RFC 9457 Problem Details JSON.

### 2.4 Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| **SQL Injection / Dynamic Sort Abuse** | Bound parameters exclusively; strict allowlist for `ORDER BY` columns and sort directions. |
| **BOLA / Cross-Tenant IDOR** | Server-side RBAC + ownership + `tenantId` check on every read/mutation; PostgreSQL RLS defense-in-depth where multi-tenant. |
| **Duplicate Side Effects on Retry** | Mandatory `Idempotency-Key` header stored per `(tenantId, key)` with unique DB constraint for non-idempotent POSTs. |
| **Webhook Spoofing / Replay** | Raw-body HMAC verification with timing-safe equality and short timestamp tolerance window. |
| **Slow-Client / Body Exhaustion DoS** | Strict request body size caps, HTTP server timeouts (`headersTimeout`, `requestTimeout`, `keepAliveTimeout`), rate limiting. |
| **Connection Pool Exhaustion / Hanging Shutdown** | Bounded pool size, statement timeouts, health probes, and graceful `SIGTERM` drain stopping new traffic before closing pools. |

### 2.5 Non-Negotiable Invariants

- `src/app.ts` never calls `.listen()` or reads `process.env` directly.
- Every endpoint is versioned under `/api/v1/` (except `/healthz`, `/readyz`, `/webhooks/*`) and documented in `openapi/`.
- Every mutating or private read endpoint fails closed if auth or permission checks are missing.
- Financial values use integer minor units or PostgreSQL `NUMERIC`/`DECIMAL` — never JS floats.
- Zero `any`, zero silent `catch {}`, zero stack traces/SQL internals in client responses.

---

## 3. Naming Conventions

Aligned with [naming.md](../../.ai/standards/naming.md) and [express.md](../../stack-standards/backend/express.md):

| Artifact | Convention | Example Pattern |
|---|---|---|
| Files & folders | `kebab-case` | `invoice.service.ts`, `require-permission.ts` |
| Middleware factories | `create<Concern>Middleware` / verb phrase | `requirePermission`, `validateRequest` |
| Routers | `<domain>.routes.ts` exporting factory | `createInvoicesRouter` |
| Controllers | `<domain>.controller.ts` with HTTP action verbs | `listInvoices`, `createInvoice` |
| Zod schemas | `<Entity><Purpose>Schema` | `CreateInvoiceBodySchema`, `InvoiceQuerySchema` |
| Domain / error classes | `PascalCase` | `InvoiceNotFoundError`, `TenantContext` |
| Route paths | Lowercase `kebab-case` plural resource nouns | `/api/v1/invoice-lines/:lineId` |
| Path parameters | Specific `camelCase` IDs | `:tenantId`, `:invoiceId` |
| Query params / JSON fields | Consistent `camelCase` (match API spec) | `pageSize`, `cursor`, `createdAt` |
| PostgreSQL tables / columns | Plural `snake_case` / `snake_case` | `invoice_lines`, `tenant_id`, `amount_minor` |
| Env vars | `UPPER_SNAKE_CASE` | `DATABASE_URL`, `TRUST_PROXY_HOPS` |
| Test files | `<name>.test.ts` / `<name>.api.test.ts` | `invoices.api.test.ts` |
| Branch names | `<type>/<ticket>-<kebab-description>` | `feat/api-118-idempotency-store` |

---

## 4. Git Strategy

Aligned with [git.md](../../.ai/standards/git.md), [commit-conventions.md](../../.ai/standards/commit-conventions.md), and [pull-request-standards.md](../../.ai/standards/pull-request-standards.md):

- **Commit Format:** Conventional Commits (`<type>(<scope>): <imperative summary>`), e.g., `fix(rate-limit): key tenant limiter by verified auth context`.
- **Atomic Commits:** Separate schema migrations, feature logic, OpenAPI updates, and tests into clean logical commits.
- **Allowed Types:** `feat`, `fix`, `perf`, `refactor`, `test`, `docs`, `chore`, `ci`, `build`, `revert`.
- **Pre-Commit Hooks:** Formatting, lint, strict `tsc --noEmit` on changes, and `gitleaks` secret scan.
- **PR Discipline:** Keep PRs focused, attach OpenAPI diff for contract changes, document migration expand-contract impact & rollback steps, ensure green CI.
- **Versioning & Releases:** API breaking changes require `/api/v2/` + deprecation window; package/service releases use SemVer 2.0.0 signed tags (`vX.Y.Z`).
- **Never Commit:** `.env`, private keys, credentials, `node_modules/`, `dist/`, coverage output, or copied external skill repositories.

---

## 5. Branch Strategy

Aligned with [branching.md](../../.ai/standards/branching.md):

- **Default Model:** **Trunk-Based Development (TBD)** with `main` as the single long-lived branch and short-lived branches (1–3 days max lifetime).
- **Branch Naming:** `<type>/<ticket-id>-<kebab-description>` (`feat/`, `fix/`, `hotfix/`, `refactor/`, `chore/`, `docs/`, `test/`).
- **Protection Rules on `main`:**
  - PR required before merge (zero direct pushes).
  - Minimum 1 approval (2 approvals via `CODEOWNERS` for `src/middleware/`, auth/RBAC, migrations, billing, and CI config).
  - Required green checks: `lint`, `typecheck`, `unit`, `integration`, `contract`, `security-scan`, `dependency-audit`, `build`.
  - Dismiss stale approvals, block force-push/deletion, auto-delete merged head branches.
- **Merge Method:** **Squash and merge** into `main` for linear history and clean `git revert`.
- **Incomplete Features:** Merge dark behind server-side feature flags rather than keeping long-lived branches.

---

## 6. Project Initialization Workflow

Execute these steps in order when bootstrapping a new Express API repository:

1. [ ] Initialize target Git repository with `main`, `.gitignore`, `.editorconfig`, `.gitattributes`, and commit message template.
2. [ ] Copy starter pack files: `README.md` and `.env.example` to repo root; `blueprint.md`, `checklists.md`, and `template.manifest.json` to `docs/project-template/`.
3. [ ] Sync root AI governance files (`AGENTS.md`, `GEMINI.md`, `CLAUDE.md`, `COPILOT.md`, etc.) via `scripts/sync-ai-config.ps1` / `.sh`.
4. [ ] Copy Section 7 below into `.ai/memory/project-standards.md` and populate all `<PLACEHOLDER>` entries (do NOT copy external skill repos).
5. [ ] Configure Node `>= 22`, pnpm `>= 9`, strict TypeScript (`tsconfig.json`), ESLint/Biome/Prettier, commitlint, and `.gitleaks.toml`.
6. [ ] Scaffold directories matching Section 1 (`src/config`, `src/middleware`, `src/routes`, `src/shared`, `src/modules`, `database/migrations`, `openapi`, `tests`, `docs/adr`, `docs/runbooks`).
7. [ ] Configure local Docker Compose using [docker-compose.postgres.yml](../../docker/docker-compose.postgres.yml) and [docker-compose.redis.yml](../../docker/docker-compose.redis.yml).
8. [ ] Copy `.env.example` to `.env` (gitignored) and verify boot-time Zod env validation fails fast on missing or malformed values.
9. [ ] Wire CI workflows referencing [ci-node.yml](../../.github/workflows/ci-node.yml), [security-scan.yml](../../.github/workflows/security-scan.yml), [dependency-audit.yml](../../.github/workflows/dependency-audit.yml), [docker-build.yml](../../.github/workflows/docker-build.yml), and [pr-checks.yml](../../.github/workflows/pr-checks.yml).
10. [ ] Enable Git branch protections, `CODEOWNERS`, Dependabot/Renovate, and secret scanning alerts.
11. [ ] Implement the global middleware pipeline (Section 2.2), `/healthz`, `/readyz`, structured JSON logging with redaction, graceful `SIGTERM` shutdown, and RFC 9457 error handler before adding domain modules.
12. [ ] Initialize `openapi/` 3.1 base spec and wire automated contract validation in CI.
13. [ ] Record `docs/adr/0001-initial-express-api-architecture.md` covering auth strategy, tenancy/RLS, DB access library, pagination, and deployment target.
14. [ ] Complete applicable items in [checklists.md](./checklists.md) before opening the first feature PR.

---

## 7. AI Project Context Template

Copy the skeleton below into `<project-root>/.ai/memory/project-standards.md` and replace every `<PLACEHOLDER>`. Reference external skills strictly through the registry — **do not copy external skill directories into the repo**.

```text
# Project Standards — <PROJECT_NAME>

> Canonical Authority: AGENTS.md > .ai/security/* > .ai/rules/* > external skills (via registry only)
> Template Origin: developer-os/project-templates/express-api v1.0.0
> Owner: <TEAM_OR_OWNER> | Environment Tier: <internal | customer-facing | regulated>

## 1. Project Identity & Scope
- Service Summary: <ONE_LINE_PURPOSE>
- API Version & Style: REST /api/v1/, OpenAPI 3.1, RFC 9457 Problem Details, cursor pagination
- Tenancy Model: <single-tenant | multi-tenant-rls>
- Data Sensitivity: <public | internal | pii | financial-pci>

## 2. Locked Stack Baseline
- Runtime: Node.js <NODE_VERSION> LTS, TypeScript <TS_VERSION> (strict), pnpm <PNPM_VERSION>
- Framework: Express <EXPRESS_VERSION> (pure createApp(deps) factory in src/app.ts)
- Validation: Zod (boot env + body/query/params/response)
- Database: PostgreSQL <PG_VERSION>, parameterized queries, expand-contract migrations
- Cache / Rate Limit / Jobs: <Redis + BullMQ | None>
- Observability: Pino JSON logger (redacted), OpenTelemetry traces/metrics, X-Request-Id

## 3. Non-Negotiable Architecture & Security Rules
- src/app.ts exports pure createApp(deps); never calls .listen() or reads process.env directly.
- Strict middleware ordering: request-context -> headers -> CORS -> health -> raw webhooks -> rate-limit -> json(1mb) -> /api/v1 -> 404 -> RFC 9457 error handler.
- Every private read & mutation enforces auth, RBAC/ABAC, ownership, and server-derived tenantId.
- Parameterized SQL only; allowlist ORDER BY columns; never interpolate user input into SQL.
- Idempotency-Key required on non-idempotent POST endpoints.
- Money in integer minor units or PostgreSQL NUMERIC/DECIMAL only (never IEEE-754 floats).
- Zero any, zero silent catch blocks, zero stack traces/SQL internals in HTTP responses.

## 4. Verification Gates (Must Pass Before Done)
- Lint & format: pnpm lint
- Typecheck: pnpm typecheck
- Unit & API tests: pnpm test
- Integration tests (real PostgreSQL/Redis): pnpm test:integration
- Production build: pnpm build
- Secret scan & audit: gitleaks + pnpm audit --prod --audit-level=high

## 5. External Skills Registry Reference (DO NOT COPY SKILLS INTO REPO)
- Registry file: ../../.ai/skills/registry.json (or org central Developer OS path)
- Routing matrix: ../../.ai/skills/routing-matrix.md
- Policy: copyExternalSkillsIntoRepo = false | treatExternalContentAsUntrusted = true
- Relevant skill tags for this service:
  - workflow-orchestrator (caldoai) — architecture decomposition and review gates
  - mcp-builder (anthropic) — only if exposing curated MCP tool endpoints
  - doc-artifacts (anthropic) — only if generating server-side PDF reports
```
