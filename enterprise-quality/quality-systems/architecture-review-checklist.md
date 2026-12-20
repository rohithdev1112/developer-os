# Architecture Review Checklist

> **Type:** Mandatory Architectural Design & RFC/ADR Review Gate  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [clean-architecture.md](../../.ai/architecture/clean-architecture.md) · [solid.md](../../.ai/architecture/solid.md) · [anti-patterns.md](../../.ai/architecture/anti-patterns.md)  
> **Companions:** [architecture-review.md](../../.ai/reviews/architecture-review.md) · [database-review.md](../../.ai/reviews/database-review.md) · [multi-tenancy.md](../../.ai/architecture/multi-tenancy.md) · [adr.md](../../docs/templates/adr.md) · [rfc.md](../../docs/templates/rfc.md)

---

## 1. Review Trigger & Approval Matrix

| Change Scope | Required Artifact | Reviewers | Lead Time |
|---|---|---|---|
| New service, bounded context, or repo | RFC + System ADR | Principal/Staff Architect + Security + SRE | 3–5 business days |
| Database engine, tenancy, or ledger change | Migration Plan + ADR | Database Architect + Security + Backend Lead | 3 business days |
| External vendor / payment / AI / MCP integration | Threat Model + ADR | Security Lead + Architect + Legal/Compliance | 3 business days |
| Breaking public API / event contract | OpenAPI / Schema RFC | API Owner + Consumer Leads | 2 business days |
| Minor internal module refactor | TDD note | Tech Lead / Code Owner | 1 business day |

---

## 2. Context, Boundaries & Simplicity `[BLOCKER]`

- [ ] Problem statement, explicit goals, non-goals, and measurable success metrics defined.
- [ ] Bounded contexts and domain invariants clearly separated per [ddd-tactical.md](../../.ai/architecture/ddd-tactical.md) and [modular-monolith.md](../../.ai/architecture/modular-monolith.md).
- [ ] Dependency direction points inward toward domain logic; infrastructure implements domain ports per [ports-and-adapters.md](../../.ai/architecture/ports-and-adapters.md).
- [ ] Rejected simpler alternatives documented (no premature microservices, unnecessary queues, or speculative abstractions).
- [ ] SOLID compliance verified with zero God services, leaky abstractions, or circular module imports.
- [ ] Single source of truth established for every entity and derived projection.

## 3. Data Architecture & Consistency `[BLOCKER]`

- [ ] Data ownership defined per module/service (no uncontrolled shared cross-service table writes).
- [ ] Storage model matches access patterns (relational ACID, document, cache, object store, search index).
- [ ] Multi-tenancy isolation strategy explicit (pool+RLS, bridge/schema, silo) per [multi-tenancy-rls.md](../../.ai/database/multi-tenancy-rls.md).
- [ ] Schema enforces `NOT NULL`, `UNIQUE`, `FK`, `CHECK` constraints and composite tenant keys.
- [ ] Consistency model explicit (strong ACID transaction vs eventual consistency via transactional outbox/idempotent consumer).
- [ ] Financial/billing values use integer minor units or fixed-precision `DECIMAL`/`NUMERIC` + immutable double-entry ledger per [double-entry-ledger.md](../../.ai/database/double-entry-ledger.md).
- [ ] Migration strategy adheres to zero-downtime expand/contract with measured lock impact and reversible rollback.

## 4. Security, Trust Boundaries & Compliance `[BLOCKER]`

- [ ] Trust boundaries and data-flow diagram reviewed against [threat-model-template.md](../../templates/security/threat-model-template.md).
- [ ] Authentication, authorization (RBAC/ABAC + ownership), and tenant context propagation verified across sync HTTP, async queues, cron, and websockets.
- [ ] Zero reliance on client-supplied `userId`, `tenantId`, `role`, `price`, or `status`.
- [ ] Secret management, key rotation, encryption in transit (TLS 1.2+) and at rest specified.
- [ ] PII classification, data residency, retention, audit logging, and GDPR deletion workflows defined.
- [ ] External AI / MCP tool integrations bounded by [permission-model.md](../../ai-ecosystem/mcp/permission-model.md) and [security-standards.md](../../ai-ecosystem/mcp/security-standards.md).

## 5. Contracts, APIs & Integration `[HIGH]`

- [ ] REST/RPC/event contracts explicitly versioned (`/api/v1/...`, schema version field) per [api-standards.md](../../.ai/standards/api-standards.md).
- [ ] Non-idempotent mutations support `Idempotency-Key` semantics and duplicate-delivery safety per [idempotency.md](../../.ai/backend/idempotency.md).
- [ ] List endpoints mandate cursor/bounded pagination, allowlisted filters/sorts, and explicit projection.
- [ ] Webhook ingress verifies signatures, replay window, and async acknowledgment before heavy work per [webhooks.md](../../.ai/backend/webhooks.md).
- [ ] Error taxonomy maps domain errors cleanly to RFC 9457 HTTP responses with zero stack/SQL leaks.

## 6. Scalability, Resilience & Failure Modes `[HIGH]`

- [ ] Expected read/write RPS, data volume at 12–36 months, and peak burst multiplier quantified.
- [ ] Single points of failure (SPOFs) identified with failover/HA plan per [replication-ha.md](../../.ai/database/replication-ha.md).
- [ ] Failure modes enumerated for every downstream dependency: timeout, retry + jitter, circuit breaker, bulkhead, graceful degradation, and DLQ replay.
- [ ] Backpressure and rate limits protect databases, queues, and third-party API quotas.
- [ ] Caching strategy defines key namespace (tenant-scoped), TTL, stampede protection, and invalidation path.
- [ ] Hot-path performance fits within [performance-gates.md](./performance-gates.md) latency and query budgets.

## 7. Operability, Observability & Cost `[STANDARD]`

- [ ] SLI/SLO targets, dashboards, burn-rate alerts, and tracing spans planned from day one.
- [ ] Feature flags / progressive rollout / dark-launch path supports safe incremental release.
- [ ] Rollback works cleanly without destructive data loss.
- [ ] Runbook ownership assigned before production cutover.
- [ ] Infrastructure, storage, egress, and third-party license/token cost envelope estimated and approved.
- [ ] Vendor lock-in surface isolated behind replaceable adapter interface where switching risk is high.

---

## 8. Review Disposition

| Decision | Criteria |
|---|---|
| **APPROVED** | All `[BLOCKER]` and `[HIGH]` items resolved; ADR recorded; no unacceptable security/consistency/SPOF risk |
| **APPROVED WITH CONDITIONS** | Non-blocking `[STANDARD]` actions tracked with named owner and target milestone prior to GA |
| **CHANGES REQUIRED** | Missing failure-mode analysis, unresolved consistency/tenancy gap, premature complexity, or missing ADR |
| **REJECTED** | Violates non-negotiable security, compliance, financial integrity, or tenant-isolation invariants |

## 9. Decision Record

| Field | Value |
|---|---|
| RFC / ADR Link | `docs/adr/NNNN-*.md` |
| Review Date & Panel | UTC date + participating reviewers |
| Decision | `APPROVED` / `CONDITIONAL` / `CHANGES REQUIRED` / `REJECTED` |
| Key Tradeoffs Accepted | Concise bulleted record |
| Required Follow-Up Conditions | Issue IDs + owners + due dates |
