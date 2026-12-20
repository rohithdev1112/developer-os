# Admin CRM (Internal Back-Office Operations) Domain Stack Standard

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [README.md](../../.ai/standards/README.md).  
> **Companion Specs:** [saas-multi-tenant.md](../../.ai/domains/saas-multi-tenant.md) · [authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md) · [auditing.md](../../.ai/database/auditing.md) · [security-audit.md](../../checklists/security-audit.md)  
> **Scope:** **Internal staff-only back-office operations CRM** governing super-admin RBAC, IP allow-listing & network gating, break-glass customer impersonation audit, maker-checker approvals, safe bulk operations, hardened CSV/data export security, SLA escalation queues, and operational platform dashboards. **Strictly distinct from customer-facing revenue [crm.md](./crm.md).**

---

## 1. Folder Structure

```text
admin-crm/src/
├── bootstrap/                  # Isolated admin control-plane runtime (separate deploy from tenant app)
├── config/                     # IP allow-list CIDRs, VPN/mTLS config, approval thresholds, DLP rules
├── shared/
│   ├── kernel/                 # OperatorId, TicketRef, ApprovalId, DualActorContext
│   ├── network-gate/           # IP allow-list, VPN/Zero-Trust assertion, mTLS verifier
│   ├── step-up/                # Short-lived hardware-key / WebAuthn MFA re-verification guard
│   └── audit/                  # WORM append-only dual-actor audit log & SIEM forwarder
└── modules/
    ├── operator-auth/          # Workforce SSO (OIDC/SAML), phishing-resistant MFA, short sessions
    ├── super-rbac/             # Least-privilege internal roles, time-bound JIT elevation, SoD rules
    ├── impersonation/          # Break-glass ticket-gated session minting, TTL, hard-blocked actions
    ├── approvals/              # Maker-checker / dual-control workflow for high-risk mutations
    ├── tenant-directory/       # Cross-tenant lookup with masked PII defaults & reveal-on-reason
    ├── bulk-operations/        # Dry-run preview, bounded row caps, async checkpoint/rollback jobs
    ├── exports/                # Step-up gated CSV/XLSX jobs, watermarking, formula sanitization, TTL URLs
    ├── sla-queues/             # Support/ops escalation queues, priority routing, breach countdown timers
    └── ops-dashboards/         # Platform health, adoption cohorts, billing-risk & fraud triage views
```

- Deploy the Admin CRM as an **isolated control-plane origin/network boundary** separate from public customer-facing routes per [folder-structure.md](../../.ai/standards/folder-structure.md).
- Reuse tenant domain services strictly via explicit internal admin APIs carrying operator authorization context — never grant the browser direct DB credentials.

---

## 2. Naming Convention

| Artifact | Convention | Example Pattern |
|---|---|---|
| Internal operator roles | `ops_` / `admin_` explicit least-privilege tiers | `ops_viewer`, `support_agent`, `support_lead`, `billing_ops`, `security_admin`, `super_admin` |
| Dual-actor audit fields | Distinct actor + target + reason keys | `operator_id`, `impersonated_user_id`, `target_tenant_id`, `ticket_ref`, `justification` |
| Approval states | Explicit maker-checker enum | `draft`, `pending_second_approval`, `approved`, `rejected`, `expired`, `executed` |
| Bulk job statuses | Resumable checkpoint states | `previewed`, `queued`, `running`, `paused`, `completed`, `partially_failed`, `rolled_back` |
| Export artifact records | Expiring DLP-tracked object keys | `exp_<env>_<operator>_<uuid>.csv` (private bucket, auto-expire) |
| SLA breach tiers | Deterministic severity tags | `sev1_critical`, `sev2_high`, `sev3_normal`, `sev4_low` |
| Admin API routes | Dedicated internal prefix (never mixed into public API) | `/internal/v1/impersonation`, `/internal/v1/approvals/{id}/decide` |

- Defer general casing rules to [naming.md](../../.ai/standards/naming.md).

---

## 3. Architecture

- **Separate control plane & zero public exposure:** Host the Admin CRM on a dedicated internal subdomain/origin behind corporate VPN, Zero-Trust proxy (IAP/Access), or mTLS plus enforced IP allow-listing. Never co-locate super-admin endpoints inside unauthenticated or tenant-facing router trees.
- **No permanent god-mode (JIT + least privilege):** Split internal duties across narrow roles (`support_agent`, `billing_ops`, `trust_safety`, `security_admin`). Elevated `super_admin` rights `MUST` use time-bound Just-In-Time (JIT) activation with explicit ticket justification and automatic expiry.
- **Maker-checker / dual-control approvals:** Require independent second-person approval (`creator_id !== approver_id`) for high-blast-radius mutations: tenant suspension/deletion, bulk credits/refunds above threshold, manual ledger adjustments, mass plan overrides, SSO/security-setting resets, and large PII exports.
- **Masked-by-default directory & reveal-on-reason:** Mask sensitive PII (emails, phone numbers, tax IDs, bank hints) in cross-tenant list/search results by default. Unmasking a field `MUST` require an explicit click-to-reveal action capturing operator ID, target record, and ticket reference.
- **Dry-run-first bulk operations:** Every bulk mutation (plan migration, mass tagging, feature-flag toggle, bulk suspension, notification blast) `MUST` execute a read-only preview/dry-run showing exact affected count and sample diff, enforce hard row caps, require approval above threshold, run asynchronously with idempotent checkpoints, and store rollback snapshots where reversible.
- **SLA queues & operational triage:** Model support/escalation/risk queues with deterministic SLA clocks (first-response, resolution, pause-on-waiting-customer), automated escalation tiers prior to breach, ownership locking to avoid duplicate replies, and unified health/churn/payment-failure dashboards backed by read replicas.
- **Reference docs:** [authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md), [crm-erp-dashboard-ux.md](../../.ai/ui-ux/crm-erp-dashboard-ux.md), and [api-standards.md](../../.ai/standards/api-standards.md).

---

## 4. Security Rules

- **Workforce SSO + phishing-resistant MFA + short sessions:** Authenticate operators strictly via corporate IdP SSO with mandatory WebAuthn/FIDO2 hardware-key MFA, absolute session expiry (`<= 8 hr`), idle timeout (`<= 15–30 min`), and step-up MFA re-challenge prior to impersonation, exports, or approvals per [authentication.md](../../.ai/security/authentication.md) and [sessions.md](../../.ai/security/sessions.md).
- **IP allow-listing & device posture:** Enforce server/edge IP allow-listing (CIDR ranges managed via IaC/vault) and reject internal admin requests originating outside trusted corporate networks; log blocked attempts as security alerts.
- **Break-glass impersonation governance:**
  - Require authorized role, linked support `ticket_ref`, customer opt-in/policy check, explicit duration (`<= 30 min`), and step-up MFA.
  - Mint a distinct scoped token carrying both `sub` (target user) and `act` (impersonating operator).
  - Display a permanent, non-dismissible high-contrast banner during impersonation with a single-click Exit control.
  - Record **every** read and mutation performed under impersonation with dual-actor metadata.
  - Hard-block sensitive mutations during impersonation: changing password/MFA/SSO, creating API keys or webhooks, editing bank/payout details, deleting tenants, or exporting full workspace PII.
- **Hardened CSV / data export security (DLP):**
  - Require explicit export permission, mandatory ticket/business reason, and step-up MFA above row threshold.
  - Neutralize spreadsheet formula injection (prefix leading `=`, `+`, `-`, `@`, tab, or carriage return with a literal single quote).
  - Watermark exported files/metadata with operator ID, timestamp, and export ID; serve strictly via single-use or short-lived signed URLs from private auto-expiring storage (`<= 15–60 min`) — never email raw CSV attachments.
  - Alert security owners automatically on anomalous export volume or off-hours spikes.
- **CSRF, headers & strict CSP:** Enforce `SameSite=Strict` cookies, anti-CSRF tokens, `X-Frame-Options: DENY`, `X-Robots-Tag: noindex, nofollow`, and strict CSP per [csrf.md](../../.ai/security/csrf.md) and [headers.md](../../.ai/security/headers.md).
- **Immutable WORM audit & SIEM streaming:** Write all operator logins, role elevations, PII reveals, impersonation actions, approvals, bulk jobs, and exports to an append-only audit store with `UPDATE`/`DELETE` revoked and stream copies externally to SIEM per [logging.md](../../.ai/security/logging.md) and [auditing.md](../../.ai/database/auditing.md).
- **Compliance baseline:** Enforce [owasp-top10.md](../../.ai/security/owasp-top10.md), [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md), and [owasp-asvs.md](../../.ai/security/owasp-asvs.md).

---

## 5. Performance Rules

- **Replica-backed operational dashboards:** Query cross-tenant adoption metrics, MRR-at-risk, fraud signals, and SLA aging dashboards against read replicas or pre-aggregated rollups so operator analytics never contend with live customer transactions per [query-optimization.md](../../.ai/database/query-optimization.md).
- **Bounded cross-tenant search:** Require minimum query length, indexed lookup fields (tenant ID, slug, normalized email, invoice number), strict result caps, and server-side pagination — never allow unbounded `SELECT *` sweeps across all tenants.
- **Chunked async bulk workers:** Execute bulk mutations in throttled batches with per-tenant pacing, progress telemetry, cancellation controls, and retry/dead-letter queues so a 50,000-row admin operation never starves customer workloads.
- **Virtualized SLA & directory tables:** Render high-volume queues and audit logs using virtualized grids and cursor pagination per [data-tables-grids.md](../../.ai/ui-ux/data-tables-grids.md).
- **Export streaming:** Stream authorized CSV/XLSX exports directly from read replicas to private object storage inside workers — never buffer full datasets in API server memory.

---

## 6. Testing Rules

- **Network-gate & auth tests:** Verify requests from non-allow-listed IPs, missing MFA claims, expired idle sessions, or non-internal origins fail closed (`403`/`401`).
- **Super-RBAC & maker-checker tests:** Verify `ops_viewer` cannot mutate, JIT elevation expires automatically, and the requester of a high-risk approval receives `403` when attempting self-approval.
- **Impersonation boundary tests:** Verify missing `ticket_ref` fails, token expires at TTL, dual-actor logs capture both IDs on every read/write, and every hard-blocked mutation (password/MFA/API key/billing/delete) returns `403` during impersonation.
- **Bulk operation safety tests:** Test dry-run count accuracy, row-cap enforcement, partial failure checkpointing/retry, cancellation mid-run, and rollback snapshot restoration.
- **CSV export DLP tests:** Verify step-up MFA trigger above threshold, formula-injection neutralization, watermarking metadata, signed URL expiry, and mandatory audit record creation.
- **SLA queue tests:** Verify timer calculation across business-hour/pause states, breach escalation triggers, and optimistic lock conflict handling when two agents claim the same ticket.
- **General standard:** Inherit testing gates from [testing-standards.md](../../.ai/standards/testing-standards.md).

---

## 7. Code Review Checklist

- [ ] Admin endpoints live on the isolated internal control-plane origin behind IP allow-list / VPN / mTLS.
- [ ] Every mutation enforces specific narrow internal permission + step-up MFA where high-risk.
- [ ] Destructive/financial/mass mutations enforce maker-checker dual approval (`creator_id !== approver_id`).
- [ ] Cross-tenant directory views mask PII by default and audit explicit reveal actions with ticket ref.
- [ ] Impersonation enforces ticket ref, `<= 30 min` TTL, un-dismissible banner, dual-actor logs, and blocked sensitive ops.
- [ ] Bulk operations mandate dry-run preview, hard row caps, async chunked execution, and cancellation/rollback support.
- [ ] CSV/XLSX exports require justification + step-up MFA, neutralize formulas, watermark outputs, and use short-lived private signed URLs.
- [ ] SLA queues handle pause/resume clocks, breach alerts, and concurrent claim conflicts cleanly.
- [ ] All operator actions stream to append-only audit logs with secrets/PII redacted from general application logs.
- [ ] Admin UI handles loading, empty, error, confirmation, and success states clearly per [ux-states.md](../../.ai/ui-ux/ux-states.md).

---

## 8. Common Mistakes

| Mistake | Blast Radius / Compliance Risk | Required Remediation |
|---|---|---|
| Mounting `/admin` on the public customer web app | Exposed high-value attack surface to internet scanners | Isolate origin behind VPN/Zero-Trust/mTLS + IP allow-list |
| Granting all engineers permanent `super_admin` access | Insider risk, accidental outages, SOC 2/ISO failure | Split narrow roles + time-bound JIT elevation |
| Silent, un-logged "login as user" button | Undetected account snooping and breach liability | Ticket-gated, 30m TTL, banner, dual-actor log, blocked ops |
| Single-click unpreviewed bulk updates/deletes | Accidental mass suspension or corrupted tenant data | Mandatory dry-run diff, row cap, maker-checker, async batches |
| Direct synchronous CSV downloads emailed or unwatermarked | Silent exfiltration of entire customer PII database | Step-up MFA, reason, watermark, formula escape, expiring URL |
| Displaying raw customer PII across every ops screen | Unnecessary exposure and insider scraping risk | Mask by default with audited reveal-on-reason |
| Allowing admin analytics queries on Primary DB | Operator dashboard kills live customer latency | Route dashboards and exports to read replicas/rollups |
| Treating internal Admin CRM identical to sales `crm.md` | Missing maker-checker, IP gates, DLP, and impersonation | Enforce this dedicated back-office control-plane standard |

---

## 9. AI Instructions

- **Read first:** Load this file, [saas-multi-tenant.md](../../.ai/domains/saas-multi-tenant.md), [authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md), and [security-audit.md](../../checklists/security-audit.md) before touching internal back-office code.
- **Keep strictly distinct from `crm.md`:** Never blur internal super-admin tooling with customer-facing pipelines/deals in [crm.md](./crm.md). Every internal cross-tenant screen carries elevated blast radius.
- **Fail closed on privilege:** Never bypass IP allow-listing, MFA/step-up checks, maker-checker dual control, impersonation action blocks, dry-run previews, or export DLP controls even for quick internal scripts.
- **Ask when governance is undefined:** Do NOT invent IP CIDR ranges, approval dollar/row thresholds, SLA targets, export retention windows, or JIT durations — confirm with security/ops owners.
- **Verify empirically:** Always include tests for denied network/role access, self-approval rejection, impersonation blocks, formula neutralization, and dual-actor audit emission.

---

## 10. Production Checklist

- [ ] Admin CRM deployed on isolated origin behind VPN/Zero-Trust/mTLS with IaC-managed IP allow-list verified.
- [ ] Workforce SSO + hardware-key MFA enforced; zero local password bypasses enabled in production.
- [ ] Narrow internal RBAC matrix, JIT elevation expiry, and maker-checker approval policies signed off by security owner.
- [ ] Impersonation kill-switch tested, 30-min TTL verified, blocked-mutation suite passing, and customer banner confirmed.
- [ ] Bulk-operation row caps, dry-run diff previews, async worker throttling, and rollback runbooks tested.
- [ ] Export DLP pipeline (step-up MFA, reason capture, formula escape, watermarking, expiring signed URLs, anomaly alerts) verified.
- [ ] SLA queue clocks, escalation alerts, and concurrent-claim locking verified against ops team targets.
- [ ] Append-only WORM audit storage verified non-modifiable and streaming live to external SIEM with alert rules.
- [ ] Completed [security-audit.md](../../checklists/security-audit.md), [owasp-asvs.md](../../checklists/owasp-asvs.md), [disaster-recovery.md](../../checklists/disaster-recovery.md), and [production-launch.md](../../checklists/production-launch.md).
