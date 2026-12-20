# Risk Assessment Matrix

> **Type:** Quantitative Technical, Security, Delivery & Operational Risk Scoring System  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [security-review.md](../../.ai/reviews/security-review.md) · [disaster-recovery.md](../../.ai/devops/disaster-recovery.md)  
> **Companions:** [threat-model-template.md](../../templates/security/threat-model-template.md) · [architecture-review-checklist.md](./architecture-review-checklist.md) · [release-gates.md](./release-gates.md) · [technical-debt-checklist.md](./technical-debt-checklist.md)

---

## 1. Probability × Impact Scoring Matrix (`1–25`)

| Likelihood \ Impact | `1 — Negligible` (Minor inconvenience) | `2 — Minor` (Localized, workaround) | `3 — Moderate` (Degraded SLA / rework) | `4 — Major` (Outage / breach / cost spike) | `5 — Catastrophic` (Data loss / legal / insolv.) |
|---|---|---|---|---|---|
| **`5 — Almost Certain`** (`> 80%`) | `5` (LOW) | `10` (MED) | `15` (HIGH) | `20` (CRIT) | `25` (CRIT) |
| **`4 — Likely`** (`50–80%`) | `4` (LOW) | `8` (MED) | `12` (HIGH) | `16` (CRIT) | `20` (CRIT) |
| **`3 — Possible`** (`20–50%`) | `3` (LOW) | `6` (MED) | `9` (MED) | `12` (HIGH) | `15` (HIGH) |
| **`2 — Unlikely`** (`5–20%`) | `2` (LOW) | `4` (LOW) | `6` (MED) | `8` (MED) | `10` (MED) |
| **`1 — Rare`** (`< 5%`) | `1` (LOW) | `2` (LOW) | `3` (LOW) | `4` (LOW) | `5` (LOW*) |

*\*Rule: Impact `5` (data loss, cross-tenant breach, regulatory non-compliance) is floored at minimum **HIGH** review visibility regardless of likelihood.*

---

## 2. Risk Tier Governance & Approval Thresholds

| Score Range | Risk Tier | Approval Required | Treatment Mandate | Review Cadence | Release Gate |
|---|---|---|---|---|---|
| `16–25` | **CRITICAL** | VP Eng + Security/SRE Lead | Mitigate/avoid immediately; documented fallback & kill-switch required | Weekly (daily if active) | **HARD BLOCK** until reduced `< 12` |
| `12–15` | **HIGH** | Staff Engineer + EM | Active mitigation plan + contingency trigger before execution | Bi-weekly | Conditional only with executive waiver |
| `6–11` | **MEDIUM** | Tech Lead / Code Owner | Standard control implementation & monitoring | Monthly / sprint review | Non-blocking with tracked owner |
| `1–5` | **LOW** | Feature Owner | Accept & monitor passively | Quarterly | Non-blocking |

---

## 3. Risk Treatment Strategies

| Strategy | When to Apply | Required Artifact |
|---|---|---|
| **Avoid** | Impact unacceptable and non-essential feature/vendor | ADR documenting rejected scope |
| **Mitigate** | Risk reducible via architecture, controls, tests, or automation | Implementation tickets + residual score target |
| **Transfer** | Financial/infra risk appropriately covered by SLA, managed service, or insurance | Contract/SLA review + vendor exit plan |
| **Accept** | Residual score `<= 5` (or rare justified `<= 11`) within risk appetite | Time-boxed acceptance record with expiry `<= 90 days` |

---

## 4. Mandatory Risk Domain Checklist

- [ ] **Security & Privacy:** AuthN/AuthZ gaps, BOLA/IDOR, supply-chain compromise, secret exposure, PII residency, cross-tenant leakage.
- [ ] **Data Integrity & Financial:** Non-transactional multi-step writes, missing idempotency, floating-point money, irreversible migrations, backup restore failure.
- [ ] **Availability & Scalability:** Single points of failure, connection-pool exhaustion, unbounded queries, third-party API outage, regional failure.
- [ ] **Delivery & Architecture:** Unclear requirements, unvalidated vendor/AI dependency, bus-factor = 1, untested legacy component, underestimated migration.
- [ ] **Compliance & Legal:** GDPR/DSR gaps, PCI scope expansion, missing audit trail, OSS license incompatibility, SLA penalty exposure.
- [ ] **AI / Automation:** Prompt injection, hallucinated output in critical path, excessive MCP permissions, uncontrolled token spend, data egress to third-party models.
- [ ] **Cost & Vendor Lock-In:** Unbounded cloud egress/compute, missing budget alerts, proprietary storage/runtime with no migration path.

---

## 5. Standard Risk Register Schema

| Risk ID | Category | Risk Statement (Cause -> Event -> Impact) | L (1–5) | I (1–5) | Inherent Score | Tier | Mitigation / Control | Owner | Residual (L×I) | Review Date | Status |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `RSK-001` | — | — | — | — | — | — | — | — | — | — | `OPEN` |

## 6. Escalation Triggers

- [ ] Inherent or residual score crosses `>= 12` (escalate to Engineering Manager + Staff Engineer).
- [ ] Accepted risk approaches expiry date within `14 days` without mitigation or formal re-acceptance.
- [ ] New regulatory mandate, CVE, vendor deprecation, or incident shifts Likelihood upward by `>= 1`.
- [ ] Two or more correlated `MEDIUM` risks share the same failure domain (aggregate escalation to `HIGH`).
