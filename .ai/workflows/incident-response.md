# Workflow: Incident Response

> **Purpose:** Calm, structured response to production outages, security breaches, cross-tenant data leaks, and payment/data-integrity failures — prioritizing containment, communication, evidence preservation, and learning.  
> **Companion:** [../devops/incident-response.md](../devops/incident-response.md) | **Template:** [../templates/postmortem-ai.md](../templates/postmortem-ai.md).

---

## 1. Severity Classification & Response SLAs

| Severity | Definition | Ack SLA | Status Update Cadence |
|---|---|---|---|
| `SEV-1` | Full outage, active cross-tenant/PII breach, data loss/corruption, payment processing down | `<= 5 min` | Every `15–30 min` |
| `SEV-2` | Major feature degraded/unavailable, high error rate affecting many tenants, severe latency | `<= 15 min` | Every `30–60 min` |
| `SEV-3` | Partial/minor feature bug with workaround, isolated tenant issue | `<= 2 hours` | Daily / resolution |
| `SEV-4` | Cosmetic issue, non-urgent alert noise, internal tooling blip | Next business day | Ticket update |

---

## 2. Incident Roles (Assign Explicitly)

- **Incident Commander (IC):** Owns decisions, priorities, escalation, and cadence. Does **not** deep-dive logs alone.
- **Operations / Responder Lead:** Executes mitigations, rollbacks, flag toggles, queries, and infra changes.
- **Communications Lead:** Updates internal stakeholders, status page, and affected customers (approved, factual, non-speculative copy).
- **Scribe:** Captures UTC timeline of observations, hypotheses, commands run, and decisions in real time.

---

## 3. Phases & Decision Gates

### Phase 1 — Triage & Declare (0–10 min)
1. Confirm symptom, affected tenants/regions, start timestamp (UTC), and severity.
2. Open dedicated incident channel + ticket; assign IC and Scribe.
3. **Security Escalation Gate:** If unauthorized access, leaked secret, SQLi, or cross-tenant leak is suspected → page Security Lead immediately, **preserve forensic logs**, and prepare legal/compliance notification clock (e.g., GDPR 72h assessment).

### Phase 2 — Stabilize & Contain
1. Prioritize **stop the bleeding** over finding the perfect root fix:
   - Roll back last release / disable feature flag.
   - Block abusive IP/route at WAF/rate limiter.
   - Rotate compromised keys/certs and revoke active sessions/tokens (if security incident).
   - Pause broken queue/cron worker to halt corruption cascade.
2. **Never delete evidence** (logs, failed job payloads, suspicious DB rows) before snapshotting securely.

### Phase 3 — Diagnose & Remediate
1. Correlate metrics (RED/USE), recent deploys/migrations/config changes, dependency status pages, and `traceId` logs.
2. Form single falsifiable hypothesis at a time; avoid random concurrent production edits.
3. If a code patch is required, follow [hotfix.md](./hotfix.md).
4. For data corruption, halt writers, snapshot affected state, verify scope, and execute dry-runned idempotent reconciliation.

### Phase 4 — Verify Recovery & Close
1. Confirm SLOs (5xx rate, latency, queue lag, synthetic checks) remain green for **>= 30 min** (60 min for `SEV-1`).
2. Post final stakeholder resolution message (factual summary, duration, whether customer action is needed).
3. Stand down war room; keep alert watch active for 24 hours.

### Phase 5 — Blameless Postmortem (Within 48h for SEV-1/SEV-2)
1. Complete [postmortem-ai.md](../templates/postmortem-ai.md) covering timeline, contributing factors (systemic, not "human error"), what worked/failed in detection & response, and **owned, dated action items**.
2. Track preventative actions (alert tuning, regression test, guardrail, runbook) to completion.

---

## Exit Criteria

- [ ] Incident mitigated and SLOs stable >= 30–60 min.
- [ ] Forensic logs/snapshots preserved (for security/data incidents).
- [ ] Affected customers/stakeholders notified accurately.
- [ ] Postmortem written with owners and due dates on every corrective action.
