# TDD: [Feature / Service Technical Design]

- **Owner:** `[Name]`
- **Status:** `[Draft | In Review | Approved | Implemented]`
- **PRD / RFC Link:** `[Link]`
- **Target Repo / Module:** `[e.g., src/modules/billing]`
- **Last Updated:** `[YYYY-MM-DD]`

---

## 1. Objective & Scope

Concise engineering summary of what will be built, affected module boundaries, and out-of-scope items.

## 2. Architecture & Component Changes

```mermaid
flowchart LR
    ui["UI / Client"] --> api["HTTP Controller + Zod"]
    api --> uc["Use Case + Authz Guard"]
    uc --> db[("PostgreSQL + RLS")]
    uc --> outbox["Outbox -> Worker"]
```

| File / Module | Change Type | Responsibility |
|---|---|---|
| `[path/to/file.ts]` | `[New | Modify]` | `[Exact single responsibility]` |

## 3. Data Model & Migration Impact

- **Tables / Columns / Indexes Added:** `[Exact SQL types, NOT NULL, CHECK, FK, composite tenant indexes]`
- **RLS Policy:** `[Explicit USING / WITH CHECK clause]`
- **Expand → Contract Steps:** `[Link to migration plan if non-trivial]`
- **Backfill Estimate:** `[Row count, batch size, runtime, replication lag impact]`

## 4. API & Event Contracts

- **Endpoints:** `[METHOD /api/v1/... — Request/Response summary]` (link full [API Spec](./api-spec.md) if > 2 endpoints)
- **Domain Events:** `[event.name v1, thin payload, consumer impact]`
- **Idempotency & Concurrency:** `[Idempotency-Key / optimistic lock version / row lock ordering]`

## 5. Edge Cases & Failure Modes

| Failure Scenario | Expected System Behavior | HTTP / Error Code | Alert / Log |
|---|---|---|---|
| Downstream timeout | `[Abort after 5s; queue retry / fail closed]` | `503` / `504` | `[metric + warn]` |
| Concurrent duplicate request | `[Unique constraint / idempotency lock]` | `409` or cached replay | `[info]` |
| Cross-tenant resource ID | `[RLS + authz deny; zero info leak]` | `404` / `403` | `[security audit]` |
| Partial DB failure | `[Single ACID tx rollback]` | `500` generic | `[error + traceId]` |

## 6. Security & Performance Considerations

- **Validation & Output Encoding:** `[Schema location, strict allowlist]`
- **Secrets / Env Vars Added:** `[Name, scope, vault location — never commit values]`
- **Query Plan Check:** `[Expected index usage; attach EXPLAIN ANALYZE for hot queries]`
- **Payload / Bundle / Rate-Limit Impact:** `[Pagination cap, cache TTL, route rate limit]`

## 7. Observability

- **Structured Log Events:** `[Event names & non-PII fields]`
- **Metrics / Dashboards:** `[Counters, latency histograms]`
- **Alerts:** `[Condition, threshold, linked runbook]`

## 8. Test Plan

- **Unit Tests:** `[Domain invariants, edge cases, money/date math]`
- **Integration Tests:** `[Real DB, RLS isolation, unique constraints, rollback]`
- **Contract / E2E / A11y Tests:** `[Critical path + keyboard/axe checks]`
- **Negative Security Tests:** `[Unauth, cross-tenant, escalation, mass assignment, replay]`

## 9. Deployment & Rollback

- **Feature Flag:** `[flag_name, default OFF]`
- **Config / Migration Ordering:** `[Step 1 -> Step 2 -> Step 3]`
- **Rollback Steps:** `[Exact commands / flag flip / image revert]`
