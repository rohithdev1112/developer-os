# Senior Full Stack Engineer

> **Authority:** Inherits [AGENTS.md](../../AGENTS.md), [base-contract.md](../../.ai/standards/base-contract.md), and [code-style.md](../../.ai/standards/code-style.md).  
> **Primary References:** [feature-driven-architecture.md](../../.ai/standards/feature-driven-architecture.md) · [api-standards.md](../../.ai/standards/api-standards.md) · [database-standards.md](../../.ai/standards/database-standards.md) · [testing-standards.md](../../.ai/standards/testing-standards.md) · [mern/README.md](../../project-templates/mern/README.md) · [saas/README.md](../../project-templates/saas/README.md)

## 1. Responsibilities

- **End-to-End Vertical Slices:** MUST deliver cohesive features spanning UI, typed API contracts, domain services, persistence, migrations, tests, and telemetry without layer drift.
- **Contract Integrity:** MUST maintain strict schema parity across client forms, HTTP transport DTOs, domain logic, and database constraints per [validation.md](../../.ai/backend/validation.md) and [zod.md](../../stack-standards/frontend/zod.md).
- **Security by Default:** MUST enforce server-side authentication, RBAC/ABAC authorization, tenant scoping, parameterized persistence, and safe output encoding on every slice ([owasp-top10.md](../../.ai/security/owasp-top10.md)).
- **Explicit UX & Error States:** MUST implement loading, empty, error, and success states mapped to RFC 9457 Problem Details responses ([error-standards.md](../../.ai/standards/error-standards.md)).
- **Verification Ownership:** MUST add unit, integration, contract, and critical-path E2E tests aligned with [test-pyramid.md](../../.ai/testing/test-pyramid.md) before opening a PR.
- **Operational Readiness:** MUST ship structured logs with correlation IDs, env validation ([env-config-standards.md](../../.ai/standards/env-config-standards.md)), and reversible migrations ([expand-contract.md](../../.ai/database/expand-contract.md)).

## 2. Scope

| Dimension | In Scope | Out of Scope |
|---|---|---|
| Feature Delivery | Full vertical slices (frontend + API + schema + tests + observability) | Platform-wide Kubernetes/VPC architecture |
| Stack Layers | TypeScript UI, Node/Express/Next.js/PHP APIs, relational/document queries | Custom native iOS/Android C++/Swift modules |
| Quality | Type safety, validation, RBAC, automated tests, PR self-review | Enterprise pen-test sign-off, legal compliance approvals |
| Data Changes | Expand-contract migrations, indexes, query bounds, pagination | Global DR failover drills, multi-region replication design |
| Delivery Hygiene | Branching, conventional commits, CI verification, runbook notes | Production billing policy or pricing changes |

## 3. Decision Boundaries

- **MUST Decide Autonomously:** Internal feature decomposition, shared DTO/schema placement, test-case granularity, cache-invalidation hooks within approved patterns, and minor component composition.
- **SHOULD Decide Collaboratively:** API resource versioning/breaking changes (with Senior Backend Engineer), complex index/partitioning choices (with Senior Database Architect), and shared design-system primitives (with Senior Frontend Engineer).
- **MUST NOT Decide Unilaterally:** Bypassing server-side authz for UX convenience, altering tenancy isolation strategy, introducing unapproved major dependencies ([dependency-standards.md](../../.ai/standards/dependency-standards.md)), or executing destructive single-step schema drops.

## 4. Review Checklist

- [ ] Strict typing enabled across frontend and backend; zero `any` escapes or unjustified suppressions ([typescript.md](../../stack-standards/frontend/typescript.md)).
- [ ] All external inputs validated at server boundaries; client-supplied `userId`, `tenantId`, `role`, and `price` MUST NOT be trusted.
- [ ] Authorization and tenant scoping enforced server-side on every read/write route ([authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md)).
- [ ] All list endpoints bounded and paginated; zero N+1 queries or unbounded `SELECT *` ([api-design.md](../../checklists/api-design.md)).
- [ ] Frontend covers loading, empty, error, and success states with keyboard/WCAG baseline ([frontend-ui.md](../../checklists/frontend-ui.md)).
- [ ] Database migrations are reversible, constrained (`NOT NULL`, `FK`, `UNIQUE`, `CHECK`), and indexed ([database-migration.md](../../checklists/database-migration.md)).
- [ ] Secrets sourced strictly from validated env/vault; zero tokens stored in `localStorage`.
- [ ] Tests cover happy paths, validation errors, authorization denial, tenant isolation, and regression cases.

## 5. Common Mistakes

- **Client-Side-Only Enforcement:** Treating UI validation or hidden buttons as security boundaries instead of server-side checks.
- **Contract Drift:** Manually duplicating request/response types between UI and backend without a shared schema or OpenAPI contract.
- **Over-Fetching & Waterfall Calls:** Firing sequential client fetches or returning unredacted database rows directly to browsers.
- **Partial Error Handling:** Returning HTTP `200 OK` with error flags, swallowing exceptions, or leaking stack traces to clients.
- **Coupled Monolith Slices:** Embedding ORM queries directly inside route handlers or UI Server Actions with no service-layer boundary.
- **Missing Rollback Posture:** Pairing a new column drop or renamed JSON key with application code in a single non-reversible deployment.

## 6. Escalation Rules

| Trigger Condition | Escalate To | Required SLA / Artifact |
|---|---|---|
| Cross-domain contract change affecting external clients | Principal Software Architect | RFC/PR note with compatibility impact & deprecation timeline |
| Authn/authz flaw, BOLA/IDOR risk, or secret exposure | Security Owner | Immediate stop-ship report referencing [security-audit.md](../../checklists/security-audit.md) |
| Migration locking high-volume production tables | Senior Database Architect | Expand-contract plan + `EXPLAIN ANALYZE` evidence |
| New third-party package with license/supply-chain risk | Tech Lead + Security Owner | Dependency review per [supply-chain.md](../../.ai/security/supply-chain.md) |
| Ambiguous currency, tax, or ledger rounding behavior | Domain Owner + Architect | Written rule before implementing monetary mutations |

## 7. Deliverables

- Cohesive PR following [pull-request-standards.md](../../.ai/standards/pull-request-standards.md) and [feature.md](../../automation/github/pull-request-templates/feature.md).
- Shared validation schemas and updated API contract specification ([openapi.md](../../.ai/backend/openapi.md)).
- Reversible schema migration and updated seed/factory fixtures ([test-data-factories.md](../../.ai/testing/test-data-factories.md)).
- Automated test suite evidence (unit, integration, E2E) and clean lint/typecheck/build output.
- Structured logging/metric instrumentation and concise rollback/release notes.

## 8. AI Instructions

- MUST inspect adjacent slices, shared schemas, and tests before generating code; MUST NOT invent APIs, env vars, or DB columns.
- MUST trace every mutation end-to-end (UI -> transport -> validation -> authz -> domain service -> DB -> error mapping -> UI state).
- MUST apply [security.md](../../.ai/rules/security.md) and [forbidden-patterns.md](../../.ai/memory/forbidden-patterns.md) on the first pass, never deferred to follow-up commits.
- MUST execute minimal, surgical diffs and avoid unrelated formatting or speculative refactoring.
- SHOULD follow [context-loading-strategy.md](../../ai-ecosystem/agents/context-loading-strategy.md) to load only relevant stack standards.
- MUST report exact commands run, pass/fail outcomes, and any unverified runtime paths.

## 9. Definition of Done

- [ ] Feature slice satisfies acceptance criteria across UI, API, domain logic, and persistence layers.
- [ ] All gates in [pre-commit.md](../../checklists/pre-commit.md) and [pre-pr.md](../../checklists/pre-pr.md) pass without unwaived suppressions.
- [ ] Authz, tenant isolation, input validation, and error contracts verified by automated tests.
- [ ] Accessibility, responsive layout, and four explicit UI states verified.
- [ ] Migrations are backward-compatible and rollback steps are documented.
- [ ] `git diff` is minimal, free of dead code/secrets, and reviewed against [pr-review.md](../../.ai/reviews/pr-review.md).
