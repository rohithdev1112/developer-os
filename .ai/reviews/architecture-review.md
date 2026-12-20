# Architecture Review Rubric

> **Purpose:** Evaluate structural soundness, module boundaries, dependency direction, consistency semantics, multi-tenancy design, and operational simplicity for new features, RFCs, ADRs, and cross-module refactors.  
> **Enforced by:** [../agents/architect.md](../agents/architect.md) and [../agents/reviewer.md](../agents/reviewer.md).

---

## 1. Boundary & Dependency Direction

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Domain layer imports framework/ORM/HTTP/cloud SDK (`express`, `prisma`, `mongoose`, `axios`, `react`, `Illuminate\*`) | Inspect import graph; enforce inward-only `Adapters → Application → Domain` |
| `BLOCKER` | Bounded context directly mutates another module's private tables or bypasses its invariant use case | Require module port, internal service interface, or domain event |
| `HIGH` | Circular dependency between modules/packages or "God" `utils/`/`shared/` dumping ground | Trace dependency DAG (e.g., `madge --circular` / `dependency-cruiser`) |
| `HIGH` | Leaky abstraction exposing raw ORM models, vendor SDK payloads, or SQL errors across public port/API | Verify DTO/domain mapping at adapter boundary |
| `MEDIUM` | Premature generalization (generic plugin/rule engine with only 1 concrete consumer) | Require YAGNI check: solve concrete need cleanly with clear seam |
| `LOW` | Inconsistent module folder structure vs [../standards/folder-structure.md](../standards/folder-structure.md) | Compare directory layout to repo convention |
| `NIT` | Minor naming mismatch between ubiquitous language and interface method | Align with [../memory/domain-glossary.md](../memory/domain-glossary.md) |

---

## 2. Distributed Systems, Consistency & Failure Modes

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Dual-write inconsistency: DB commit + broker publish / HTTP call without transactional outbox or compensating saga | Confirm atomic DB+outbox write and idempotent async consumer |
| `BLOCKER` | Irreversible state machine transition without explicit legal-transition table or audit trail | Draw/verify `stateDiagram-v2` covering all valid & rejected transitions |
| `HIGH` | Missing idempotency, retry policy, backoff/jitter, timeout budget, or dead-letter queue on async/external workflow | Verify every external hop has explicit failure semantics |
| `HIGH` | Unjustified microservice/Kafka/event-sourcing split adding ops burden without independent scaling or isolation trigger | Demand workload math + ops ownership; prefer modular monolith |
| `HIGH` | Single point of failure on critical path without graceful degradation or circuit breaker / fallback | Trace dependency outage behavior (cache down, email down, webhook provider down) |
| `MEDIUM` | Missing backward-compatible contract evolution (schema versioning, tolerant reader) for events/APIs | Check consumer compatibility during rolling deploys |

---

## 3. Multi-Tenancy, Compliance & NFR Readiness

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Architecture lacks explicit tenant isolation strategy across DB, cache, queues, search, and object storage | Verify pooled+RLS / schema / DB choice documented and enforced at every layer |
| `BLOCKER` | No GDPR/data-retention/deletion strategy for PII vs immutable legal/financial ledger records | Confirm retention period, export path, and erasure/pseudonymization design |
| `HIGH` | Missing quantified NFRs (SLO availability, p95/p99 latency, throughput, RPO, RTO, 24-mo storage growth) | Reject vague "scalable/fast" statements; require concrete numbers |
| `HIGH` | No noisy-neighbor throttling/quotas in shared multi-tenant workers or APIs | Verify per-tenant rate limits and fair queue scheduling |
| `MEDIUM` | Missing observability hooks (metrics, trace spans, structured audit events, kill-switch feature flag) | Confirm rollout can be monitored and halted safely |
| `MEDIUM` | Missing ADR for new datastore, broker, auth provider, or major dependency | Require ADR with evaluated alternatives and exit strategy |

---

## 4. Verification Gate

- [ ] Architecture diagram matches actual trust boundaries and data stores (valid Mermaid).
- [ ] Every cross-module write specifies consistency model, idempotency, and failure recovery.
- [ ] Rollout and rollback plan supports zero-downtime deployment (feature flags + Expand-Contract).
- [ ] Evaluated at least one simpler alternative and justified complexity empirically.
