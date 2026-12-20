# Disaster Recovery & Business Continuity Checklist

Execute before launching any **Tier 0 / Tier 1** production service and re-verify in **quarterly automated restore drills**.

---

## Recovery Targets & Architecture `[BLOCKER]`

- [ ] Explicit **RPO** (max acceptable data loss, e.g., `<= 5 min` via WAL archiving/PITR) and **RTO** (max acceptable downtime, e.g., `<= 30 min`) documented and approved by leadership.
- [ ] Primary database configured with multi-AZ failover and continuous encrypted WAL/binlog archiving (PITR).
- [ ] Backups stored encrypted in a **separate cloud account/region** with immutable retention / object lock (protects against ransomware and accidental/malicious deletion).
- [ ] Infrastructure-as-Code (Terraform/OpenTofu/Helm/Docker Compose) can recreate compute, networking, queues, DNS, and DBs cleanly from scratch without tribal clicks.

## Secret, Key & Dependency Continuity `[BLOCKER]`

- [ ] Break-glass KMS/vault recovery process documented and tested (without storing plaintext keys in git/chat/email).
- [ ] Multi-admin access configured for DNS, cloud root (hardware MFA!), GitHub org, PSP, and IdP (zero single-person bus factor).
- [ ] Offline/escrowed inventory lists all Tier 0 external vendors, account owners, support tiers, and failover paths.

## Quarterly Restore Drill Protocol `[BLOCKER]`

- [ ] Spin up an isolated, non-production recovery environment (never overwrite prod during drill; block outbound emails/webhooks/PSP calls!).
- [ ] Restore latest PITR snapshot to a specific past timestamp inside target **RTO**.
- [ ] Run integrity checks:
  - [ ] Row counts and migration version match expected state.
  - [ ] Double-entry ledger balance invariant check (`SUM(debits) = SUM(credits)`) returns **zero** unbalanced entries.
  - [ ] RLS isolation verified active on restored DB.
  - [ ] App boots cleanly against restored DB and passes read/auth smoke test.
- [ ] Record actual measured **RPO** and **RTO** vs target; create tickets for any gap or manual step exceeding budget.
- [ ] Tear down isolated recovery environment and verify no residual PII/snapshots left unencrypted.

## Incident Comms & Runbooks `[HIGH]`

- [ ] Crisis playbook covers SEV-1 declaration, Incident Commander, legal/regulatory breach notification clocks (e.g., GDPR 72-hour window), and customer status-page updates.
- [ ] Every Tier 0/1 alert links to an up-to-date [Runbook](../docs/templates/runbook.md) verified within the last 6 months.
- [ ] Secondary out-of-band communication channel documented in case primary chat/email/IdP is impacted.
