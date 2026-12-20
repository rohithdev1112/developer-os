# Security & Technical Debt Audit Template

> **Authority:** Inherits [../../../AGENTS.md](../../../AGENTS.md), [../../../.ai/security/owasp-asvs.md](../../../.ai/security/owasp-asvs.md), [../../../.ai/security/owasp-top10.md](../../../.ai/security/owasp-top10.md), [../../../.ai/security/owasp-api-top10.md](../../../.ai/security/owasp-api-top10.md), and [../../../.ai/memory/forbidden-patterns.md](../../../.ai/memory/forbidden-patterns.md).  
> **Usage:** Duplicate per quarterly AppSec/debt cycle, major refactor, or pre-release security gate. Track both AppSec findings and technical debt in one prioritized remediation backlog.

---

## 1. Engagement Metadata

| Field | Value |
|---|---|
| Audit ID | `SEC-DEBT-YYYY-QN-NNN` |
| Target Repo / Service / Commit | `<repo / branch / SHA>` |
| ASVS Target Level | `<L2 Standard (default) | L3 High-Risk (financial/ledger/IdP/regulated)>` |
| Threat Model Ref | `<link or N/A — trigger threat-model.md if missing>` |
| Auditor(s) | `<Security Lead, Staff Engineer, Service Owner>` |
| Assessment Window | `<YYYY-MM-DD> to <YYYY-MM-DD>` |
| Automated Scans Run | `<SAST / DAST / SCA / Secret Scan / IaC / Container>` ([security-scan.ps1](../../../automation/scripts/security-scan.ps1), [audit-deps.ps1](../../../automation/scripts/audit-deps.ps1)) |
| Overall Gate Status | `<CLEAR | CONDITIONAL | BLOCKED>` |

---

## 2. Executive Risk Snapshot

| Metric | Current | Previous Cycle | Delta | Gate Target |
|---|---:|---:|---:|---|
| Critical / `BLOCKER` Vulnerabilities | | | | `0` |
| High Vulnerabilities | | | | `0` unmitigated |
| Cross-Tenant / AuthZ Gaps | | | | `0` |
| Forbidden Pattern Violations | | | | `0` |
| Outdated / Vulnerable Dependencies (High+) | | | | `0` |
| Total Debt Principal (eng-days) | | | | Trending down QoQ |
| Estimated Debt Interest (eng-days / sprint) | | | | `<= 15%` sprint capacity |

---

## 3. OWASP / ASVS Control Assessment Matrix

| Control Area | OWASP Web (2021) | OWASP API (2023) | ASVS v4.0.3 Section | Status (`PASS/PARTIAL/FAIL/N/A`) | Finding IDs | Verification Evidence | Reference |
|---|---|---|---|---|---|---|---|
| Access Control & Tenant Isolation | A01 | API1, API3, API5 | V4 (Access Control) | | | | [authorization-rbac-abac.md](../../../.ai/security/authorization-rbac-abac.md) · [multi-tenant-isolation.md](../../../.ai/security/multi-tenant-isolation.md) |
| Cryptography & Secret Hygiene | A02 | — | V6 (Crypto), V2.4 | | | | [cryptography.md](../../../.ai/security/cryptography.md) · [secrets.md](../../../.ai/security/secrets.md) |
| Input Validation, SQLi/NoSQLi, XSS, SSRF | A03, A10 | API7 | V5 (Validation/Encoding) | | | | [sql-injection.md](../../../.ai/security/sql-injection.md) · [nosql-injection.md](../../../.ai/security/nosql-injection.md) · [xss.md](../../../.ai/security/xss.md) · [ssrf.md](../../../.ai/security/ssrf.md) |
| Insecure Design & Business Logic Abuse | A04 | API6 | V1 (Architecture) | | | | [threat-model.md](../../../.ai/prompts/threat-model.md) · [payment-pci.md](../../../.ai/security/payment-pci.md) |
| Security Misconfiguration & Headers | A05 | API8 | V14 (Config) | | | | [headers.md](../../../.ai/security/headers.md) · [csrf.md](../../../.ai/security/csrf.md) |
| Vulnerable / Unpinned Components | A06 | API9 | V14.2 (Dependencies) | | | | [supply-chain.md](../../../.ai/security/supply-chain.md) · [dependency-standards.md](../../../.ai/standards/dependency-standards.md) |
| AuthN, Passwords, Sessions & JWT | A07 | API2 | V2 (AuthN), V3 (Session) | | | | [authentication.md](../../../.ai/security/authentication.md) · [sessions.md](../../../.ai/security/sessions.md) · [jwt.md](../../../.ai/security/jwt.md) |
| Integrity, Webhooks & File Uploads | A08 | API10 | V12 (Files), V10 | | | | [webhook-security.md](../../../.ai/security/webhook-security.md) · [uploads.md](../../../.ai/security/uploads.md) |
| Logging, Monitoring & PII Redaction | A09 | — | V7 (Error/Log) | | | | [logging.md](../../../.ai/security/logging.md) · [logging-standards.md](../../../.ai/standards/logging-standards.md) |
| Resource Limits, Rate Limiting & Quotas | — | API4 | V2.2, V11 | | | | [rate-limiting.md](../../../.ai/security/rate-limiting.md) |

---

## 4. AppSec Findings Register

| ID | Severity | CVSS / Vector | ASVS / OWASP | Endpoint / `file:line` | Exploit Preconditions | Impact | Fix Strategy | Verification Test | Owner | SLA Due |
|---|---|---|---|---|---|---|---|---|---|---|
| `SEC-001` | `<CRITICAL/HIGH/MED/LOW>` | | | | | | | | | |

---

## 5. Technical Debt Classification (Fowler Quadrant)

Classify every significant debt item to separate deliberate engineering trade-offs from systemic defects:

| Quadrant | Definition | Item IDs | Count | Strategic Action |
|---|---|---|---:|---|
| **Reckless & Deliberate** | Known shortcuts violating core standards / forbidden patterns | | | Pay down immediately; prevent recurrence via CI/lint rule |
| **Reckless & Inadvertent** | Outdated design, weak typing, missing architectural boundaries | | | Remediate via targeted refactor + team review guardrail |
| **Prudent & Deliberate** | Time-boxed MVP trade-off with documented ADR & payoff trigger | | | Track expiry date; schedule payoff before interest spikes |
| **Prudent & Inadvertent** | Better domain model discovered post-launch | | | Refactor incrementally alongside touched features |

---

## 6. Debt Principal & Interest Ledger

- **Principal:** Estimated engineering effort (days) to eliminate the debt cleanly with tests.
- **Interest:** Recurring tax (hours/days per sprint) paid in defect triage, slower delivery, outage risk, or onboarding friction.
- **Payback Ratio:** `Annualized Interest / Principal` — prioritize items with highest payback ratio or active security/reliability amplification.

| Debt ID | Area / Module | Quadrant | Principal (d) | Interest (d/sprint) | Payback Ratio | Reliability / Security Amplifier | Refactor Scope | Ref / ADR | Owner | Target Quarter |
|---|---|---|---:|---:|---:|---|---|---|---|---|
| `DEBT-001` | `<module/path>` | | | | | `<High/Med/Low>` | `<Bounded change>` | [refactoring.md](../../../.ai/workflows/refactoring.md) | | |

---

## 7. Forbidden Pattern Scan Summary

Cross-check against [../../../.ai/memory/forbidden-patterns.md](../../../.ai/memory/forbidden-patterns.md):

| Pattern Category | Occurrences | Locations | Disposition |
|---|---:|---|---|
| String-concatenated SQL / raw dynamic NoSQL operators | | | |
| Client-side-only authz / trusted client `tenantId`/`role`/`price` | | | |
| JWT/secrets in `localStorage` or unencrypted `AsyncStorage` | | | |
| Floating-point money/tax/ledger math | | | |
| Destructive single-deploy migrations / missing constraints | | | |
| Silent `catch {}` / `200 OK` on app errors / leaked stack traces | | | |
| Unbounded `SELECT *` / N+1 loops / unpaginated endpoints | | | |
| Committed secrets, unpinned supply-chain actions, dead code | | | |

---

## 8. SLA-Driven Remediation Schedule

| Priority | Severity / Type | Containment SLA | Fix SLA | Escalation Trigger | Merge / Release Policy |
|---|---|---|---|---|---|
| **P0** | Exploited / `CRITICAL` AppSec / Cross-tenant / Secret leak | `< 4 hours` | `< 24–72 hours` | Page Security Lead + IC immediately; trigger [incident-and-release-decision-tree.md](../decision-trees/incident-and-release-decision-tree.md) | Block all releases; rotate/revoke immediately |
| **P1** | `HIGH` AppSec / `Reckless` forbidden pattern | `< 24 hours` | `<= 14 days` | Security Lead + Engineering Lead | Block GA; time-bounded waiver required for temporary pass |
| **P2** | `MEDIUM` AppSec / High-interest debt (`ratio >= 1.5`) | Next triage | `<= 30–60 days` | Tracked in sprint capacity (`15–20%` allocation) | Allowed to ship with tracked ticket & due date |
| **P3** | `LOW` AppSec / Low-interest debt / `NIT` | Backlog | `<= 90 days` | Quarterly review | Opportunistic alongside touched files |

---

## 9. Verification & Sign-Off

- [ ] All `P0` findings closed and re-tested with negative/regression test coverage.
- [ ] All `P1` findings closed or formally waived (`<= 14d` expiry, compensating control active).
- [ ] Automated scans re-run post-fix with evidence attached.
- [ ] Debt principal/interest baseline updated for next quarterly cycle.

| Role | Name | Decision (`CLEAR / CONDITIONAL / BLOCKED`) | Date | Signature / Ref |
|---|---|---|---|---|
| Security Lead | | | | |
| Principal / Staff Engineer | | | | |
| Service / Repo Owner | | | | |

**Related Instruments:** [./full-project-audit-template.md](./full-project-audit-template.md) · [../scorecards/engineering-readiness-scorecard.md](../scorecards/engineering-readiness-scorecard.md) · [../review-matrices/pr-risk-review-matrix.md](../review-matrices/pr-risk-review-matrix.md) · [../../../.ai/prompts/security-audit.md](../../../.ai/prompts/security-audit.md)
