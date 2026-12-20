# Maintenance Checklist

> **Type:** Recurring Operational Maintenance, Patching & Reliability Hygiene  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [disaster-recovery.md](../../.ai/devops/disaster-recovery.md) · [dependency-standards.md](../../.ai/standards/dependency-standards.md)  
> **Companions:** [project-health-score.md](./project-health-score.md) · [technical-debt-checklist.md](./technical-debt-checklist.md) · [security-gates.md](./security-gates.md) · [backup-verify.yml](../../automation/github/workflows/backup-verify.yml)

---

## 1. Maintenance Cadence Overview

| Cadence | Primary Objective | Key Automation / Reference |
|---|---|---|
| **Weekly** | Alert hygiene, DLQ, dependency PRs, error/SLO drift | [audit-deps.ps1](../../automation/scripts/audit-deps.ps1) · [slo-alerting.md](../../.ai/devops/slo-alerting.md) |
| **Monthly** | Security patches, runtime/DB health, debt paydown, cost & certs | [security-scan.ps1](../../automation/scripts/security-scan.ps1) · [project-health-score.md](./project-health-score.md) |
| **Quarterly** | Restore drill, secret/key rotation, access audit, EOL & DR test | [restore-db.ps1](../../automation/scripts/restore-db.ps1) · [incident-response.md](../../.ai/devops/incident-response.md) |
| **Semi-Annual / Annual** | Major framework/DB upgrades, pen-test, architecture & SLA review | [project-audit-checklist.md](./project-audit-checklist.md) · [risk-assessment-matrix.md](./risk-assessment-matrix.md) |

---

## 2. Weekly Hygiene Checklist `[HIGH]`

- [ ] Review error-tracking spikes, new exception classes, and elevated 4xx/5xx routes; triage per [bug-severity-matrix.md](./bug-severity-matrix.md).
- [ ] Verify SLO error-budget burn and silence/fix noisy alerts causing fatigue.
- [ ] Inspect background queue lag and clear/investigate dead-letter queues (DLQ).
- [ ] Confirm automated daily backup jobs succeeded with zero missed snapshots.
- [ ] Merge/triage patch dependency PRs ([renovate.json](../../renovate.json) / [dependabot.yml](../../.github/dependabot.yml)) after CI pass.
- [ ] Fix or close quarantined flaky tests exceeding 48h SLA.
- [ ] Check expiring temporary waivers (`<= 14 days`) and active feature flags eligible for cleanup (`> 30 days` at 100%).

## 3. Monthly Maintenance Checklist `[HIGH]`

- [ ] Run full security scan and dependency audit via [security-scan.ps1](../../automation/scripts/security-scan.ps1) and [audit-deps.ps1](../../automation/scripts/audit-deps.ps1); patch Critical/High within SLA.
- [ ] Patch base OS/container images and rebuild/promote verified digests.
- [ ] Review database health: slow query log (`pg_stat_statements` / MySQL slow log), unused indexes, table bloat, replication lag, storage growth, and connection-pool peaks.
- [ ] Audit Core Web Vitals (RUM p75), API p95/p99 latency trends, and JS bundle drift against [performance-gates.md](./performance-gates.md).
- [ ] Verify TLS certificates, mobile signing certs, API keys, and domain renewals expiring within `60 days`.
- [ ] Review cloud/SaaS/AI-token spend anomalies vs budget and prune orphaned resources (unused snapshots, previews, volumes).
- [ ] Reconcile billing/ledger/webhook audit logs where financial domain applies.
- [ ] Verify disk space, log retention, and PII/GDPR purge job execution.
- [ ] Record updated [project-health-score.md](./project-health-score.md) metrics and close scheduled P1/P2 debt items.

## 4. Quarterly Governance & Resilience Checklist `[BLOCKER]`

- [ ] Execute isolated **backup restore drill** via [restore-db.ps1](../../automation/scripts/restore-db.ps1) / [backup-verify.yml](../../automation/github/workflows/backup-verify.yml) and verify measured RTO/RPO meet SLA.
- [ ] Rotate high-privilege credentials, API tokens, webhook secrets, and service-account keys per [secrets.md](../../.ai/security/secrets.md).
- [ ] Perform RBAC/IAM access review across cloud, git, CI/CD, DB, secret vault, and third-party SaaS; revoke stale/departed accounts.
- [ ] Re-verify multi-tenant isolation and run targeted security regression check on auth/upload/payment endpoints.
- [ ] Run tabletop incident-response / rollback drill and update stale runbooks (`> 90 days` unreviewed).
- [ ] Review upcoming EOL dates for Node.js, PHP, PostgreSQL/MySQL/MongoDB, React/Next.js, React Native, and OS base images; schedule upgrade sprints `>= 6 months` before EOL.
- [ ] Re-run accessibility smoke check on core flows and validate OpenAPI/README/ADR accuracy.
- [ ] Re-evaluate [risk-assessment-matrix.md](./risk-assessment-matrix.md) and renew or close accepted risks reaching `90-day` expiry.

## 5. Semi-Annual / Annual Review `[STANDARD]`

- [ ] Schedule external penetration test or comprehensive internal audit via [project-audit-checklist.md](./project-audit-checklist.md).
- [ ] Review OSS licenses and third-party vendor SLA/pricing/lock-in risks.
- [ ] Conduct capacity forecast for next 12–24 months (DB storage, compute, bandwidth, concurrency).
- [ ] Audit AI model versions, prompt drift, MCP registry permissions, and deprecation timelines per [ai-ecosystem/README.md](../../ai-ecosystem/README.md).
- [ ] Verify legal, privacy, tax, PCI, and compliance documentation remains aligned with regulatory changes.

---

## 6. Maintenance Execution Log

| Cycle / Date (UTC) | Scope Executed | Findings / Incidents | Restore RTO / RPO | Health Score | Next Review Date | Owner |
|---|---|---|---|---|---|---|
| — | `Weekly / Monthly / Quarterly` | — | — | `— / 100` | — | — |
