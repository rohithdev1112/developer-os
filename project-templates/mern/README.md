# MERN Stack Project Starter Template

> **Template ID:** `mern` · **Version:** `1.0.0` · **Module:** Module 5 (`project-templates`)  
> **Type:** Zero-source-code, reusable starter pack (documentation, blueprint, checklists, manifest, and env template only).  
> **Authority:** [AGENTS.md](../../AGENTS.md) · [Standards Index (Module 3)](../../.ai/standards/README.md) · [Stack Standards (Module 4)](../../stack-standards/README.md)

---

## 1. Overview

Production-ready TypeScript starter pack for full-stack **MERN** applications (**MongoDB**, **Express**, **React**, **Node.js**) structured as a pnpm monorepo with Clean Architecture boundaries, strict Zod request/contract validation, replica-set MongoDB transactions, and a feature-first Vite React SPA.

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
| Language | TypeScript | `>= 5.7.2` (`strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`) | [typescript.md](../../stack-standards/frontend/typescript.md) |
| Package Manager | pnpm | `>= 9.0.0` workspaces (optional Turborepo for scale) | [dependency-standards.md](../../.ai/standards/dependency-standards.md) |
| Backend API | Express | Express 5 (or async-safe Express 4), modular monolith, RFC 9457 errors | [express.md](../../stack-standards/backend/express.md) |
| Database | MongoDB | `7+` **replica set** required for multi-document transactions | [mongodb.md](../../.ai/database/mongodb.md) |
| Cache / Queues | Redis (optional) | `7+` for rate limits, sessions, BullMQ background jobs | [redis.md](../../.ai/database/redis.md) |
| Frontend SPA | React + Vite | React `19+`, feature-first SPA, TanStack Query, React Hook Form | [react.md](../../stack-standards/frontend/react.md) |
| Validation & Contracts | Zod | Shared pure schemas in `packages/contracts` | [zod.md](../../stack-standards/frontend/zod.md) |
| Styling | Tailwind CSS | Design tokens, WCAG 2.2 AA contrast, reduced motion | [tailwind.md](../../stack-standards/frontend/tailwind.md) |
| Server State | TanStack Query | Scoped query keys, cookie credentials, CSRF integration | [react-query.md](../../stack-standards/frontend/react-query.md) |
| Client State | Zustand (minimal) | Ephemeral UI state only — never server data or secrets | [zustand.md](../../stack-standards/frontend/zustand.md) |

---

## 3. Quickstart Commands

Replace `<PROJECT_NAME>` with your repository slug and run commands inside your target repository (never modify Developer OS directly).

1. **Copy starter files** — Copy `blueprint.md`, `checklists.md`, and `template.manifest.json` into `docs/project-template/`; copy `README.md` and `.env.example` to repository root.
2. **Create local environment file** — Copy `.env.example` to `.env` and fill local placeholder values (keep `.env` gitignored).
3. **Sync AI agent contracts** — Run `../../scripts/sync-ai-config.ps1` (Windows) or `../../scripts/sync-ai-config.sh` (POSIX) pointing at the target repository.
4. **Install workspace dependencies** — Run `pnpm install --frozen-lockfile` once `package.json` and `pnpm-lock.yaml` are initialized.
5. **Start local infrastructure** — Launch MongoDB (replica set) and Redis with Docker Compose using [docker-compose.mern.yml](../../docker/docker-compose.mern.yml) and [docker-compose.redis.yml](../../docker/docker-compose.redis.yml).
6. **Run quality gates** — Execute:

```text
pnpm lint
pnpm typecheck
pnpm test
pnpm test:integration
pnpm build
```

7. **Run secret scan before commit** — Execute `../../scripts/check-secrets.ps1` or `gitleaks detect --source . --redact`.

---

## 4. Environment Configuration Note

- Use [.env.example](./.env.example) as the sole committed environment contract.
- Every secret value MUST use placeholders (`CHANGE_ME`, `YOUR_*`, `REPLACE_WITH_*`, `example.com`).
- Validate all runtime variables at boot using a strict Zod env schema and fail fast on missing or invalid values per [env-config-standards.md](../../.ai/standards/env-config-standards.md).
- Never expose server secrets through Vite client prefixes (`VITE_*`); anything prefixed `VITE_` is bundled publicly to the browser.
- Store production secrets in a managed secret manager / vault, never in `.env` files, CI logs, or container images.

---

## 5. Governance, Security, Testing, Deployment & Docs

| Domain | Primary References |
|---|---|
| Agent Contract & Memory | [AGENTS.md](../../AGENTS.md) · [project-standards.md](../../.ai/memory/project-standards.md) · [forbidden-patterns.md](../../.ai/memory/forbidden-patterns.md) · [security-baseline.md](../../.ai/memory/security-baseline.md) |
| Module 3 Standards | [Standards Index](../../.ai/standards/README.md) · [base-contract.md](../../.ai/standards/base-contract.md) · [mern.md layout](../../.ai/standards/folder-structures/mern.md) · [api-standards.md](../../.ai/standards/api-standards.md) · [error-standards.md](../../.ai/standards/error-standards.md) · [logging-standards.md](../../.ai/standards/logging-standards.md) |
| Security | [Security Index](../../.ai/security/README.md) · [owasp-top10.md](../../.ai/security/owasp-top10.md) · [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md) · [nosql-injection.md](../../.ai/security/nosql-injection.md) · [xss.md](../../.ai/security/xss.md) · [csrf.md](../../.ai/security/csrf.md) · [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md) |
| Testing | [Testing Index](../../.ai/testing/README.md) · [unit-integration.md](../../.ai/testing/unit-integration.md) · [api-contract.md](../../.ai/testing/api-contract.md) · [e2e-playwright.md](../../.ai/testing/e2e-playwright.md) |
| Performance | [Performance Index](../../.ai/performance/README.md) · [nodejs-api.md](../../.ai/performance/nodejs-api.md) · [react-rendering.md](../../.ai/performance/react-rendering.md) · [web-vitals.md](../../.ai/performance/web-vitals.md) |
| Docker & CI/CD | [docker/README.md](../../docker/README.md) · [docker-compose.mern.yml](../../docker/docker-compose.mern.yml) · [node-api.Dockerfile](../../docker/node-api.Dockerfile) · [security-hardening.md](../../docker/security-hardening.md) · [ci-node.yml](../../.github/workflows/ci-node.yml) · [security-scan.yml](../../.github/workflows/security-scan.yml) · [dependency-audit.yml](../../.github/workflows/dependency-audit.yml) |
| Deployment & Checklists | [deployment-standards.md](../../.ai/standards/deployment-standards.md) · [checklists/README.md](../../checklists/README.md) · [owasp-asvs.md](../../checklists/owasp-asvs.md) · [production-launch.md](../../checklists/production-launch.md) · [Pack Checklists](./checklists.md) |
| External Skills Registry | [registry.json](../../.ai/skills/registry.json) · [routing-matrix.md](../../.ai/skills/routing-matrix.md) (reference only — never copy external skill repos) |
