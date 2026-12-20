# Full Project Audit Report Template

> **Scoring Source:** [../scorecards/engineering-readiness-scorecard.md](../scorecards/engineering-readiness-scorecard.md) & [../scorecards/scorecard-weights.json](../scorecards/scorecard-weights.json)  
> **Compliance Baseline:** [../review-matrices/domain-compliance-matrix.md](../review-matrices/domain-compliance-matrix.md) · [../../../AGENTS.md](../../../AGENTS.md) · [../../../checklists/production-launch.md](../../../checklists/production-launch.md)  
> **Usage:** Duplicate per engagement/milestone. Delete zero sections; mark non-applicable items `N/A` with rationale.

---

## 1. Document Metadata

| Field | Value |
|---|---|
| Audit ID | `AUD-YYYY-MM-NNN` |
| System / Repository | `<name / repo URL / branch / commit SHA>` |
| Domain Classification | `<ERP / CRM / Billing / SaaS / Admin CRM / Portfolio / Landing / Mobile / 3D>` |
| Stack Profile | `<Next.js / Node / Express / PHP-Laravel / PG / MySQL / Mongo / Expo / RN CLI>` |
| Tenancy & Data Sensitivity | `<Single / Pool / Bridge / Silo> · <Public / Internal / PII / PCI / Regulated>` |
| Audit Period | `<YYYY-MM-DD> to <YYYY-MM-DD>` |
| Audit Team | `<Lead Auditor, Security Reviewer, DB/Arch Reviewer, QA/Perf Reviewer>` |
| Target Gate | `<Pre-Launch / Quarterly / Client Handover / Post-Incident / M&A Due Diligence>` |
| Overall Disposition | `<PASS (A/B) | CONDITIONAL (C) | BLOCKED (D) | REJECT / VETOED (F)>` |

---

## 2. Executive Summary

- **Final Weighted Score:** `<XX.XX / 100.00>` — **Grade:** `<A | B | C | D | F>`
- **Active Hard Vetoes:** `<None | List exact veto trigger(s)>`
- **Top 3 Business / Operational Risks:**
  1. `<Risk statement, business impact, severity>`
  2. `<Risk statement, business impact, severity>`
  3. `<Risk statement, business impact, severity>`
- **Immediate Go / No-Go Recommendation:** `<Approve | Conditional with deadline | Block release until P0/P1 closed>`
- **Key Strengths Verified:** `<Concise bullet summary backed by evidence>`

---

## 3. Scope, Methodology & Limitations

- **In Scope:** `<Services, repos, APIs, DB schemas, mobile builds, IaC, CI/CD pipelines, runbooks>`
- **Out of Scope:** `<Explicit exclusions and owner>`
- **Verification Executed:**
  - [ ] Static & architecture review ([architecture-review.md](../../../.ai/reviews/architecture-review.md))
  - [ ] Security & ASVS L2/L3 review ([security-audit.md](../../../checklists/security-audit.md), [owasp-asvs.md](../../../checklists/owasp-asvs.md))
  - [ ] Database schema, index & migration review ([database-review.md](../../../.ai/reviews/database-review.md))
  - [ ] Test suite, lint, typecheck & build verification ([run-tests.ps1](../../../automation/scripts/run-tests.ps1), [lint-all.ps1](../../../automation/scripts/lint-all.ps1), [build-all.ps1](../../../automation/scripts/build-all.ps1))
  - [ ] Dependency & secret scan ([audit-deps.ps1](../../../automation/scripts/audit-deps.ps1), [security-scan.ps1](../../../automation/scripts/security-scan.ps1))
  - [ ] Performance, accessibility & UX review ([performance-web.md](../../../checklists/performance-web.md), [accessibility-wcag.md](../../../checklists/accessibility-wcag.md))
  - [ ] Disaster recovery & observability drill ([disaster-recovery.md](../../../checklists/disaster-recovery.md), [observability-otel.md](../../../.ai/devops/observability-otel.md))
- **Unverified Gaps / Constraints:** `<Missing prod access, unavailable load environment, pending external pentest>`

---

## 4. Weighted Readiness Scoring Table

| Category | Weight | Floor | Veto | Score (0–5) | Weighted | Status | Evidence Artifact | Primary Gap |
|---|---:|---:|:---:|---:|---:|---|---|---|
| Security & Privacy | 18 | 4.0 | YES | | | `<PASS/FLOOR/VETO>` | | |
| Architecture & Modularity | 14 | 3.5 | YES | | | `<PASS/FLOOR/VETO>` | | |
| Domain & Data Integrity | 12 | 4.0 | YES | | | `<PASS/FLOOR/VETO>` | | |
| Testing & Quality Verification | 12 | 3.0 | No | | | `<PASS/GAP>` | | |
| Performance & Scalability | 10 | 3.0 | No | | | `<PASS/GAP>` | | |
| Observability & Incident Readiness | 8 | 3.0 | No | | | `<PASS/GAP>` | | |
| CI/CD & Release Safety | 8 | 3.0 | No | | | `<PASS/GAP>` | | |
| Maintainability & Code Health | 8 | 3.0 | No | | | `<PASS/GAP>` | | |
| Accessibility & UX Completeness | 5 | 3.0 | No | | | `<PASS/GAP>` | | |
| Documentation & Operational Handoff | 5 | 3.0 | No | | | `<PASS/GAP>` | | |
| **TOTAL** | **100** | — | — | — | **`/ 100`** | **`<GRADE>`** | — | **Veto Count:** `<0>` |

---

## 5. Finding Summary Counts

| Severity | Open | Accepted Risk (Waived) | Fixed During Audit | Target SLA |
|---|---:|---:|---:|---|
| `BLOCKER` | | | | Immediate (release halt) |
| `HIGH` | | | | `<= 7–14 days` |
| `MEDIUM` | | | | `<= 30 days` |
| `LOW` | | | | `<= 90 days` |
| `NIT` | | | | Opportunistic |

---

## 6. Detailed Findings Register

Use one row per finding (attach deep-dive block below for every `BLOCKER`/`HIGH` finding):

| ID | Severity | Category | Location (`file:line` / Resource) | Control / Standard Ref | Failure / Exploit Scenario | Remediation Summary | Owner | Due Date | Status |
|---|---|---|---|---|---|---|---|---|---|
| `F-001` | `<BLOCKER>` | `<security>` | `<path:line>` | `<ASVS Vx.y.z / Rule>` | `<Concrete impact>` | `<Minimal fix>` | `<@owner>` | `<YYYY-MM-DD>` | `<Open>` |

### Critical / High Finding Detail Schema

- **Finding ID & Title:** `<F-XXX — Concise title>`
- **Severity & Veto Impact:** `<BLOCKER | HIGH> · <Triggers Veto: Yes/No>`
- **Affected Surface & Evidence:** `<file:line, endpoint, commit SHA, command output/log ref>`
- **Root Cause:** `<Systemic or design cause>`
- **Impact / Exploit Scenario:** `<Who/what fails, data/financial/tenant exposure>`
- **Exact Remediation:** `<Required code/schema/config change>`
- **Verification Criteria:** `<Automated test, scan, or metric proving closure>`

---

## 7. Domain Compliance Verification

| Mandatory Control Group | Applicable? | Status | Evidence / Deviation |
|---|:---:|---|---|
| Server-side RBAC/ABAC & tenant isolation | `<Yes/No>` | `<Pass/Fail/N/A>` | |
| Financial precision & immutable ledger (if Billing/ERP) | `<Yes/No>` | `<Pass/Fail/N/A>` | |
| Privacy, consent, retention & export/delete workflows | `<Yes/No>` | `<Pass/Fail/N/A>` | |
| WCAG 2.2 AA & all 4 UI states | `<Yes/No>` | `<Pass/Fail/N/A>` | |
| Performance / CWV / mobile FPS / 3D disposal budgets | `<Yes/No>` | `<Pass/Fail/N/A>` | |
| Backup restore & rollback drill verified | `<Yes/No>` | `<Pass/Fail/N/A>` | |

---

## 8. Remediation Roadmap

| Horizon | Window | Finding IDs | Workstream / Deliverable | Owner | Exit Verification |
|---|---|---|---|---|---|
| **P0 — Immediate Contain** | `0–7 days` | | Close all vetoes & `BLOCKER` findings; rotate exposed creds; halt unsafe deploys | | Re-scan + negative tests green |
| **P1 — Pre-GA Hardening** | `8–30 days` | | Close `HIGH` findings, meet all category floors, reach score `>= 80.0` | | Scorecard re-grade `>= B` |
| **P2 — Structural Health** | `31–60 days` | | Close `MEDIUM` findings, observability/load gaps, tech debt refactors | | CI gates enforce regression floor |
| **P3 — Continuous Polish** | `61–90 days` | | Close `LOW` items, documentation sync, next-quarter ADR queue | | Tracked in normal sprint backlog |

---

## 9. Risk Acceptance / Waiver Log

| Finding ID | Residual Risk Description | Compensating Control | Approvers (Eng + Sec + Product) | Expiry Date (`<= 14d` High) | Ticket Ref |
|---|---|---|---|---|---|
| | | | | | |

---

## 10. Sign-Off Block

| Role | Name | Decision (`APPROVE / CONDITIONAL / REJECT`) | Date | Signature / Ref |
|---|---|---|---|---|
| Lead Auditor | | | | |
| Engineering Lead | | | | |
| Security Lead | | | | |
| Database / Platform Lead | | | | |
| Product / Stakeholder Owner | | | | |

**Companion Template:** [./security-and-debt-audit-template.md](./security-and-debt-audit-template.md) · **Pre-Release Gate:** [../../../checklists/pre-release.md](../../../checklists/pre-release.md)
