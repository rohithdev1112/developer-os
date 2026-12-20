# Client Delivery Checklist

> **Type:** External Client Acceptance, Compliance & Sign-Off Verification  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [release-gates.md](./release-gates.md) · [production-readiness-checklist.md](./production-readiness-checklist.md)  
> **Companions:** [handover-checklist.md](./handover-checklist.md) · [documentation-gates.md](./documentation-gates.md) · [security-gates.md](./security-gates.md) · [accessibility-gates.md](./accessibility-gates.md)

---

## 1. Scope & Acceptance Verification `[BLOCKER]`

- [ ] Every contracted deliverable mapped against signed SOW / PRD acceptance criteria with pass evidence.
- [ ] Out-of-scope change requests logged, priced, approved, or formally deferred in writing.
- [ ] Client UAT executed in staging parity environment covering all primary user journeys and roles.
- [ ] Zero unresolved `S1` or `S2` defects; any agreed `S3`/`S4` items listed in Known Issues schedule with remediation dates.
- [ ] All sample/seed/demo/test accounts and placeholder copy removed from production.

## 2. Quality, Security & Performance Sign-Off `[BLOCKER]`

- [ ] [engineering-quality-gates.md](./engineering-quality-gates.md), [security-gates.md](./security-gates.md), [performance-gates.md](./performance-gates.md), and [accessibility-gates.md](./accessibility-gates.md) all carry `PASS` disposition.
- [ ] Final dependency audit and secret scan clean with reports archived for client delivery pack.
- [ ] SSL/TLS certificates, custom domains, DNS records, email SPF/DKIM/DMARC, and webhook endpoints verified live.
- [ ] Payment, SMS, email, analytics, and third-party APIs switched to client-owned production accounts and tested.
- [ ] Backup/restore verification completed and RPO/RTO SLA documented per contract.
- [ ] Data privacy, cookie consent, legal notices, and regulatory checks (GDPR / PCI / CRM-ERP audit) verified where in scope.

## 3. Code, Assets & IP Ownership `[BLOCKER]`

- [ ] Final tagged release (`vX.Y.Z`) pushed to client-owned repository with clean commit history and verified build from scratch.
- [ ] Zero vendor/developer personal accounts, API keys, OAuth apps, or billing cards left attached to client infrastructure.
- [ ] All source code, design tokens/Figma files, 3D assets, licensed fonts/media, and OSS license inventory delivered.
- [ ] Third-party SaaS/cloud ownership transferred with MFA enabled on client admin accounts.
- [ ] Secrets delivered exclusively via encrypted secret manager / one-time vault link (never plain email/chat).

## 4. Client Documentation & Enablement `[HIGH]`

- [ ] User guide / admin manual delivered covering roles, workflows, billing/reporting, and common troubleshooting.
- [ ] Technical handover bundle assembled per [handover-checklist.md](./handover-checklist.md).
- [ ] Release notes published using [release-notes.md](../../docs/templates/release-notes.md).
- [ ] Live walkthrough / training session completed and recorded for client admins & engineering contacts.
- [ ] Monitoring, uptime status page, and cost budget alerts shared with client owner.

## 5. Warranty, Support & Commercial Closure `[STANDARD]`

- [ ] Post-delivery warranty / hypercare window dates, response SLAs, and escalation contacts documented (aligned with [bug-severity-matrix.md](./bug-severity-matrix.md)).
- [ ] Ongoing maintenance / SLA retainer proposal delivered (referencing [maintenance-checklist.md](./maintenance-checklist.md)).
- [ ] Formal written Client Acceptance Certificate signed prior to final milestone invoice / agency access revocation.

---

## 6. Delivery Package Sign-Off

| Artifact | Delivered? | Verified By (Client) | Location / Ref |
|---|---|---|---|
| Production App & Tagged Release (`vX.Y.Z`) | `☐` | — | — |
| Security / Perf / A11y Gate Evidence Pack | `☐` | — | — |
| Repo / Cloud / Domain / Third-Party Ownership | `☐` | — | — |
| Architecture, API, Runbook & User Docs | `☐` | — | — |
| Secrets Transfer & Admin Access Audit | `☐` | — | — |
| Warranty SLA & Escalation Schedule | `☐` | — | — |
| **Formal Acceptance Sign-Off** | `☐` | — | Date (UTC): — |
