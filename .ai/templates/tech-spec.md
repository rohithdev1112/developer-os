# Technical Specification (RFC / Design Doc) Template

> **Instructions:** Author before writing code for any multi-file feature, new API/table, auth/tenant change, billing flow, external integration, or architectural shift. Keep concrete and falsifiable — zero hand-waving or `TBD` placeholders at sign-off.  
> **Owner:** [../agents/architect.md](../agents/architect.md) | **Review Rubric:** [../reviews/architecture-review.md](../reviews/architecture-review.md).

---

## Metadata
- **Title:** `<Feature / System Name>`
- **Status:** `DRAFT` | `IN_REVIEW` | `APPROVED` | `SUPERSEDED`
- **Author / Reviewers:** `<names + security/DB code owners>`
- **Date:** `YYYY-MM-DD`
- **Related ADR / Ticket:** `<links>`

---

## 1. Context, Goals & Non-Goals
- **Problem:** `<why now, concrete constraints>`
- **Goals (measurable):**
  1. `<goal 1>`
- **Non-Goals:**
  1. `<explicit exclusion>`

## 2. Quantified Non-Functional Requirements (NFRs)
| Metric | Target | Notes |
|---|---|---|
| Availability SLO | `<e.g., 99.9%>` | `<critical vs non-critical>` |
| Latency (p95 / p99) | `<e.g., 200ms / 500ms>` | `<hot endpoint>` |
| Throughput & Growth | `<e.g., 150 RPS peak, 5M rows/yr>` | `<read/write ratio>` |
| RPO / RTO | `<e.g., 5m / 30m>` | `<backup/DR tier>` |
| Tenant Skew | `<largest tenant % of traffic>` | `<rate limit/quota impact>` |

## 3. Architecture & Data Flow
Include a valid Mermaid diagram (`flowchart`, `sequenceDiagram`, or `erDiagram`) showing trust boundaries, datastores, and sync vs async edges.

```mermaid
flowchart LR
  Client["Client (Web / Mobile)"] --> API["API Gateway / App Layer"]
  API --> Domain["Use Case & Domain"]
  Domain --> DB[("Primary DB (tenant-scoped + RLS)")]
  Domain --> Outbox["Transactional Outbox"]
  Outbox --> Worker["Async Worker (idempotent)"]
```

- **Bounded Context & Ownership:** `<owned tables, exported ports, zero cross-context direct writes>`
- **Consistency Model:** `<ACID local vs eventual via outbox; idempotency keys; state machine transitions>`

## 4. API, Event & Schema Contracts
- **Endpoints (`/api/v1/...`):** Method, path, authz policy, Zod/DTO schema, pagination, `Idempotency-Key`, RFC 9457 error codes.
- **Database Schema / Migration:** Tables, exact types (`BIGINT` minor units / `TIMESTAMPTZ`), constraints (`NOT NULL`, `UNIQUE`, `FK`, `CHECK`), indexes, RLS policy, Expand-Contract phases.
- **Events / Webhooks:** `eventType`, `schemaVersion`, payload schema, consumer compatibility.

## 5. Security & Threat Model (STRIDE)
- **Trust Boundaries & Sensitive Data:** `<PII / PCI / credentials / tenant boundaries>`
- **Key Threats & Controls:**
  - Spoofing / Auth: `<session/JWT/HMAC>`
  - Tampering / Injection: `<parameterization, strict allowlist, server-recomputed pricing>`
  - Info Disclosure / BOLA: `<tenantId predicate, RLS, redacted logs>`
  - DoS / Abuse: `<rate limits, payload caps, pagination max, timeouts>`
  - Elevation of Privilege: `<RBAC/ABAC server-side policy>`

## 6. Failure Modes & Resilience
| Failure Scenario | Expected Behavior | Alert / Recovery |
|---|---|---|
| Duplicate concurrent submit | `<Idempotency-Key / unique constraint>` | `<none needed>` |
| Downstream provider timeout | `<timeout + retry w/ jitter + DLQ>` | `<DLQ depth alert>` |
| Stale concurrent update | `<version check -> 409 Conflict>` | `<UI refetch prompt>` |

## 7. Alternatives Considered
| Option | Pros | Cons | Decision |
|---|---|---|---|
| `<Option A (Recommended)>` | `<simplicity, safety>` | `<tradeoff>` | **Chosen** |
| `<Option B>` | `<...>` | `<ops/cost risk>` | Rejected |

## 8. Rollout, Observability & Exit Plan
- **Feature Flag / Kill Switch:** `<flag name, default off, rollback SLA>`
- **Metrics / Logs / Alerts:** `<RED metrics, audit events, burn-rate alert, runbook link>`
- **Test Plan:** `<unit, real-DB int, contract, negative auth/tenant, E2E, k6 smoke>`
- **Rollback Steps:** `<exact sequence keeping data intact>`
