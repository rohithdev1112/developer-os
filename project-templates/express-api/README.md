# Express API Project Starter Template

> **Template ID:** `express-api` · **Version:** `1.0.0` · **Module:** Module 5 (`project-templates`)  
> **Type:** Zero-source-code, reusable starter pack (documentation, blueprint, checklists, manifest, and env template only).  
> **Authority:** [AGENTS.md](../../AGENTS.md) · [Standards Index (Module 3)](../../.ai/standards/README.md) · [Stack Standards (Module 4)](../../stack-standards/README.md)

---

## 1. Overview

Production-ready starter pack for standalone **Node.js + Express + TypeScript** REST APIs backed by **PostgreSQL** and optional **Redis**. Designed around a pure `createApp(deps)` factory, versioned `/api/v1/` routes, strict Zod validation, RBAC/ABAC + tenant isolation, idempotent mutations, OpenAPI 3.1 contracts, RFC 9457 Problem Details error payloads, and OpenTelemetry observability.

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
| HTTP Framework | Express | Express 5 (or async-safe Express 4), pure `createApp(deps)` factory | [express.md](../../stack-standards/backend/express.md) |
| Validation | Zod | Strict body, query, params, response, and boot-time env schemas | [zod.md](../../stack-standards/frontend/zod.md) |
| Database | PostgreSQL | `16` / `17`, parameterized queries, expand-contract migrations, optional RLS | [postgresql.md](../../stack-standards/database/postgresql.md) |
| Cache / Rate Limit / Jobs | Redis (optional) | `7+` for distributed rate limiting, idempotency cache, BullMQ workers | [redis.md](../../.ai/database/redis.md) |
| API Contract & Errors | OpenAPI 3.1 + RFC 9457 | Versioned `/api/v1/`, cursor pagination, `Idempotency-Key` support | [api-standards.md](../../.ai/standards/api-standards.md) |
| Observability | Pino + OpenTelemetry | Structured JSON logs with redaction, `X-Request-Id`, traces, metrics | [logging-standards.md](../../.ai/standards/logging-standards.md) |
| Package Manager | pnpm | `>= 9.0.0` with frozen lockfile in CI | [dependency-standards.md](../../.ai/standards/dependency-standards.md) |

---

## 3. Quickstart Commands

Run commands inside your target repository (never modify Developer OS directly).

1. **Copy starter files** — Copy `blueprint.md`, `checklists.md`, and `template.manifest.json` into `docs/project-template/`; copy `README.md` and `.env.example` to repository root.
2. **Create local environment file** — Copy `.env.example` to `.env` and populate local values (keep `.env` gitignored).
3. **Sync AI agent contracts** — Run `../../scripts/sync-ai-config.ps1` (Windows) or `../../scripts/sync-ai-config.sh` (POSIX) pointing at the target repository.
4. **Install dependencies** — Run `pnpm install --frozen-lockfile` once `package.json` and `pnpm-lock.yaml` are initialized.
5. **Start local database & cache** — Launch PostgreSQL and Redis via [docker-compose.postgres.yml](../../docker/docker-compose.postgres.yml) and [docker-compose.redis.yml](../../docker/docker-compose.redis.yml).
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
- Validate all environment variables at boot via a strict Zod schema (`src/config/env.ts`) and fail fast if invalid per [env-config-standards.md](../../.ai/standards/env-config-standards.md).
- Configure `TRUST_PROXY_HOPS` explicitly to match your reverse proxy / ingress topology so rate limits and IP logging cannot be spoofed.
- Store production credentials in a vault / secret manager, never in git or container images.

---

## 5. Governance, Security, Testing, Deployment & Docs

| Domain | Primary References |
|---|---|
| Agent Contract & Memory | [AGENTS.md](../../AGENTS.md) · [project-standards.md](../../.ai/memory/project-standards.md) · [forbidden-patterns.md](../../.ai/memory/forbidden-patterns.md) · [security-baseline.md](../../.ai/memory/security-baseline.md) |
| Module 3 Standards | [Standards Index](../../.ai/standards/README.md) · [base-contract.md](../../.ai/standards/base-contract.md) · [api-standards.md](../../.ai/standards/api-standards.md) · [error-standards.md](../../.ai/standards/error-standards.md) · [logging-standards.md](../../.ai/standards/logging-standards.md) · [database-standards.md](../../.ai/standards/database-standards.md) |
| Security | [Security Index](../../.ai/security/README.md) · [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md) · [owasp-top10.md](../../.ai/security/owasp-top10.md) · [sql-injection.md](../../.ai/security/sql-injection.md) · [rate-limiting.md](../../.ai/security/rate-limiting.md) · [webhook-security.md](../../.ai/security/webhook-security.md) · [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md) |
| Database | [postgresql.md](../../.ai/database/postgresql.md) · [migrations.md](../../.ai/database/migrations.md) · [redis.md](../../.ai/database/redis.md) |
| Testing | [Testing Index](../../.ai/testing/README.md) · [unit-integration.md](../../.ai/testing/unit-integration.md) · [api-contract.md](../../.ai/testing/api-contract.md) |
| Performance | [Performance Index](../../.ai/performance/README.md) · [nodejs-api.md](../../.ai/performance/nodejs-api.md) · [database-tuning.md](../../.ai/performance/database-tuning.md) |
| Docker & CI/CD | [docker/README.md](../../docker/README.md) · [node-api.Dockerfile](../../docker/node-api.Dockerfile) · [docker-compose.postgres.yml](../../docker/docker-compose.postgres.yml) · [docker-compose.redis.yml](../../docker/docker-compose.redis.yml) · [security-hardening.md](../../docker/security-hardening.md) · [ci-node.yml](../../.github/workflows/ci-node.yml) · [security-scan.yml](../../.github/workflows/security-scan.yml) · [dependency-audit.yml](../../.github/workflows/dependency-audit.yml) |
| Deployment & Checklists | [deployment-standards.md](../../.ai/standards/deployment-standards.md) · [checklists/README.md](../../checklists/README.md) · [api-design.md](../../checklists/api-design.md) · [owasp-asvs.md](../../checklists/owasp-asvs.md) · [database-migration.md](../../checklists/database-migration.md) · [Pack Checklists](./checklists.md) |
| External Skills Registry | [registry.json](../../.ai/skills/registry.json) · [routing-matrix.md](../../.ai/skills/routing-matrix.md) (reference only — never copy external skill repos) |
