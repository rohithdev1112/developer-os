# Microservices Boundaries & Extraction Blueprint

Microservices optimize for **independent deployment, fault isolation, heterogeneous runtime scaling, and compliance segmentation**—at the cost of network latency, partial failure, distributed observability, and schema/contract evolution overhead.

Use this blueprint **only** when a module meets the extraction criteria in [Modular Monolith](./modular-monolith.md).

---

## 1. Boundary Qualification Matrix

| Signal | Extract? | Rationale |
|---|---|---|
| Clean code / "modern stack" desire | **No** | Distributed monolith is strictly worse than a modular monolith |
| High read/write load on one table | **No (first)** | Read replicas, indexes, caching, partitioning, and worker pools solve 95% of cases |
| Isolated PCI / cryptographic signing enclave | **Yes** | Shrinks audit scope and blast radius |
| Heavy CPU/GPU/browser workload (PDF, media, ML) | **Yes** | Prevents noisy-neighbor starvation of core API event loops |
| Autonomous team with independent release cadence | **Conditional** | Only after contract versioning, CI, and on-call ownership are funded |
| Strict data residency (EU-only processing node) | **Yes** | Hardware/network boundary required by regulation |

---

## 2. Target Topology

```mermaid
flowchart LR
    client["Clients"] --> gw["API Gateway (AuthN, Rate Limit, Request ID)"]
    gw --> core["Core SaaS Monolith"]
    gw --> pay["Payment Vault Service (PCI Scope)"]
    core -- "Outbox -> Broker" --> mq[["Event Bus"]]
    mq --> notif["Notification Service"]
    mq --> doc["Document / PDF Renderer"]
    core -- "mTLS + gRPC/REST (Circuit Breaker)" --> pay
    pay --> payDb[("Payment DB (Isolated)")]
    core --> coreDb[("Core DB")]
```

---

## 3. Non-Negotiable Service Contracts

1. **Private Database per Service:** Zero shared tables, zero shared read/write credentials, zero cross-service SQL joins. Other services consume versioned APIs or replicated event projections.
2. **Explicit Interface Versioning:**
   - REST: URI major version (`/api/v1/...`) + additive minor evolution. Deprecation header (`Deprecation`, `Sunset`) with minimum migration window.
   - Events: Versioned envelope (`schemaVersion: 1`, `eventType`, `eventId`, `tenantId`, `occurredAt`, `traceparent`). Consumers ignore unknown additive fields.
3. **Zero-Trust East-West Auth:** Never trust "it's on the private network." Enforce mTLS (service mesh / SPIFFE) or signed short-lived service JWTs with audience (`aud`) and least-privilege scopes.
4. **End-to-End Trace Propagation:** Propagate W3C `traceparent` and `x-request-id` across HTTP, gRPC, and broker message headers.
5. **Independent Failure Resilience:**
   - Explicit connect + read timeouts (sum of hop timeouts strictly less than caller deadline).
   - Retries with exponential backoff + full jitter **only** for idempotent calls; max 2–3 attempts to prevent retry storms.
   - Circuit breaker + bulkhead connection pool per downstream service.
6. **Saga Instead of 2PC:** Do not use distributed two-phase commit across microservices. Coordinate multi-step workflows with idempotent compensating actions (see [Event-Driven Architecture](./event-driven.md)).

---

## 4. Strangler-Fig Extraction Sequence (Zero Downtime)

1. **Stabilize internal seam:** Ensure the module in the monolith communicates strictly via its public facade and owns its DB schema.
2. **Stand up empty target service:** Provision repo/deploy pipeline, dashboards, SLO alerts, mTLS/auth, and dedicated database.
3. **Dual-read / shadow verification:** Route read traffic in shadow mode; compare parity metrics (must reach `99.99%+` match).
4. **Data migration & CDC sync:** Backfill historical rows, stream deltas (outbox/Debezium) until lag approaches zero.
5. **Dual-write guard + cutover:** Flip writes behind a feature flag with instant rollback flag ready; make new service authoritative.
6. **Decommission monolith path:** Wait one full rollback/audit window, verify zero traffic, then drop legacy facade code and archived schema.

---

## 5. Readiness Gate Before Approving Any New Service

Require an ADR answering:
- Which measured problem fails inside the modular monolith?
- Who owns 24/7 on-call alerts and SLO burn-rate pages?
- What is the exact data ownership and deletion/GDPR strategy?
- What happens to callers when this service returns `503` for 10 minutes?
- How is the contract tested (Pact / OpenAPI diff / AsyncAPI) in CI?
