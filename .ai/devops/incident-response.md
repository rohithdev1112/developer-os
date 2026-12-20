# Incident Response & Blameless Postmortems

> **Scope:** Severity taxonomy, Incident Command System (ICS) roles, operational lifecycle, communications templates, security incident escalation, and postmortem tracking.

---

## 1. Severity Classification Matrix

| Severity | Customer / Business Impact | Ack SLA | Status Update Cadence | Postmortem |
|---|---|---|---|---|
| **SEV1 (Critical)** | Full outage, active data loss/corruption, payment failure, confirmed security breach / cross-tenant leak | `< 5 min` (24/7 page) | Every `15–20 min` | Mandatory (48h) |
| **SEV2 (High)** | Major degradation (> 10% traffic impacted), core workflow broken without workaround, fast burn-rate alert | `< 15 min` (24/7 page) | Every `30 min` | Mandatory (5 business days) |
| **SEV3 (Medium)** | Partial non-critical defect, minor cohort impacted, workaround available, slow burn alert | Next business day | Daily / milestone | Optional (encouraged for repeats) |
| **SEV4 (Low)** | Cosmetic/minor issue, no SLO impact | Normal triage | Async ticket | Not required |

When unsure between two severities, **declare the higher severity**—downgrading cleanly is far safer than under-escalating an escalating outage.

---

## 2. Incident Command System (ICS) Roles

For any **SEV1/SEV2**, assign explicit roles immediately in the incident channel (one person may hold two roles briefly on small teams, but never leave **IC** unassigned):

- **Incident Commander (IC):** Coordinates response, enforces severity/scope, authorizes rollback/mitigation decisions, tracks hypotheses, assigns owners. Does **not** get buried executing SSH commands personally.
- **Operations / Tech Lead:** Drives live investigation, executes approved mitigations (rollback, failover, traffic shedding, feature flag flip).
- **Communications Lead:** Updates internal stakeholders, executives, support, and public status page on strict cadence—shields engineers from "is it fixed yet?" interruptions.
- **Scribe:** Records UTC timestamps, key findings, commands/changes executed, hypotheses ruled out, and follow-up links in the incident doc.

---

## 3. Incident Lifecycle

```text
Detect ──► Triage & Declare ──► Contain / Mitigate ──► Verify & Resolve ──► Postmortem & Track Actions
```

### Containment-First Principle
1. **Stop the bleeding immediately:** Roll back recent deploy, flip kill switch, scale replicas, shed non-critical traffic, isolate compromised host/token.
2. **Do not perform live forensics or speculative code patches** while customer traffic is failing unless rollback is impossible.
3. Keep the incident channel calm, focused, and written (searchable timeline). Move noisy deep-dives into threads or dedicated voice bridge with scribe summarizing conclusions back to the main channel.

---

## 4. Stakeholder Communications Template

```text
[SEV1 | INVESTIGATING] Billing API Elevated Errors (2026-12-20 07:10 UTC)
Impact: ~35% of invoice payment requests returning HTTP 502. Read endpoints unaffected.
Cause: Under investigation; correlates with release v2.14.0 deployed at 06:58 UTC.
Current Action: Rolling back API fleet to v2.13.9; ETA 5 minutes.
Owner (IC): @name | Channel: #inc-20261220-billing-502
Next Update: 07:25 UTC (or sooner upon state change).
```

Always report facts, impact scope, current action, and next update time—never speculate prematurely about blame or root cause externally.

---

## 5. Security Incident Escalation Bridge

Trigger **Security Incident Protocol** immediately if indicators suggest unauthorized access, credential/secret leak, ransomware, SQLi/RCE, or cross-tenant data exposure:
- Restrict incident channel membership (`need-to-know`) and notify Security Lead + Legal/DPO immediately.
- **Preserve evidence first** (do **not** wipe compromised VMs/containers—snapshot disks, capture volatile memory/network logs, export immutable audit trails to isolated storage).
- Revoke compromised credentials/sessions/API keys; rotate affected signing secrets.
- Start the **regulatory notification clock** (e.g., GDPR 72-hour supervisory authority assessment, contractual breach notice windows) with Legal—engineers must **not** communicate breach conclusions directly to external customers without Legal approval.

---

## 6. Blameless Postmortem Standard

Systems fail because of missing guardrails, ambiguous runbooks, brittle coupling, or latent defects—never "human error."

Required sections:
1. **Executive Summary:** Duration, severity, customer impact, error budget consumed, trigger.
2. **Detection & Response Timing:** TTD (time to detect), TTA (time to ack), TTM (time to mitigate), TTR (time to resolve).
3. **UTC Timeline:** Exact chronological sequence of alerts, deploys, actions, and recovery.
4. **Contributing Factors:** Technical and process causes (not a single scapegoat).
5. **What Went Well / Where We Got Lucky / Where We Struggled:** Honest operational reflection.
6. **SMART Action Items:** Specific, measurable, owned, and dated remediation tasks split into *Prevent*, *Detect Earlier*, and *Mitigate Faster*. Track to completion inside normal sprint planning—postmortems without closed action items guarantee repeat outages.
