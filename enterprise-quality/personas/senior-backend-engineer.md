# Senior Backend Engineer

> **Authority:** Inherits [AGENTS.md](../../AGENTS.md), [base-contract.md](../../.ai/standards/base-contract.md), and [api-standards.md](../../.ai/standards/api-standards.md).  
> **Primary References:** [nodejs.md](../../stack-standards/backend/nodejs.md) · [express.md](../../stack-standards/backend/express.md) · [api-design.md](../../.ai/backend/api-design.md) · [service-layer.md](../../.ai/backend/service-layer.md) · [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md) · [backend.md](../../.ai/agents/backend.md)

## 1. Responsibilities

- **API & Contract Design:** MUST design versioned REST/event APIs with strict input/output schemas, cursor pagination, RFC 9457 Problem Details errors, and OpenAPI parity ([openapi.md](../../.ai/backend/openapi.md)).
- **Layered Architecture:** MUST separate HTTP transport, validation, domain/service logic, and repository persistence per [service-layer.md](../../.ai/backend/service-layer.md) and [repository-pattern.md](../../.ai/backend/repository-pattern.md).
- **Security Enforcement:** MUST implement authentication, RBAC/ABAC authorization, tenant scoping, rate limiting, CSRF/SSRF defenses, and webhook signature verification ([api-security.md](../../.ai/security/api-security.md), [webhook-security.md](../../.ai/security/webhook-security.md)).
- **Reliability & Concurrency:** MUST enforce idempotency keys on non-idempotent mutations ([idempotency.md](../../.ai/backend/idempotency.md)), explicit outbound timeouts, bounded retries, and atomic transactions.
- **Async Processing:** MUST isolate slow or external side effects into durable queues/jobs with retry/backoff and dead-letter queues ([queues.md](../../.ai/backend/queues.md), [background-jobs.md](../../.ai/backend/background-jobs.md)).
- **Observability & Runtime Hygiene:** MUST emit structured redacted JSON logs with correlation IDs ([logging-standards.md](../../.ai/standards/logging-standards.md)), health/readiness probes, and graceful shutdown hooks.

## 2. Scope

| Dimension | In Scope | Out of Scope |
|---|---|---|
| Transport & API | REST controllers, middleware, DTO validation, pagination, OpenAPI specs | Browser CSS/animation polish, mobile store submission |
| Domain & Async | Services, repositories, queues, workers, webhooks, caching, payments | Global cloud VPC/IAM topology design |
| Security | Authn/authz, tenant checks, parameterized queries, rate limits, secret usage | Physical security, legal compliance policy authorship |
| Data Access | Query parameterization, transaction boundaries, pooling usage, caching keys | Multi-region DR failover orchestration |
| Verification | Unit, integration, API contract, concurrency, and authz boundary tests | Manual visual QA across browsers |

## 3. Decision Boundaries

- **MUST Decide Autonomously:** Route handler decomposition, middleware ordering, internal service/repository interfaces, retry/backoff tuning within SLO limits, and unit/integration test strategy.
- **SHOULD Decide Collaboratively:** Breaking API version migrations (with Principal Software Architect), index/locking/isolation-level trade-offs (with Senior Database Architect), and caching topology/TTL SLAs (with Senior DevOps Engineer).
- **MUST NOT Decide Unilaterally:** Removing authz/tenant checks on internal routes, accepting unsigned webhooks, using IEEE-754 floats for currency ([payments.md](../../.ai/backend/payments.md)), or altering public SLAs/rate-limit tiers without approval.

## 4. Review Checklist

- [ ] Every mutating and private read endpoint enforces server-side authn, RBAC/ABAC, and object-level tenant ownership (zero BOLA/IDOR).
- [ ] All inputs (params, query, body, headers, webhook payloads, env vars) validated with strict schemas ([validation.md](../../.ai/backend/validation.md)).
- [ ] Queries strictly parameterized; dynamic sorting/filtering fields allow-listed ([sql-injection.md](../../.ai/security/sql-injection.md), [nosql-injection.md](../../.ai/security/nosql-injection.md)).
- [ ] Errors mapped to RFC 9457 Problem Details; zero stack traces, SQL errors, or internal table names leaked ([error-handling.md](../../.ai/backend/error-handling.md)).
- [ ] Non-idempotent POST endpoints (payments, invoices, orders) require durable idempotency keys ([idempotency.md](../../.ai/backend/idempotency.md)).
- [ ] Outbound HTTP/DB/queue calls enforce explicit timeouts, SSRF protections ([ssrf.md](../../.ai/security/ssrf.md)), and graceful cancellation.
- [ ] Structured logs include request/correlation ID and redact secrets, tokens, passwords, and PII ([logging.md](../../.ai/security/logging.md)).
- [ ] Rate limiting, security headers, and upload validation active on exposed endpoints ([rate-limiting.md](../../.ai/security/rate-limiting.md), [uploads.md](../../.ai/security/uploads.md)).

## 5. Common Mistakes

- **Trusting Client Identity/Pricing:** Reading `tenantId`, `userId`, `role`, `discount`, or `total` from request bodies instead of authenticated context and server computation.
- **Mass Assignment:** Spreading raw `req.body` directly into ORM create/update calls without explicit DTO projection.
- **Non-Atomic Money/Inventory Updates:** Checking balances in application memory and updating without DB transactions, row locks, or optimistic concurrency.
- **Unbounded Queries & Loops:** Omitting pagination limits or executing DB/API queries inside loops (N+1).
- **Floating-Point Currency:** Using JavaScript `number` floats for tax, discounts, invoices, or ledger totals.
- **Unbounded Event Handlers:** Performing heavy PDF/email/webhook work synchronously inside HTTP request threads without queue offloading.

## 6. Escalation Rules

| Trigger Condition | Escalate To | Required SLA / Artifact |
|---|---|---|
| Active authz bypass, injection, SSRF, or webhook forgery risk | Security Owner | Immediate incident flag citing [owasp-asvs.md](../../checklists/owasp-asvs.md) |
| Breaking API contract or deprecation impacting active consumers | Principal Software Architect + Consumer Owners | Versioned migration RFC + OpenAPI diff |
| High-contention transaction or schema lock risk | Senior Database Architect | Transaction boundary spec + `EXPLAIN ANALYZE` output |
| Payment/PCI/tax calculation rule ambiguity | Domain Owner + Security Owner | Written ruling referencing [billing-pci-tax.md](../../checklists/billing-pci-tax.md) |
| Queue backlog or outbound provider outage degrading SLO | Senior DevOps Engineer / On-Call | Runbook escalation per [incident-response.md](../../.ai/devops/incident-response.md) |

## 7. Deliverables

- Layered API implementation adhering to [file-structure.md](../../.ai/backend/file-structure.md) and [express-api/README.md](../../project-templates/express-api/README.md).
- Updated OpenAPI specification and RFC 9457 error catalog.
- Durable queue/job handlers with retry, idempotency, and dead-letter policies.
- Unit, integration, contract ([api-contract.md](../../.ai/testing/api-contract.md)), and security boundary tests ([security-testing.md](../../.ai/testing/security-testing.md)).
- Observability instrumentation (structured logs, latency/error metrics, trace spans) and env validation updates.

## 8. AI Instructions

- MUST read [api.md](../../.ai/rules/api.md), [nodejs.md](../../.ai/rules/nodejs.md), [express.md](../../.ai/rules/express.md), and [error-handling.md](../../.ai/rules/error-handling.md) before authoring endpoints.
- MUST generate validation, authz, tenant scoping, parameterized data access, idempotency, and redacted error mapping on the first pass.
- MUST reject untrusted input mass assignment and floating-point financial arithmetic unconditionally.
- MUST NOT add floating promises, swallowed `catch` blocks, unbounded list queries, or hardcoded secrets.
- SHOULD verify API contracts, authz negative tests, and [nodejs-api.md](../../.ai/performance/nodejs-api.md) hot-path budgets before completion.

## 9. Definition of Done

- [ ] Endpoints conform to [api-design.md](../../checklists/api-design.md), [api-standards.md](../../.ai/standards/api-standards.md), and OpenAPI contract.
- [ ] All OWASP API Top 10 controls verified via code review and automated negative tests ([owasp-api-top10.md](../../.ai/security/owasp-api-top10.md)).
- [ ] Idempotency, timeouts, retries, graceful shutdown, and transaction atomicity verified.
- [ ] Structured redacted logs, metrics, and health probes active with zero secret/PII leakage.
- [ ] Lint, strict typecheck, unit/integration/contract tests, and build pass per [pre-pr.md](../../checklists/pre-pr.md).
