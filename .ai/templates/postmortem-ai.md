# Blameless Postmortem Template (Human + AI-Assisted Engineering)

> **Instructions:** Complete within **48 hours** of any `SEV-1`/`SEV-2` outage, security incident, data-integrity error, or emergency hotfix. Focus strictly on **systemic factors, guardrails, and prevention** — never blame individuals. Strip all live secrets and customer PII.  
> **Trigger workflow:** [../workflows/incident-response.md](../workflows/incident-response.md) | [../workflows/hotfix.md](../workflows/hotfix.md).

---

## Metadata
- **Incident ID & Title:** `INC-XXXX — <concise title>`
- **Severity:** `SEV-1` | `SEV-2` | `SEV-3`
- **Security / Privacy / GDPR Breach Review Required:** `YES` | `NO`
- **Date & Duration (UTC):** `YYYY-MM-DD HH:MM` → `HH:MM` (`<total duration>`)
- **Time to Detect (TTD) / Mitigate (TTM) / Resolve (TTR):** `<m>` / `<m>` / `<m>`
- **Incident Commander / Author:** `<names>`
- **Status:** `DRAFT` | `REVIEWED` | `ACTIONS_TRACKED`

---

## 1. Executive Summary & Customer Impact
- **What happened:** `<2–3 factual sentences>`
- **Who was affected:** `<% requests / tenant count / regions / internal only>`
- **Data / Financial Impact:** `<lost/corrupted records? duplicate charges? cross-tenant exposure? reconciled?>`
- **AI-Agent Contribution Flag** *(if AI-generated code/config/migration was involved)*:
  - What check/context failed to catch it? (`missing rule` | `hallucinated API` | `skipped negative test` | `missing review rubric` | `N/A`)

## 2. Timeline (UTC)
| Time (UTC) | Event / Action | Actor / System |
|---|---|---|
| `HH:MM` | Triggering deploy / config / traffic spike occurred | `<SHA / system>` |
| `HH:MM` | First alert fired (or customer report received) | `<monitor>` |
| `HH:MM` | Incident declared, IC assigned | `<IC>` |
| `HH:MM` | Containment applied (rollback / flag off / block) | `<action>` |
| `HH:MM` | SLOs confirmed healthy; incident resolved | `<verified metric>` |

## 3. Root Cause & Contributing Factors
- **Direct Root Cause:** `<technical mechanism, not "someone forgot">`
- **Contributing Factors:**
  - Detection gap (why alerts didn't catch it sooner):
  - Prevention gap (why CI / review / type system / DB constraint / AI guardrail didn't stop it):
  - Amplification factor (why blast radius wasn't smaller):

## 4. What Went Well / What Went Wrong / Where We Got Lucky
- **Went Well:** `<e.g., fast rollback, clear runbook, traceId correlated immediately>`
- **Went Wrong:** `<e.g., noisy alerts delayed ack, missing staging parity, manual step failed>`
- **Where We Got Lucky:** `<risks that could have made impact much worse>`

## 5. Corrective & Preventative Action Items (All Must Have Owner & Date)
| Priority | Type (`Prevent` / `Detect` / `Mitigate` / `AI Guardrail`) | Action Item | Owner | Due Date | Ticket |
|---|---|---|---|---|---|
| `P0` | `Prevent` | `<e.g., Add DB CHECK/FK constraint + regression test>` | `<name>` | `YYYY-MM-DD` | `<link>` |
| `P1` | `Detect` | `<e.g., Add burn-rate alert on payment 5xx>` | `<name>` | `YYYY-MM-DD` | `<link>` |
| `P1` | `AI Guardrail` | `<e.g., Add rule to forbidden-patterns.md / Pest arch test>` | `<name>` | `YYYY-MM-DD` | `<link>` |

## 6. Verification & Sign-Off
- [ ] All historical data/ledger anomalies reconciled and audited.
- [ ] Required external/customer/compliance notifications completed (if applicable).
- [ ] Action items created in issue tracker and linked above.
- [ ] Review completed with owning team.
