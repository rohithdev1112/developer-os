# Admin CRM Starter Pack — Project Template

> **Reusable Zero-Source-Code Template:** Copy this pack into a new **internal staff-only back-office operations CRM** repository to establish control-plane isolation, IP allow-list/mTLS gating, maker-checker approvals, break-glass impersonation audit, dry-run bulk ops, and DLP-hardened exports before writing application code.  
> **Authority Chain:** [AGENTS.md](../../AGENTS.md) · [Standards Index](../../.ai/standards/README.md) · [Admin CRM Stack Standard](../../stack-standards/domains/admin-crm.md) · [SaaS Multi-Tenant Spec](../../.ai/domains/saas-multi-tenant.md)  
> **Strict Boundary:** This pack governs the **isolated internal control plane** — NOT customer-facing sales pipelines/deals. For customer-facing CRM apps, use [../crm/README.md](../crm/README.md).

---

## 1. Overview

This starter pack defines the production blueprint for an **isolated internal operations plane (Admin CRM)** covering:

- **Network-Gated Control Plane:** Separate origin/deploy from public tenant apps, protected by corporate VPN / Zero-Trust proxy, **IP allow-listing**, **mTLS**, workforce SSO, and phishing-resistant hardware-key MFA (WebAuthn/FIDO2).
- **Super-RBAC & JIT Elevation:** Narrow least-privilege roles (`ops_viewer`, `support_agent`, `support_lead`, `billing_ops`, `security_admin`, `super_admin`) with time-bound Just-In-Time elevation — zero permanent god-mode.
- **Maker-Checker Approvals:** Dual-control workflows (`creator_id !== approver_id`) for tenant suspension/deletion, bulk credits/refunds above threshold, manual ledger adjustments, mass plan overrides, SSO resets, and large PII exports.
- **Break-Glass Impersonation Audit:** Ticket-gated, `<= 30 min` TTL, step-up MFA, un-dismissible high-contrast banner, dual-actor (`sub` + `act`) audit logging on every read/write, and hard blocks on sensitive mutations (password/MFA/SSO, API keys, payout details, tenant delete, full PII export).
- **Safe Bulk Ops, DLP Exports & SLA Queues:** **Dry-run-first** bulk mutations (row caps, async checkpoints, rollback snapshots), **DLP CSV exports** (justification, step-up MFA, formula neutralization, watermarking, expiring signed URLs, anomaly alerts), masked-by-default PII directory with audited reveal-on-reason, and SLA escalation queues.

---

## 2. Non-Negotiable Domain Invariants

| Invariant | Enforcement Requirement |
|---|---|
| **Isolated Internal Ops Plane** | Deploy on a dedicated internal origin/subdomain behind IP allow-list + VPN/Zero-Trust/mTLS; never mount `/admin` inside the public customer app router. Enforce `X-Robots-Tag: noindex, nofollow`, `X-Frame-Options: DENY`, `SameSite=Strict`, anti-CSRF, and strict CSP. |
| **No Permanent God-Mode** | Enforce narrow internal roles, absolute session expiry (`<= 8 hr`), idle timeout (`<= 15–30 min`), WebAuthn/FIDO2 MFA, and time-bound JIT elevation with ticket justification. |
| **Maker-Checker Dual Control** | High-blast-radius mutations require an independent second approver (`creator_id !== approver_id`) and step-up MFA; self-approval always returns `403`. |
| **Break-Glass Impersonation Governance** | Disabled unless authorized role + `ticket_ref` + `<= 30 min` TTL + step-up MFA + visible banner + dual-actor (`operator_id` + `impersonated_user_id`) audit + hard-blocked password/MFA/API-key/billing/delete actions. |
| **Dry-Run-First Bulk Operations** | Mandatory read-only diff preview with exact affected count, hard row caps, approval above threshold, throttled async checkpointed workers, cancellation, and rollback snapshots where reversible. |
| **DLP-Hardened CSV/XLSX Exports** | Mandatory export permission + ticket reason + step-up MFA above threshold, formula-injection neutralization, operator/timestamp/ID watermarking, single-use/short-lived private signed URLs (`<= 15–60 min`), and anomaly alerts. |
| **Masked PII & WORM SIEM Audit** | Mask sensitive PII by default with audited reveal-on-reason (`ticket_ref`). Stream all operator actions from append-only WORM audit storage (`UPDATE`/`DELETE` revoked) to external SIEM. |

---

## 3. Recommended Technology Stack

| Layer | Baseline Standard | Reference |
|---|---|---|
| **Web Frontend** | Next.js (App Router), React, TypeScript strict, Tailwind CSS, virtualized SLA/audit grids (isolated origin) | [nextjs.md](../../stack-standards/frontend/nextjs.md), [crm-erp-dashboard-ux.md](../../.ai/ui-ux/crm-erp-dashboard-ux.md) |
| **Backend API** | Node.js >= 22 LTS + Express isolated `/internal/v1/...` control-plane API (never direct browser DB access) | [nodejs.md](../../stack-standards/backend/nodejs.md), [express.md](../../stack-standards/backend/express.md) |
| **Audit & Analytics Data** | PostgreSQL 16/17 read replicas for ops dashboards/exports + append-only WORM audit store forwarded to SIEM | [postgresql.md](../../stack-standards/database/postgresql.md), [auditing.md](../../.ai/database/auditing.md) |
| **Cache & Async Bulk Jobs** | Redis 7+ (session idle timers, SLA locks, chunked bulk-job checkpoints & throttled queues) | [redis.md](../../.ai/database/redis.md) |
| **Edge / Identity Gate** | Corporate OIDC/SAML SSO, WebAuthn/FIDO2 hardware MFA, Zero-Trust proxy / mTLS, IaC IP allow-list | [authentication.md](../../.ai/security/authentication.md), [headers.md](../../.ai/security/headers.md) |
| **Containers & CI** | Hardened non-root Docker images, GitHub Actions CI, network-gate & DLP test suites | [docker/README.md](../../docker/README.md), [workflows/README.md](../../.github/workflows/README.md) |

---

## 4. Quickstart Commands

```text
1. Copy starter pack docs into docs/project-template/ (and README.md + .env.example to repo root).
2. Create local env file from .env.example and replace every CHANGE_ME / YOUR_* placeholder.
3. Install dependencies:            pnpm install
4. Start local PostgreSQL & Redis:  docker compose -f docker-compose.postgres.yml -f docker-compose.redis.yml up -d
5. Apply DB migrations & seeds:     pnpm db:migrate && pnpm db:seed
6. Run quality gates:               pnpm lint && pnpm typecheck && pnpm test && pnpm build
7. Sync AI instruction adapters:    scripts/sync-ai-config.ps1 (or .sh) from developer-os
```

---

## 5. Environment Configuration Note

Copy [./.env.example](./.env.example) to `.env` for local development only (loopback allow-list for local testing). **Never commit real `.env` files, corporate IP allow-list production CIDRs, mTLS private keys, workforce SSO secrets, impersonation signing keys, or SIEM ingest tokens.** Manage production secrets exclusively via a secret manager and IaC per [env-config-standards.md](../../.ai/standards/env-config-standards.md) and [secrets.md](../../.ai/security/secrets.md).

---

## 6. Pack Contents & Cross-References

| Artifact | Purpose |
|---|---|
| [./blueprint.md](./blueprint.md) | Folder tree, control-plane architecture, approval/impersonation/bulk state machines, failure modes, naming, Git/branch strategy, init workflow, AI context template |
| [./checklists.md](./checklists.md) | Operational dependency, security, performance, testing, deployment, docs, and DoD checklists |
| [./template.manifest.json](./template.manifest.json) | Machine-readable pack manifest (stack, env keys, standards/module refs, CI/Docker refs, skill tags) |
| [./.env.example](./.env.example) | Placeholder-only environment variable template tailored to isolated ops plane controls |

### Related Governance, Security, Testing & Deployment Docs

- **Security & Access Control:** [authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md) · [authentication.md](../../.ai/security/authentication.md) · [sessions.md](../../.ai/security/sessions.md) · [csrf.md](../../.ai/security/csrf.md) · [headers.md](../../.ai/security/headers.md) · [security-audit.md](../../checklists/security-audit.md)
- **Auditing & UI:** [auditing.md](../../.ai/database/auditing.md) · [data-tables-grids.md](../../.ai/ui-ux/data-tables-grids.md) · [ux-states.md](../../.ai/ui-ux/ux-states.md)
- **Testing & Deployment:** [testing-standards.md](../../.ai/standards/testing-standards.md) · [deployment-standards.md](../../.ai/standards/deployment-standards.md) · [owasp-asvs.md](../../checklists/owasp-asvs.md) · [disaster-recovery.md](../../checklists/disaster-recovery.md) · [production-launch.md](../../checklists/production-launch.md)
- **External AI Skills Registry:** [registry.json](../../.ai/skills/registry.json) · [routing-matrix.md](../../.ai/skills/routing-matrix.md)
