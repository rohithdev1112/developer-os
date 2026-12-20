# Next.js Project Starter Template

> **Template ID:** `nextjs` · **Version:** `1.0.0` · **Module:** Module 5 (`project-templates`)  
> **Type:** Zero-source-code, reusable starter pack (documentation, blueprint, checklists, manifest, and env template only).  
> **Authority:** [AGENTS.md](../../AGENTS.md) · [Standards Index (Module 3)](../../.ai/standards/README.md) · [Stack Standards (Module 4)](../../stack-standards/README.md)

---

## 1. Overview

Production-ready starter pack for full-stack **Next.js 15+ App Router** TypeScript applications combining thin RSC routing (`src/app/`), feature-first UI/actions (`src/features/`), strictly isolated `server-only` Data Access & domain modules (`src/server/`), PostgreSQL with RLS/transactions, and hardened Edge middleware security headers.

This pack contains **no application source code**. Copy its artifacts into a new repository to establish consistent architecture, security gates, naming conventions, git workflow, AI context, and launch checklists from day one.

### Primary Contents

| File | Purpose |
|---|---|
| [README.md](./README.md) | Template overview, stack matrix, quickstart, and governance links |
| [blueprint.md](./blueprint.md) | Folder structure, architecture, naming, git/branch strategy, initialization workflow, AI context skeleton |
| [checklists.md](./checklists.md) | Operational dependency, security, performance, testing, deployment, docs, and DoD checklists |
| [template.manifest.json](./template.manifest.json) | Machine-readable metadata for tooling, CI, Docker, standards, and skill tags |
| [.env.example](./.env.example) | Placeholder-only environment template (never commit a populated `.env`) |

---

## 2. Technology Stack

| Layer | Standard Choice | Baseline / Notes | Stack Standard |
|---|---|---|---|
| Runtime | Node.js | `>= 22.0.0` LTS | [nodejs.md](../../stack-standards/backend/nodejs.md) |
| Framework | Next.js (App Router) | `15+`, RSC-first, `standalone` container output | [nextjs.md](../../stack-standards/frontend/nextjs.md) |
| UI Library | React | `19+`, leaf `'use client'` boundaries | [react.md](../../stack-standards/frontend/react.md) |
| Language | TypeScript | `>= 5.7.2` (`strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`) | [typescript.md](../../stack-standards/frontend/typescript.md) |
| Styling | Tailwind CSS | Design tokens, WCAG 2.2 AA contrast, reduced motion | [tailwind.md](../../stack-standards/frontend/tailwind.md) |
| Validation | Zod | Boot-time env, Server Action & Route Handler schemas | [zod.md](../../stack-standards/frontend/zod.md) |
| Forms & State | React Hook Form / TanStack Query / Zustand | Minimal client state; server data via RSC/DAL | [react-hook-form.md](../../stack-standards/frontend/react-hook-form.md) · [react-query.md](../../stack-standards/frontend/react-query.md) · [zustand.md](../../stack-standards/frontend/zustand.md) |
| Database | PostgreSQL | `16` / `17` with parameterized Drizzle/Prisma + optional RLS | [postgresql.md](../../stack-standards/database/postgresql.md) |
| Cache / Rate Limit | Redis (optional) | `7+` for rate limiting, tenant-scoped caching, jobs | [redis.md](../../.ai/database/redis.md) |
| Package Manager | pnpm | `>= 9.0.0` with frozen lockfile in CI | [dependency-standards.md](../../.ai/standards/dependency-standards.md) |

---

## 3. Quickstart Commands

Run commands inside your target repository (never modify Developer OS directly).

1. **Copy starter files** — Copy `blueprint.md`, `checklists.md`, and `template.manifest.json` into `docs/project-template/`; copy `README.md` and `.env.example` to repository root.
2. **Create local environment file** — Copy `.env.example` to `.env.local` and fill local placeholder values (keep `.env.local` gitignored).
3. **Sync AI agent contracts** — Run `../../scripts/sync-ai-config.ps1` (Windows) or `../../scripts/sync-ai-config.sh` (POSIX) pointing at the target repository.
4. **Install dependencies** — Run `pnpm install --frozen-lockfile` once `package.json` and `pnpm-lock.yaml` are initialized.
5. **Start local database & cache** — Launch PostgreSQL and Redis using [docker-compose.nextjs.yml](../../docker/docker-compose.nextjs.yml), [docker-compose.postgres.yml](../../docker/docker-compose.postgres.yml), and [docker-compose.redis.yml](../../docker/docker-compose.redis.yml).
6. **Run quality gates** — Execute:

```text
pnpm lint
pnpm typecheck
pnpm test
pnpm test:e2e
pnpm build
```

7. **Run secret scan before commit** — Execute `../../scripts/check-secrets.ps1` or `gitleaks detect --source . --redact`.

---

## 4. Environment Configuration Note

- Use [.env.example](./.env.example) as the sole committed environment contract.
- Every secret value MUST use placeholders (`CHANGE_ME`, `YOUR_*`, `REPLACE_WITH_*`, `example.com`).
- Validate all server and public env vars at boot via Zod (`src/env.ts` / `src/server/config/env.ts`) per [env-config-standards.md](../../.ai/standards/env-config-standards.md).
- **Never** prefix secrets with `NEXT_PUBLIC_` — Next.js inlines `NEXT_PUBLIC_*` values verbatim into browser bundles.
- Store production secrets in a managed secret manager / platform vault, never in git or Docker images.

---

## 5. Governance, Security, Testing, Deployment & Docs

| Domain | Primary References |
|---|---|
| Agent Contract & Memory | [AGENTS.md](../../AGENTS.md) · [project-standards.md](../../.ai/memory/project-standards.md) · [forbidden-patterns.md](../../.ai/memory/forbidden-patterns.md) · [security-baseline.md](../../.ai/memory/security-baseline.md) |
| Module 3 Standards | [Standards Index](../../.ai/standards/README.md) · [base-contract.md](../../.ai/standards/base-contract.md) · [nextjs.md layout](../../.ai/standards/folder-structures/nextjs.md) · [api-standards.md](../../.ai/standards/api-standards.md) · [error-standards.md](../../.ai/standards/error-standards.md) · [logging-standards.md](../../.ai/standards/logging-standards.md) |
| Security | [Security Index](../../.ai/security/README.md) · [owasp-top10.md](../../.ai/security/owasp-top10.md) · [headers.md](../../.ai/security/headers.md) · [xss.md](../../.ai/security/xss.md) · [csrf.md](../../.ai/security/csrf.md) · [sql-injection.md](../../.ai/security/sql-injection.md) · [webhook-security.md](../../.ai/security/webhook-security.md) · [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md) |
| Database | [postgresql.md](../../.ai/database/postgresql.md) · [migrations.md](../../.ai/database/migrations.md) · [database-standards.md](../../.ai/standards/database-standards.md) |
| Testing | [Testing Index](../../.ai/testing/README.md) · [unit-integration.md](../../.ai/testing/unit-integration.md) · [e2e-playwright.md](../../.ai/testing/e2e-playwright.md) |
| Performance | [Performance Index](../../.ai/performance/README.md) · [web-vitals.md](../../.ai/performance/web-vitals.md) · [react-rendering.md](../../.ai/performance/react-rendering.md) · [caching-strategies.md](../../.ai/performance/caching-strategies.md) |
| Docker & CI/CD | [docker/README.md](../../docker/README.md) · [docker-compose.nextjs.yml](../../docker/docker-compose.nextjs.yml) · [nextjs.Dockerfile](../../docker/nextjs.Dockerfile) · [security-hardening.md](../../docker/security-hardening.md) · [ci-nextjs.yml](../../.github/workflows/ci-nextjs.yml) · [security-scan.yml](../../.github/workflows/security-scan.yml) · [docker-build.yml](../../.github/workflows/docker-build.yml) |
| Deployment & Checklists | [deployment-standards.md](../../.ai/standards/deployment-standards.md) · [checklists/README.md](../../checklists/README.md) · [owasp-asvs.md](../../checklists/owasp-asvs.md) · [frontend-ui.md](../../checklists/frontend-ui.md) · [performance-web.md](../../checklists/performance-web.md) · [Pack Checklists](./checklists.md) |
| External Skills Registry | [registry.json](../../.ai/skills/registry.json) · [routing-matrix.md](../../.ai/skills/routing-matrix.md) (reference only — never copy external skill repos) |
