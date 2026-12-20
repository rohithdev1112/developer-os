# RFC-[NNNN]: [Proposal Title]

- **Author:** `[Name]`
- **Status:** `[Draft | In Review | Approved | Deferred | Rejected]`
- **Created:** `[YYYY-MM-DD]`
- **Comment Deadline:** `[YYYY-MM-DD]`
- **Decision Owner:** `[Staff/Principal Owner]`
- **Stakeholders:** `[Teams / Security / Product / SRE]`

---

## 1. Executive Summary

2–4 sentences summarizing the problem, proposed change, expected impact, and primary trade-off.

## 2. Background & Motivation

- **Current state:** `[How things work today with measured metrics/pain points]`
- **Why now:** `[Deadline, scaling cliff, compliance need, defect trend]`
- **Cost of inaction:** `[What breaks or slows down if unchanged]`

## 3. Goals & Non-Goals

### Goals
- `[Measurable outcome 1]`
- `[Measurable outcome 2]`

### Non-Goals (Explicitly Out of Scope)
- `[Item deferred or owned elsewhere]`
- `[Item intentionally not solved]`

## 4. Proposed Design

Include a Mermaid diagram showing components, data flow, and trust boundaries:

```mermaid
flowchart LR
    a["Caller"] --> b["Proposed Component"]
    b --> c["Data Store / External Dep"]
```

Detail:
- **Public API / Event Contracts:** `[Endpoints, schemas, versioning]`
- **Data Model / Tenancy:** `[New tables, RLS, indexes, retention]`
- **Failure Modes & Resilience:** `[Timeouts, retries, idempotency, degradation]`
- **Performance & Cost Impact:** `[Expected latency, DB QPS, storage, infra cost]`

## 5. Security, Privacy & Compliance Review

- **AuthN / AuthZ & Tenant Isolation:** `[How BOLA/IDOR and cross-tenant access are prevented]`
- **Data Sensitivity / PII:** `[Encryption, redaction, GDPR deletion]`
- **Abuse Cases:** `[Rate limiting, replay, SSRF, injection, mass assignment]`

## 6. Alternatives Considered

| Option | Pros | Cons | Why Rejected |
|---|---|---|---|
| `[Alternative 1]` | `[...]` | `[...]` | `[...]` |
| `[Alternative 2]` | `[...]` | `[...]` | `[...]` |

## 7. Rollout, Migration & Rollback Plan

- **Phase 1 (Expand / Shadow):** `[...]`
- **Phase 2 (Canary / Feature Flag):** `[...]`
- **Phase 3 (Full Rollout & Contract Cleanup):** `[...]`
- **Rollback Trigger & Procedure:** `[Exact metric threshold and rollback step]`

## 8. Open Questions

| ID | Question | Owner | Resolution |
|---|---|---|---|
| `Q-1` | `[Open design question]` | `[Name]` | `[Pending]` |

## 9. Decision Log

- `[YYYY-MM-DD]` — `[Summary of review feedback or approval]`
