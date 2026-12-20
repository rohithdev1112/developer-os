# Project Health Score

> **Type:** Weighted Engineering Health Scoring Model (`0–100`)  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [base-contract.md](../../.ai/standards/base-contract.md)  
> **Companions:** [project-audit-checklist.md](./project-audit-checklist.md) · [engineering-quality-gates.md](./engineering-quality-gates.md) · [security-gates.md](./security-gates.md) · [technical-debt-checklist.md](./technical-debt-checklist.md)

---

## 1. Weighted Domain Scoring Model (`Total = 100 Points`)

| Domain | Weight | Max Score | Primary Measurement Signals | Source Gate / Checklist |
|---|---|---|---|---|
| **1. Security & Isolation** | `20%` | `20` | Open Crit/High CVEs, secret hygiene, ASVS L2 pass, tenant isolation tests | [security-gates.md](./security-gates.md) |
| **2. Reliability & Observability** | `15%` | `15` | SLO attainment, MTTR, alert noise, DLQ health, backup restore drill age | [production-readiness-checklist.md](./production-readiness-checklist.md) |
| **3. Test Quality & CI/CD** | `15%` | `15` | Coverage thresholds, real-DB integration tests, flaky rate, deploy frequency, CFR | [engineering-quality-gates.md](./engineering-quality-gates.md) |
| **4. Architecture & Code Quality** | `15%` | `15` | Layer purity, strict typing, circular deps, PR review cycle, debt density | [architecture-review-checklist.md](./architecture-review-checklist.md) |
| **5. Performance & Scalability** | `10%` | `10` | Core Web Vitals p75, API p95/p99, N+1 count, pool saturation, bundle budget | [performance-gates.md](./performance-gates.md) |
| **6. Database & Data Integrity** | `10%` | `10` | Constraints, index health, expand/contract compliance, ledger/migration safety | [database-migration.md](../../checklists/database-migration.md) |
| **7. Accessibility & UX Quality** | `5%` | `5` | WCAG 2.2 AA violations, Lighthouse A11y, UI state completeness | [accessibility-gates.md](./accessibility-gates.md) |
| **8. Documentation & Operability** | `5%` | `5` | README freshness, ADR currency, OpenAPI parity, runbook coverage | [documentation-gates.md](./documentation-gates.md) |
| **9. Dependency & Debt Hygiene** | `5%` | `5` | EOL runtimes, major lag, P0/P1 open debt count, expired waivers | [technical-debt-checklist.md](./technical-debt-checklist.md) |
| **TOTAL** | **`100%`** | **`100`** | — | — |

---

## 2. Sub-Score Rubric (Per Domain, `0–5` Normalized × Weight)

| Raw Score | State | Definition |
|---|---|---|
| `5` | **Exemplary** | 100% automated, continuously enforced, zero open defects/gaps, trends improving |
| `4` | **Healthy** | Meets all mandatory standards; minor non-blocking improvements queued |
| `3` | **Acceptable** | Core controls present; partial automation or minor SLA drift |
| `2` | **Degraded** | Notable gaps, manual workarounds, or recurring SLA/budget breaches |
| `1` | **Weak** | Ad hoc / mostly missing controls; active operational or defect risk |
| `0` | **Critical Failure** | Control absent or active breach/data-loss/outage exposure |

**Calculation:** `Weighted Domain Points = (Raw Score / 5) × Domain Weight`  
**Composite Score:** `Sum of all 9 Weighted Domain Points` (`0.0 – 100.0`)

---

## 3. Health Band & Action Matrix

| Composite Score | Band | Mandatory Cap Rule | Governance Action |
|---|---|---|---|
| `90 – 100` | **GREEN — Production Exemplary** | None | Standard cadence; quarterly score refresh |
| `75 – 89` | **GREEN — Healthy** | None | Maintain 15% debt quota; target `< 4` domains |
| `60 – 74` | **AMBER — Watch / Remediation** | Capped if Security `< 4` | Allocate `20–30%` sprint capacity to weakest 2 domains |
| `40 – 59` | **RED — At Risk** | Feature expansion throttled | Exec review; formal 30-day remediation plan required |
| `< 40` | **CRITICAL — Freeze** | Mandatory release freeze | Halt non-critical features; remediate P0/S1 blockers |

**Hard Override Caps (Regardless of Total):**
- Security raw score `0–1` -> Composite capped at **`49` (RED)**.
- Reliability backup/restore unverified `> 90 days` -> Reliability raw score capped at **`2`**.
- Active unresolved `S1` defect or cross-tenant leak -> Composite capped at **`39` (CRITICAL)**.

---

## 4. DORA & Supporting Leading Indicators

| Metric | Elite | Healthy | Needs Action |
|---|---|---|---|
| Deployment Frequency | On-demand (multiple/day) | Weekly | `< Monthly` |
| Lead Time for Changes | `< 1 day` | `1–7 days` | `> 1 month` |
| Change Failure Rate | `<= 5%` | `6–15%` | `> 15%` |
| Mean Time to Restore (MTTR) | `< 1h` | `< 24h` | `> 24h` |
| CI Flaky Test Rate | `< 0.5%` | `0.5–1.5%` | `> 2%` |
| Open `S1` / `S2` Defect Age | `0` overdue | `0` `S1`, `< 2` `S2` | Any overdue `S1` |

---

## 5. Health Score Snapshot Template

| Domain | Weight | Raw (`0–5`) | Weighted | Trend (`↑/→/↓`) | Top Gap / Ticket | Owner |
|---|---|---|---|---|---|---|
| Security & Isolation | `20` | — | — | — | — | — |
| Reliability & Observability | `15` | — | — | — | — | — |
| Test Quality & CI/CD | `15` | — | — | — | — | — |
| Architecture & Code Quality | `15` | — | — | — | — | — |
| Performance & Scalability | `10` | — | — | — | — | — |
| Database & Data Integrity | `10` | — | — | — | — | — |
| Accessibility & UX Quality | `5` | — | — | — | — | — |
| Documentation & Operability | `5` | — | — | — | — | — |
| Dependency & Debt Hygiene | `5` | — | — | — | — | — |
| **TOTAL (After Cap Rules)** | **`100`** | — | **—** | — | — | — |
