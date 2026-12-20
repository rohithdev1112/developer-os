# Estimation Guide

> **Type:** Standardized Engineering Sizing, Uncertainty Buffer & Decomposition Guide  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [task-decomposition-workflows.md](../../ai-ecosystem/agents/task-decomposition-workflows.md) · [testing-standards.md](../../.ai/standards/testing-standards.md)  
> **Companions:** [risk-assessment-matrix.md](./risk-assessment-matrix.md) · [sprint-exit-checklist.md](./sprint-exit-checklist.md) · [engineering-quality-gates.md](./engineering-quality-gates.md)

---

## 1. Relative Sizing Scale (Story Points & T-Shirt Mapping)

| Size | Points | Typical Effort Band | Characteristics | Decomposition Rule |
|---|---|---|---|---|
| **XS** | `1` | `< 0.5 day` | Single-file deterministic change; zero schema/API change; trivial test | Ready to pull |
| **S** | `2` | `0.5–1 day` | Cohesive component/endpoint; well-understood pattern; unit + integration test | Ready to pull |
| **M** | `3` | `1–2 days` | Multiple modules or minor additive migration; explicit acceptance criteria | Ready to pull |
| **L** | `5` | `3–4 days` | Cross-layer feature (DB + API + UI + tests) with minor integration risk | Prefer splitting if feasible |
| **XL** | `8` | `5–8 days` | High complexity, new domain boundary, or multi-service coordination | **Mandatory split before sprint** |
| **XXL** | `13+` | `> 8 days` | Epic / architectural initiative / significant unknowns | **Blocked from sprint; run spike + decompose** |

---

## 2. Three-Point PERT & Uncertainty Buffers

| Confidence Band | Multiplier Range | Trigger Conditions | Action |
|---|---|---|---|
| **High (Known Pattern)** | `1.15×` | Repeat stack pattern, existing tests, zero external dependencies | Commit directly |
| **Medium (Partial Unknowns)** | `1.35×` | New third-party API, non-trivial migration, cross-team dependency | Add explicit risk note |
| **Low (Novel / Legacy)** | `1.60× – 2.00×` | Undocumented legacy code, unverified vendor SDK, compliance/tax logic | Time-box 1–2 day spike first |

**PERT Expected Duration:** `E = (Optimistic + 4 × Most Likely + Pessimistic) / 6`  
**Standard Deviation:** `SD = (Pessimistic - Optimistic) / 6`  
**Committed Planning Range (90% Confidence):** `E + 1.28 × SD` (project/milestone level)

---

## 3. Mandatory Hidden-Effort Overhead Factors

Include these explicit line items in every non-trivial estimate rather than sizing coding alone:

| Activity | Standard Allocation (% of Core Build) | Gate Link |
|---|---|---|
| Technical design / RFC / ADR & boundary validation | `10–15%` | [architecture-review-checklist.md](./architecture-review-checklist.md) |
| Unit, integration (real DB), authz & tenant-isolation tests | `25–35%` | [engineering-quality-gates.md](./engineering-quality-gates.md) |
| Security review, threat modeling & input/output hardening | `10–15%` | [security-gates.md](./security-gates.md) |
| Accessibility (WCAG 2.2 AA) & UI states (loading/empty/error/success) | `10–15%` (UI work) | [accessibility-gates.md](./accessibility-gates.md) |
| Code review rework, CI verification & staging QA | `10–15%` | [pull-request-standards.md](../../.ai/standards/pull-request-standards.md) |
| Migrations (expand/contract), observability, runbook & docs | `10–15%` | [documentation-gates.md](./documentation-gates.md) |

---

## 4. Risk-Adjusted Complexity Modifiers

| Modifier | Add to Estimate | Reason |
|---|---|---|
| Multi-tenant / RLS policy change | `+20–30%` | Composite FKs + negative isolation suite |
| Billing / ledger / tax / currency logic | `+30–50%` | Minor units, idempotency, property tests, audit |
| Zero-downtime production backfill | `+25–40%` | Expand/contract, batching, lock checks, dry-run |
| Unfamiliar third-party / webhook integration | `+25%` | Sandbox drift, signature/replay handling, retries |
| Legacy code lacking existing tests | `+30–50%` | Characterization tests prior to safe modification |
| Cross-repo / mobile app-store release | `+20–40%` | Contract versioning, store review lead time |

---

## 5. Estimation Readiness Checklist

- [ ] Acceptance criteria testable and unambiguous (zero open product/business-rule questions).
- [ ] Security, tenancy, financial, migration, and accessibility impacts explicitly identified.
- [ ] External dependencies, API credentials, and team handoffs confirmed available.
- [ ] Estimate includes all Section 3 overhead items (tests, review, QA, docs, rollout).
- [ ] Any item sized `>= 8` decomposed into independently shippable slices `<= 5`.
- [ ] Unknowns converted into a time-boxed **spike** (`<= 2 days`) with explicit output artifact (ADR / PoC / revised estimate).
- [ ] Sprint commitment caps feature allocation at `<= 75–80%` effective capacity (`15–20%` reserved for debt/unplanned bugs).

## 6. Calibration & Accuracy Tracking

| Metric | Target Band | Action If Outside Band |
|---|---|---|
| Sprint Forecast Predictability (Completed / Committed) | `80–95%` | `< 75%`: enforce stricter slicing & spike gate |
| Estimate-to-Actual Ratio (median) | `0.85–1.20×` | `> 1.35×`: audit missing Section 3 overhead |
| Unplanned Mid-Sprint Carryover | `< 15%` | Review intake gate & WIP limits |
| Re-estimation Frequency | At milestone / after spike | Re-baseline openly; never absorb scope silently |
