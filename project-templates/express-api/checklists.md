# Express API Operational Checklists

> **Template ID:** `express-api` · **Companion:** [blueprint.md](./blueprint.md) · [README.md](./README.md)  
> **Master Checklists:** [checklists/README.md](../../checklists/README.md) · [api-design.md](../../checklists/api-design.md) · [owasp-asvs.md](../../checklists/owasp-asvs.md) · [database-migration.md](../../checklists/database-migration.md)

Complete every applicable item before milestone gates and production launch. Mark `N/A` explicitly with rationale where a control does not apply.

---

## 1. Dependency Checklist

Aligned with [dependency-standards.md](../../.ai/standards/dependency-standards.md) and [supply-chain.md](../../.ai/security/supply-chain.md):

- [ ] Node.js `>= 22.0.0` LTS and pnpm `>= 9.0.0` pinned in `package.json` (`engines` / `packageManager`) and `.node-version`.
- [ ] `pnpm-lock.yaml` committed; CI installs exclusively with `pnpm install --frozen-lockfile`.
- [ ] Zero unused, abandoned, or duplicate HTTP/validation/DB packages.
- [ ] Production dependency licenses reviewed against organization policy.
- [ ] Automated dependency update PRs configured (Renovate / Dependabot) with review gates.
- [ ] `pnpm audit --prod --audit-level=high` passes (or documented waiver with ticket and expiry).
- [ ] External AI skills referenced via [registry.json](../../.ai/skills/registry.json) — zero copied external skill repos.

---

## 2. Security Checklist

Aligned with [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md), [sql-injection.md](../../.ai/security/sql-injection.md), [rate-limiting.md](../../.ai/security/rate-limiting.md), [webhook-security.md](../../.ai/security/webhook-security.md), and [security-audit.md](../../checklists/security-audit.md):

- [ ] Strict middleware order verified: request-context → Helmet → CORS allowlist → probes → raw webhooks → rate limit → `express.json({ limit: '1mb' })` → `/api/v1` → 404 → RFC 9457 error handler.
- [ ] Every endpoint enforces server-side authentication, RBAC/ABAC permission check, resource ownership, and `tenantId` scope (fail closed).
- [ ] All body, query, params, and header inputs parsed via strict Zod schemas into immutable `req.validated` (unknown keys rejected/stripped).
- [ ] SQL queries use bound parameters exclusively; `ORDER BY` / filter columns validated against explicit allowlists.
- [ ] Multi-tenant PostgreSQL tables enforce `tenant_id` predicates (and RLS policies where enabled).
- [ ] Password hashing uses Argon2id (or bcrypt cost `>= 12`); JWT/API key verification uses timing-safe checks and short token lifetimes.
- [ ] `TRUST_PROXY_HOPS` explicitly configured so client IPs and rate limits cannot be spoofed via `X-Forwarded-For`.
- [ ] Distributed rate limiting enforced per IP and per tenant/user, with stricter limits on auth and expensive endpoints.
- [ ] Webhook routes capture raw request body and verify HMAC signatures + timestamp replay window before JSON parsing.
- [ ] CORS uses explicit allowlist origins (never `*` with `credentials: true`).
- [ ] `Idempotency-Key` enforced on non-idempotent POST operations (payments, orders, invoices, provisioning).
- [ ] Structured JSON logs redact `Authorization`, `Cookie`, passwords, tokens, API keys, and PII.
- [ ] Error handler returns RFC 9457 Problem Details JSON without stack traces, SQL errors, or internal table names.
- [ ] Zero secrets in git, `.env.example`, or Docker build layers; `gitleaks` and SAST pass cleanly.

---

## 3. Performance Checklist

Aligned with [nodejs-api.md](../../.ai/performance/nodejs-api.md), [database-tuning.md](../../.ai/performance/database-tuning.md), and [caching-strategies.md](../../.ai/performance/caching-strategies.md):

- [ ] Every foreign key, `tenant_id` column, and hot filter/sort predicate indexed in PostgreSQL and verified with `EXPLAIN ANALYZE`.
- [ ] All list endpoints enforce cursor pagination (preferred) with hard maximum `pageSize` cap (no unbounded `SELECT *`).
- [ ] Zero N+1 queries inside loops; batch lookups or SQL joins used instead.
- [ ] DB connection pool size, idle timeout, and `statement_timeout` explicitly tuned to match replica count and DB limits.
- [ ] HTTP server timeouts tuned (`headersTimeout`, `requestTimeout`, `keepAliveTimeout`) to sit safely behind reverse proxy/LB.
- [ ] Response compression and caching (`ETag`, `Cache-Control`) configured carefully (never caching private tenant data publicly).
- [ ] Expensive background tasks (emails, exports, webhooks, heavy reports) offloaded to BullMQ / outbox workers.
- [ ] Event-loop lag, p95/p99 latency, throughput, error rate, and DB pool saturation load-tested and alerted.

---

## 4. Testing Checklist

Aligned with [testing-standards.md](../../.ai/standards/testing-standards.md), [unit-integration.md](../../.ai/testing/unit-integration.md), and [api-contract.md](../../.ai/testing/api-contract.md):

- [ ] Unit tests cover pure domain entities, state transitions, money math, and edge cases.
- [ ] In-process Supertest API tests exercise the real `createApp(deps)` middleware pipeline without binding random ports.
- [ ] Integration tests run against real PostgreSQL (and Redis when used) containers via Testcontainers/Docker.
- [ ] Authorization and multi-tenant isolation tests verify Tenant A / unprivileged roles cannot access or mutate Tenant B records.
- [ ] SQL injection, invalid UUID/param, oversized body, and unknown-key rejection tests pass.
- [ ] Idempotency tests confirm duplicate POST requests with the same `Idempotency-Key` replay cleanly without double writes.
- [ ] Webhook signature tests verify invalid signatures and stale timestamps are rejected with `401`/`400`.
- [ ] OpenAPI 3.1 contract conformance tests verify status codes, response shapes, and RFC 9457 error bodies.
- [ ] Every resolved bug includes a deterministic regression test.

---

## 5. Deployment Checklist

Aligned with [deployment-standards.md](../../.ai/standards/deployment-standards.md), [docker-standards.md](../../.ai/standards/docker-standards.md), [security-hardening.md](../../docker/security-hardening.md), and [pre-release.md](../../checklists/pre-release.md):

- [ ] Multi-stage [node-api.Dockerfile](../../docker/node-api.Dockerfile) runs as non-root user on pinned minimal base image.
- [ ] `.dockerignore` excludes `.env`, `.git`, `node_modules`, tests, and coverage ([dockerignore.node](../../docker/dockerignore.node)).
- [ ] Migrations follow reversible expand-contract pattern and are tested against production-scale data copy.
- [ ] Least-privilege PostgreSQL runtime user separated from schema-migration user; TLS enforced in transit.
- [ ] Automated backups + point-in-time recovery enabled and restore drill documented with verified RTO/RPO.
- [ ] `/healthz` (liveness) and `/readyz` (DB/Redis readiness) connected to orchestrator with graceful `SIGTERM` drain.
- [ ] Secrets injected from vault / secret manager at runtime (never baked into image layers).
- [ ] CI/CD runs lint, typecheck, unit/integration/contract tests, security scan, image scan, staging smoke test, and gated prod deploy.
- [ ] Rollback procedure tested (previous image tag revert + backward-compatible DB schema).
- [ ] Telemetry live: structured logs with `requestId`/`traceId`, error tracking, SLA/SLO dashboards, and on-call alerts.

---

## 6. Documentation Checklist

Aligned with [documentation-standards.md](../../.ai/standards/documentation-standards.md):

- [ ] Root `README.md` covers architecture summary, prerequisites, setup, scripts, and governance references.
- [ ] `.env.example` documents every required and optional variable with safe placeholders.
- [ ] `openapi/` 3.1 spec is accurate, versioned, and describes auth schemes, pagination, idempotency, and RFC 9457 errors.
- [ ] `docs/adr/` captures core architecture decisions (auth, tenancy/RLS, DB library, queueing, rate limiting).
- [ ] `docs/runbooks/` includes incident triage, deploy, rollback, DB failover/restore, secret rotation, and high-latency playbooks.
- [ ] `CODEOWNERS` protects `src/middleware/`, auth/RBAC, DB migrations, billing, and CI workflows.
- [ ] `CHANGELOG.md` updated for every release including deprecations and breaking changes.
- [ ] `.ai/memory/project-standards.md` updated whenever stack versions or invariants change.

---

## 7. Definition of Done Checklist

A task, PR, or release milestone is **NOT done** until every applicable gate passes:

- [ ] Minimal, cohesive diff scoped strictly to the task (zero stray logs, dead code, or speculative refactors).
- [ ] `pnpm lint` and `pnpm typecheck` pass with zero errors, zero `any`, and zero unapproved suppressions.
- [ ] Unit, API, integration, authz/tenant-isolation, idempotency, and regression tests pass.
- [ ] Production build (`pnpm build`) succeeds cleanly.
- [ ] Security controls (middleware order, Zod validation, server-side authz, parameterized SQL, secrets, audit) verified.
- [ ] OpenAPI spec, migrations, ADRs, and `.env.example` updated if contracts or config changed.
- [ ] All PR reviews resolved, required `CODEOWNERS` approvals obtained, and CI checks green.
- [ ] Exact verification commands and outcomes reported concisely, noting any unverified gaps.
