# Postmortem: [INC-XXXX — Concise Incident Title]

> **Blameless Policy:** Focus on system gaps, missing guardrails, unclear runbooks, and process failures—never individual blame. People operate inside systems; fix the system.

- **Incident ID:** `[INC-XXXX]`
- **Severity:** `[SEV-1 | SEV-2 | SEV-3]`
- **Date & Time (UTC):** `[YYYY-MM-DD HH:MM – HH:MM]` (Total Duration: `[XX min]`)
- **Incident Commander:** `[Name]`
- **Author:** `[Name]`
- **Status:** `[Draft | Reviewed | Actions Tracked]`
- **Affected Services / Tenants:** `[Scope + estimated % or count]`

---

## 1. Executive Summary

3–4 sentences describing what failed, customer/business impact, how it was mitigated, and the single most important systemic fix.

## 2. Customer & Business Impact

- **Duration of customer-visible impact:** `[XX min]`
- **Affected requests / error rate / SLO budget burned:** `[Quantified]`
- **Data loss or cross-tenant exposure:** `[None | Confirmed scope — attach security review]`
- **Financial / SLA / billing impact:** `[Exact minor units / credits / none]`

## 3. Timeline (UTC)

| Time (UTC) | Event | Actor / System |
|---|---|---|
| `HH:MM` | `[Triggering deploy / config / external failure]` | `[CI / Vendor]` |
| `HH:MM` | `[First anomaly visible in metrics]` | `[Monitor]` |
| `HH:MM` | `[Alert fired & paged on-call]` | `[PagerDuty]` |
| `HH:MM` | `[Mitigation applied]` | `[On-Call]` |
| `HH:MM` | `[Metrics nominal / incident resolved]` | `[IC]` |

## 4. Detection & Response Metrics

- **Time to Detect (TTD):** `[XX min]` (alert vs customer report?)
- **Time to Mitigate (TTM):** `[XX min]`
- **Time to Resolve (TTR):** `[XX min]`

## 5. Root Cause & Contributing Factors

- **Proximate trigger:** `[What directly initiated the outage]`
- **Underlying root cause(s) (5 Whys):** `[Structural flaw, missing constraint, unguarded query, missing timeout, flawed test gap]`
- **Contributing factors:** `[Poor dashboard visibility, outdated runbook, noisy alerts, tight coupling]`

## 6. What Went Well / What Went Poorly / Where We Got Lucky

- **Went well:** `[Fast rollback, clear IC handoff, zero data loss]`
- **Went poorly:** `[Slow detection, missing alert, ambiguous log fields]`
- **Where we got lucky:** `[Happened during off-peak window, replica absorbed burst]`

## 7. Action Items (Tracked with Owners & Due Dates)

| ID | Priority | Action Item | Type | Owner | Due Date | Ticket |
|---|---|---|---|---|---|---|
| `AI-1` | P0 | `[Concrete preventive engineering fix]` | Prevent | `[Name]` | `[YYYY-MM-DD]` | `[#123]` |
| `AI-2` | P1 | `[Alert/dashboard/SLO improvement]` | Detect | `[Name]` | `[YYYY-MM-DD]` | `[#124]` |
| `AI-3` | P1 | `[Runbook update / chaos drill / test case]` | Mitigate | `[Name]` | `[YYYY-MM-DD]` | `[#125]` |

## 8. Lessons Learned

Key reusable principles added to `.ai/memory/`, `docs/`, or `checklists/` so this failure class cannot repeat across derived projects.
