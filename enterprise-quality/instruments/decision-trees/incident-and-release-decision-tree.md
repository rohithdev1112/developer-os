# Incident & Release Decision Tree

> **Authority:** Inherits [../../../AGENTS.md](../../../AGENTS.md), [../../../.ai/devops/incident-response.md](../../../.ai/devops/incident-response.md), [../../../.ai/devops/rollback-strategy.md](../../../.ai/devops/rollback-strategy.md), [../../../.ai/workflows/hotfix.md](../../../.ai/workflows/hotfix.md), and [../../../.ai/standards/release-standards.md](../../../.ai/standards/release-standards.md).  
> **Default Principle:** Containment first. When torn between two severity levels, **declare the higher severity** and downgrade cleanly once scope is proven.

---

## 1. Incident & Release Flow

```mermaid
flowchart TD
    Alert["Production Signal / Release Defect"] --> Sec{"Indicators of breach, secret leak, auth bypass, RCE, SQLi, or cross-tenant exposure?"}

    Sec -- "Yes" --> SecProto["Trigger Security Incident Containment"]
    SecProto --> Sec1["Restrict channel (need-to-know) + page Security Lead & Legal/DPO"]
    Sec1 --> Sec2["Preserve forensic evidence BEFORE wiping/restarting"]
    Sec2 --> Sec3["Revoke compromised tokens/keys + rotate secrets + block exploit path"]
    Sec3 --> Sec4["Start regulatory notice clock (e.g., GDPR 72h) via Legal"]

    Sec -- "No" --> Sev{"Assess Customer / Data / Financial Impact"}
    Sev -- "Full outage, active data loss, payment failure" --> S1["SEV1: Page 24/7 (< 5m ack), IC + Comms + Scribe, 15-20m updates"]
    Sev -- "> 10% traffic degraded, core flow broken, fast burn" --> S2["SEV2: Page 24/7 (< 15m ack), IC assigned, 30m updates"]
    Sev -- "Minor cohort, workaround exists, slow burn" --> S3["SEV3: Next business day triage, daily/milestone update"]
    Sev -- "Cosmetic / zero SLO impact" --> S4["SEV4: Async backlog ticket"]

    S1 --> Mit{"Defect tied to recent deploy/flag?"}
    S2 --> Mit
    Mit -- "Yes + Flagged" --> FlagOff["Flip Feature Flag / Kill Switch Immediately"]
    Mit -- "Yes + Schema Reversible / App-Only" --> RB["Rollback to Last Known Good Artifact"]
    Mit -- "No / Irreversible Schema / Data Corruption" --> RF{"Can targeted safe patch deploy faster & safer than restore?"}
    RF -- "Yes" --> RollFwd["Roll-Forward via Expedited Hotfix"]
    RF -- "No" --> DR["Execute PITR / Backup Restore + Freeze Writes"]

    S3 --> Patch{"Blocks contractual SLA or revenue before next scheduled release?"}
    S4 --> NextRel["Schedule for Next Standard Release"]
    Patch -- "Yes" --> Hotfix["Expedited Hotfix (Targeted PR + Full Security/Smoke Gate)"]
    Patch -- "No" --> NextRel

    FlagOff --> Verify["Verify Recovery + Monitor Error Budget"]
    RB --> Verify
    RollFwd --> Verify
    DR --> Verify
    Hotfix --> Verify
    Verify --> PM["Blameless Postmortem (SEV1: 48h | SEV2: 5 business days)"]
```

---

## 2. Rollback vs Roll-Forward Criteria

| Factor | Rollback (Default) | Roll-Forward |
|---|---|---|
| Trigger condition | Recent deploy correlates with regression; rollback artifact known good | Rollback impossible or would worsen corruption (irreversible migration, external API break, active security hole in prior build) |
| Database state | App-only change or expand-phase additive migration | Contract migration already dropped/mutated column or corrupt records require repair script |
| Speed to mitigate | Typically `< 5–10 min` via immutable image/release switch | Requires code fix, CI gate, artifact build, canary verification |
| Risk profile | Low — returns to previously verified behavior | Medium/High — new unsoaked code under outage pressure |
| Feature flag alternative | Always prefer kill-switch flip (`< 1 min`) before full rollback | Not applicable if defect sits outside flag boundary |
| **Mandatory Gate** | Confirm backward compatibility of schema before switching traffic | Never skip minimal targeted regression test + peer review + smoke verification |
| **Reference** | [rollback-strategy.md](../../../.ai/devops/rollback-strategy.md) · [expand-contract.md](../../../.ai/database/expand-contract.md) | [zero-downtime-deploy.md](../../../.ai/devops/zero-downtime-deploy.md) · [disaster-recovery.md](../../../checklists/disaster-recovery.md) |

---

## 3. Hotfix vs Next Scheduled Release

| Criterion | Expedited Hotfix | Next Scheduled Release |
|---|---|---|
| Severity | All `SEV1`, unmitigated `SEV2`, active exploited vulnerability, revenue/billing halt, compliance breach | `SEV3` with acceptable workaround, `SEV4`, cosmetic defects, non-urgent perf polish |
| Branching & scope | Branch from production tag/main; minimal surgical fix only (zero bundled refactors) | Standard PR flow into integration branch |
| PR & CI gates | Use [hotfix.md](../../../automation/github/pull-request-templates/hotfix.md); full typecheck, lint, security scan, targeted regression test, smoke check | Full [test-matrix.yml](../../../automation/github/workflows/test-matrix.yml) + [pre-release.md](../../../checklists/pre-release.md) |
| Approval authority | IC + domain owner (plus Security Lead if auth/crypto/data boundary touched) | Standard CODEOWNERS per [../review-matrices/pr-risk-review-matrix.md](../review-matrices/pr-risk-review-matrix.md) |
| Back-port requirement | Mandatory merge/cherry-pick back to default branch immediately after prod verify | Not applicable |
| **Reference** | [workflows/hotfix.md](../../../.ai/workflows/hotfix.md) · [release-blocker.yml](../../../automation/github/issue-templates/release-blocker.yml) | [workflows/release.md](../../../.ai/workflows/release.md) · [versioning-standards.md](../../../.ai/standards/versioning-standards.md) |

---

## 4. SEV1–SEV4 Escalation Matrix

| Severity | Impact Threshold | Ack SLA | Update Cadence | Required ICS Roles | Postmortem SLA | Incident Record |
|---|---|---|---|---|---|---|
| **SEV1 (Critical)** | Full outage, active data loss/corruption, billing/payment failure, confirmed security breach / cross-tenant leak | `< 5 min` (24/7 page) | Every `15–20 min` | IC + Ops/Tech Lead + Comms Lead + Scribe (+ Security Lead / Legal if security) | Mandatory (`48h`) | [incident.yml](../../../automation/github/issue-templates/incident.yml) |
| **SEV2 (High)** | Major degradation (`> 10%` traffic impacted), core workflow broken without workaround, fast error-budget burn | `< 15 min` (24/7 page) | Every `30 min` | IC + Ops/Tech Lead + Comms Lead (Scribe recommended) | Mandatory (`5 business days`) | [incident.yml](../../../automation/github/issue-templates/incident.yml) |
| **SEV3 (Medium)** | Partial non-critical defect, small cohort impacted, workaround available, slow burn alert | Next business day | Daily / milestone | Owning engineer / squad lead | Optional (mandatory on repeats) | Standard bug issue |
| **SEV4 (Low)** | Cosmetic/minor defect, zero SLO/security/financial impact | Normal triage | Async ticket | Owning squad | Not required | Standard backlog issue |

---

## 5. Security Incident Containment Checklist

Trigger immediately on suspected unauthorized access, credential/secret leak, ransomware, SQLi/RCE/SSRF exploit, or cross-tenant data exposure:

- [ ] **Isolate channel:** Move to restricted `need-to-know` incident room; notify Security Lead and Legal/DPO.
- [ ] **Preserve evidence first:** Snapshot affected instances/disks, retain volatile logs and immutable audit trails in isolated storage **before** terminating or reimaging hosts.
- [ ] **Stop active access:** Revoke compromised sessions, API keys, OAuth tokens, IAM roles, and webhook signing secrets; rotate affected credentials and keys.
- [ ] **Contain exploit surface:** Block attacker IPs/routes via WAF/rate limiter, disable compromised feature flags/integrations, enforce emergency MFA reset if account takeover suspected.
- [ ] **Scope blast radius:** Determine exact tenants, records, time window, and exfiltration indicators using audit logs.
- [ ] **Regulatory & customer clock:** Route all external breach statements strictly through Legal/DPO (e.g., GDPR 72-hour supervisory notice, PCI/SOC2/contractual deadlines). Engineers must **not** issue external breach conclusions independently.
- [ ] **Recovery gate:** Re-deploy from clean verified immutable artifact only after root cause patch and secret rotation complete; validate no persistence mechanisms remain.

**References:** [incident-response.md](../../../.ai/workflows/incident-response.md) · [secrets.md](../../../.ai/security/secrets.md) · [logging.md](../../../.ai/security/logging.md) · [postmortem-ai.md](../../../.ai/templates/postmortem-ai.md) · [backup-verify.yml](../../../automation/github/workflows/backup-verify.yml)
