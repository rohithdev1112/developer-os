# MERN Stack Operational Checklists

> **Template ID:** `mern` · **Companion:** [blueprint.md](./blueprint.md) · [README.md](./README.md)  
> **Master Checklists:** [checklists/README.md](../../checklists/README.md) · [owasp-asvs.md](../../checklists/owasp-asvs.md) · [production-launch.md](../../checklists/production-launch.md)

Complete every applicable item before milestone gates and production launch. Mark `N/A` explicitly with rationale when a control does not apply.

---

## 1. Dependency Checklist

Aligned with [dependency-standards.md](../../.ai/standards/dependency-standards.md) and [supply-chain.md](../../.ai/security/supply-chain.md):

- [ ] Node.js `>= 22.0.0` LTS and pnpm `>= 9.0.0` pinned in `package.json` (`engines` / `packageManager`) and `.node-version`.
- [ ] `pnpm-lock.yaml` committed and CI installs exclusively with `pnpm install --frozen-lockfile`.
- [ ] Zero unused, abandoned, or duplicate packages across `apps/api`, `apps/web`, and `packages/contracts`.
- [ ] `packages/contracts` contains zero Node-only, MongoDB, Express, or React runtime dependencies.
- [ ] Licenses of all production dependencies audited against org policy (no disallowed copyleft leaks).
- [ ] Automated dependency update PRs configured (Renovate / Dependabot) with cooldown / review gates.
- [ ] `pnpm audit --prod --audit-level=high` passes (or documented temporary waiver with ticket and expiry).
- [ ] External AI skills referenced via [registry.json](../../.ai/skills/registry.json) — zero copied external skill repos.

---

## 2. Security Checklist

Aligned with [owasp-top10.md](../../.ai/security/owasp-top10.md), [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md), [nosql-injection.md](../../.ai/security/nosql-injection.md), and [security-audit.md](../../checklists/security-audit.md):

- [ ] All HTTP body, query, params, headers, and webhook payloads validated with strict Zod schemas (unknown keys stripped or rejected).
- [ ] Zero raw `req.body` or `req.query` objects passed to MongoDB `.find()`, `.updateOne()`, or aggregation pipelines; Mongoose `sanitizeFilter` enabled.
- [ ] Authentication uses `HttpOnly`, `Secure`, `SameSite=Lax/Strict` session cookies — zero JWTs or tokens in `localStorage` / `sessionStorage`.
- [ ] Password hashing uses Argon2id (preferred) or bcrypt (cost `>= 12`); timing-safe comparison for HMAC/tokens.
- [ ] Server-side RBAC/ABAC authorization and ownership checks enforced on every private read and mutation (no BOLA/IDOR).
- [ ] Every tenant-scoped collection, query, cache key, storage prefix, and job payload enforces server-derived `tenantId`.
- [ ] Helmet security headers, strict CORS origin allowlist (no wildcard with credentials), request body limit (`1mb` default), and rate limiting registered before routes.
- [ ] CSRF protection enforced on all cookie-authenticated state-changing endpoints.
- [ ] Webhook routes verify raw-body HMAC signatures with timestamp replay protection before parsing JSON.
- [ ] Output encoding enforced in React; zero unescaped `dangerouslySetInnerHTML`, `innerHTML`, `eval`, or shell interpolation.
- [ ] All env secrets loaded from vault/secret manager; zero secrets committed in git, `.env.example`, or `VITE_*` variables.
- [ ] Structured JSON logs redact passwords, cookies, bearer tokens, API keys, and PII fields.
- [ ] Centralized RFC 9457 error handler never leaks stack traces, DB errors, or internal collection names.
- [ ] Secret scan (`gitleaks` / `check-secrets.ps1`) and SAST pass with zero unresolved high/critical findings.

---

## 3. Performance Checklist

Aligned with [nodejs-api.md](../../.ai/performance/nodejs-api.md), [react-rendering.md](../../.ai/performance/react-rendering.md), [web-vitals.md](../../.ai/performance/web-vitals.md), and [performance-web.md](../../checklists/performance-web.md):

- [ ] Every MongoDB query predicate and sort order is backed by a compound index prefixed with `tenantId` (verified with `explain("executionStats")`).
- [ ] All list endpoints enforce bounded pagination (cursor preferred, hard max page size cap) and explicit field projections (`.lean()` on read paths).
- [ ] Zero N+1 DB calls inside loops; batch lookups or targeted aggregations used instead.
- [ ] MongoDB connection pool sizing, socket timeouts, and server selection timeouts explicitly tuned.
- [ ] HTTP response compression, cache headers for immutable static assets, and `ETag`/caching headers configured appropriately.
- [ ] React route pages are code-split (`lazy`), heavy tables/lists virtualized, and TanStack Query `staleTime`/invalidation tuned to avoid request waterfalls.
- [ ] Core Web Vitals budgeted and measured (`LCP <= 2.5s`, `INP <= 200ms`, `CLS <= 0.1`) on representative devices.
- [ ] Animations use GPU-composited properties (`transform`/`opacity`) and honor `prefers-reduced-motion`.
- [ ] Event-loop lag, p95/p99 API latency, error rate, and memory usage dashboards + alerts defined before launch.

---

## 4. Testing Checklist

Aligned with [testing-standards.md](../../.ai/standards/testing-standards.md), [unit-integration.md](../../.ai/testing/unit-integration.md), [api-contract.md](../../.ai/testing/api-contract.md), and [e2e-playwright.md](../../.ai/testing/e2e-playwright.md):

- [ ] Pure unit tests cover domain entities, invariants, value objects, money math, and edge cases.
- [ ] Application handler tests cover happy path, validation failure, idempotent retries, and domain error mapping.
- [ ] Integration tests run against a **real MongoDB replica set** container (Testcontainers/Docker) — not mocked Mongoose.
- [ ] Authorization and cross-tenant isolation tests explicitly verify User A / Tenant A cannot read, mutate, or delete Tenant B resources.
- [ ] NoSQL injection regression tests verify `$ne`/`$gt`/`$where` payloads are rejected or sanitized.
- [ ] API contract tests verify OpenAPI 3.1 / `packages/contracts` schema compliance and RFC 9457 error payload shapes.
- [ ] Frontend tests cover all four UI states (loading, empty, error, success), form validation, keyboard focus, and WCAG 2.2 AA basics.
- [ ] Playwright E2E suite covers critical revenue/auth/core workspace user journeys against production-like build.
- [ ] Every resolved bug includes a deterministic regression test preventing recurrence.

---

## 5. Deployment Checklist

Aligned with [deployment-standards.md](../../.ai/standards/deployment-standards.md), [docker-standards.md](../../.ai/standards/docker-standards.md), [security-hardening.md](../../docker/security-hardening.md), and [pre-release.md](../../checklists/pre-release.md):

- [ ] Multi-stage Docker builds ([node-api.Dockerfile](../../docker/node-api.Dockerfile)) run as non-root user with minimal runtime image and pinned base digest/tag.
- [ ] `.dockerignore` excludes `.env`, `.git`, `node_modules`, tests, coverage, and local artifacts ([dockerignore.node](../../docker/dockerignore.node)).
- [ ] Production MongoDB runs as a managed replica set with TLS, least-privilege DB user, automated backups, and point-in-time recovery.
- [ ] Backup restore drill executed and documented in `docs/runbooks/` with verified RTO/RPO.
- [ ] Index builds and schema migrations are backward-compatible (expand-contract) and tested against staging data volume.
- [ ] `/healthz` (liveness) and `/readyz` (DB/Redis readiness) wired to orchestrator probes with graceful `SIGTERM` connection draining.
- [ ] TLS termination, HSTS, reverse proxy `trust proxy` hop count, and WAF/rate limits verified on staging and prod.
- [ ] CI/CD pipeline runs build, tests, security scans, SBOM/image scan, staging deploy, smoke tests, and gated production rollout.
- [ ] Documented rollback procedure tested (container image revert + feature flag kill switch + migration compatibility check).
- [ ] Observability verified: logs with `requestId`/`traceId`, error tracking, uptime checks, and on-call alert routing live.

---

## 6. Documentation Checklist

Aligned with [documentation-standards.md](../../.ai/standards/documentation-standards.md):

- [ ] Root `README.md` accurately lists prerequisites, architecture summary, setup steps, scripts, and governance links.
- [ ] `.env.example` documents every required and optional env var with safe placeholders and format notes.
- [ ] `docs/adr/` records key architectural decisions (MongoDB topology, auth/session model, tenancy, queue strategy).
- [ ] OpenAPI 3.1 contract generated/updated and matches live `/api/v1/` endpoints and RFC 9457 error responses.
- [ ] `docs/runbooks/` includes incident triage, deployment, rollback, DB restore, secret rotation, and high-latency playbooks.
- [ ] `CODEOWNERS` and `CONTRIBUTING.md` document review ownership, branch rules, and Conventional Commits expectations.
- [ ] `CHANGELOG.md` updated for release milestones with breaking changes and migration notes highlighted.
- [ ] `.ai/memory/project-standards.md` updated whenever stack baseline, invariants, or architectural boundaries evolve.

---

## 7. Definition of Done Checklist

A task, PR, or release milestone is **NOT done** until every applicable gate passes:

- [ ] Diff is minimal, scoped strictly to the task, and contains zero unrelated refactors, dead code, or stray debug logs.
- [ ] Strict TypeScript checks pass (`pnpm typecheck`) with zero `any` escapes or unapproved `@ts-ignore` comments.
- [ ] Formatting and lint checks pass (`pnpm lint`) with zero suppressed warnings without rationale.
- [ ] Relevant unit, integration, contract, authz/tenant-isolation, and regression tests pass in CI.
- [ ] Production builds succeed for `apps/api`, `apps/web`, and `packages/contracts` (`pnpm build`).
- [ ] Security checks (input validation, server-side authz, NoSQL safety, CSRF/XSS, secret scan, dependency audit) verified clean.
- [ ] Loading, empty, error, and success states handled explicitly for every modified UI view with accessible semantics.
- [ ] All PR comments resolved, required approvals met (including `CODEOWNERS`), and docs/OpenAPI/ADRs updated if contracts changed.
- [ ] Exact verification commands and outcomes recorded in the PR description / completion summary, noting any unverified gaps.
