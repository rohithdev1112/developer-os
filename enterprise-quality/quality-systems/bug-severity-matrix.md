# Bug Severity Matrix

> **Type:** Canonical Defect Classification, Response SLA & Release Impact Matrix  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [incident-response.md](../../.ai/devops/incident-response.md) · [slo-alerting.md](../../.ai/devops/slo-alerting.md)  
> **Companions:** [postmortem.md](../../docs/templates/postmortem.md) · [release-gates.md](./release-gates.md) · [security-gates.md](./security-gates.md) · [ai-debugging-workflow.md](../../ai-ecosystem/agents/ai-debugging-workflow.md)

---

## 1. Severity Definitions & SLA Matrix

| Severity | Label | Definition / Impact Criteria | Ack SLA | Mitigation / Containment | Permanent Fix SLA | Status Update Cadence | Release Gate |
|---|---|---|---|---|---|---|---|
| **S1** | **Critical / Outage** | Complete production outage; data loss/corruption; active security breach or cross-tenant leak; payment double-charge/loss; auth completely broken | `<= 15 min` (24/7 page) | `<= 1h` (rollback / kill-switch / isolate) | `<= 24h` | Every `30 min` until resolved | **HARD BLOCK** / halt rollout |
| **S2** | **High / Major** | Core business journey broken for significant user subset with no practical workaround; severe latency/5xx breach; High security vuln; failed webhook/billing sync | `<= 30 min` (business hrs / on-call) | `<= 4h` | `<= 5 business days` | Every `2h` while active | **HARD BLOCK** |
| **S3** | **Medium / Moderate** | Non-critical feature degraded or impaired with viable workaround; isolated edge-case error; Medium security gap; moderate accessibility/responsive bug | `<= 4 business hrs` | `<= 2 business days` | `<= 15–30 days` (next sprint/release) | Daily / ticket comment | Conditional (document workaround) |
| **S4** | **Low / Minor** | Cosmetic defect, typo, minor spacing/motion glitch, rare non-blocking edge case, low-impact doc inaccuracy | `<= 2 business days` | N/A | `<= 90 days` / backlog | On state change | Non-blocking |

---

## 2. Severity vs Priority Disambiguation

| Dimension | Definition | Who Sets It | Changes Over Time? |
|---|---|---|---|
| **Severity (`S1–S4`)** | Objective technical & user blast radius of the defect | Engineering / QA / Security | Rarely (only when new impact discovered) |
| **Priority (`P0–P3`)** | Business urgency & scheduling order (e.g., SLA contract, launch deadline, exec escalation) | Product / Release Manager + Eng Lead | Yes (re-evaluated during triage) |

**Escalation Rule:** Any security vulnerability, tenant-isolation defect, or financial/ledger discrepancy is floored at minimum **S2** (or **S1** if exploitable in production or data-impacting) regardless of affected user count.

---

## 3. Domain-Specific Automatic Severity Floors

| Defect Class | Minimum Severity | Required Verification Before Close |
|---|---|---|
| Cross-tenant read/write/export leak | **S1** | Negative tenant-isolation regression test + audit-log blast-radius check |
| Active credential / private key leaked in repo/log | **S1** | Key rotated at provider + history scrubbed + secret-scan clean |
| Monetary calculation / tax / ledger imbalance | **S1** | Reconciliation script + property/unit test + finance sign-off |
| Auth bypass / privilege escalation / SQLi / RCE | **S1** | Security re-test + regression test + WAF/alert rule |
| Duplicate payment / missed webhook idempotency | **S1** or **S2** | Idempotency test + ledger reconciliation |
| Production crash loop / 5xx > 1% | **S1** | Rollback verified + root-cause fix + alert tuned |
| WCAG 2.2 AA blocker preventing core form/checkout | **S2** | Keyboard + screen-reader + axe-core verification |
| Broken non-critical report export with CSV workaround | **S3** | Automated integration test |
| Visual misalignment at single viewport without clipping | **S4** | Visual regression snapshot update |

---

## 4. Mandatory Defect Lifecycle & Exit Criteria

- [ ] **Triage:** Repro steps, exact environment/version/SHA, tenant/request ID (redacted PII), expected vs actual behavior, and severity assigned.
- [ ] **Containment (`S1`/`S2`):** Incident Commander assigned, rollback/feature flag evaluated, affected tenants/data quantified.
- [ ] **Root Cause Analysis:** 5-Whys / technical root cause documented (avoid symptom-only patching).
- [ ] **Regression Test (`S1`–`S3`):** Automated test verified failing before fix and passing after fix per [testing-standards.md](../../.ai/standards/testing-standards.md).
- [ ] **Postmortem (`S1` always, `S2` if customer-facing outage):** Drafted `< 48h`, finalized `< 5 business days` using [postmortem.md](../../docs/templates/postmortem.md) with tracked prevention actions.
- [ ] **Verification & Closure:** Verified in staging/production on exact target build SHA; zero unverified "cannot reproduce" silent closures on `S1`/`S2`.

## 5. Defect Intake Minimum Payload

| Field | Mandatory? | Notes |
|---|---|---|
| Summary & Impacted Journey | Yes | Actionable 1-line title |
| Severity (`S1–S4`) & Priority (`P0–P3`) | Yes | Assigned via Sections 1 & 3 |
| Commit SHA / Release Version / Env | Yes | `prod` / `staging` / `local` |
| Correlation / Request ID | Yes (API/backend) | Enables log/trace lookup without PII |
| Minimal Repro Steps | Yes | Deterministic sequence |
| Expected vs Actual Outcome | Yes | Observable contract breach |
| Workaround Available? | Yes | `Yes (describe)` / `No` |
| Security / Tenant / Financial Impact? | Yes | Flags auto-floor escalation |
