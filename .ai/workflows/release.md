# Workflow: Production Release

> **Purpose:** Repeatable, auditable, zero-downtime release process from freeze to verified production stability with objective rollback triggers.  
> **Owner:** [../agents/devops.md](../agents/devops.md) + Release Manager | **Related:** [../devops/rollback-strategy.md](../devops/rollback-strategy.md).

---

## Entry Criteria

- [ ] Target commit SHA on `main` has passed full CI (lint, format, typecheck, unit, integration, contract, E2E, security SAST/SCA/`gitleaks`, build).
- [ ] Release notes / `CHANGELOG.md` updated with user-visible changes, breaking-change notices, and linked PRs.
- [ ] Pending DB migrations audited per [db-migration.md](./db-migration.md) (Expand-Contract safe with N-1 code compatibility).
- [ ] Verified fresh DB backup / PITR snapshot confirmed for releases containing schema/data transforms.
- [ ] On-call engineer acknowledged and rollback window/freeze respected (avoid blind Friday-night non-urgent releases).

---

## Release Sequence

```mermaid
flowchart LR
  Build["Immutable Build (SHA tag + SBOM)"] --> Stage["Deploy Staging + Smoke + k6"]
  Stage --> Gate{"Go / No-Go Gate"}
  Gate --> Mig["Expand DB Migration"]
  Mig --> Canary["Canary 5% -> 25% -> 100%"]
  Canary --> Watch["30m SLO Bake & Smoke"]
  Watch --> Close["Tag Release & Announce"]
```

### Phase 1 — Artifact & Staging Gate
1. Build once, generate SBOM, scan container image (Trivy), sign/tag artifact by exact commit SHA (never rebuild per env).
2. Deploy identical artifact to staging; run smoke E2E, OpenAPI contract check, and k6 smoke test (if hot path changed).
3. **Go / No-Go Gate:** Check staging error rate, latency, logs (zero unexpected exceptions), active alerts, and third-party status pages.

### Phase 2 — Pre-Deploy Expand Migration
1. Confirm app N-1 remains compatible with expanded schema.
2. Execute Expand migration with `lock_timeout` and `statement_timeout` active; verify migration status and monitor DB locks/replication lag.

### Phase 3 — Progressive Production Rollout
1. Roll out canary (`5%` traffic or single instance) → wait 5–10 min → ramp `25%` → `100%`.
2. **Immediate Automated/Manual Rollback Triggers:**
   - `5xx` error rate > `0.5%` (or 2x baseline) for 5 consecutive minutes.
   - p95/p99 latency regression > `50%` over baseline or exceeding SLO.
   - Auth failure spike, payment/webhook failure spike, crash-looping pods, or DB pool exhaustion.
3. Rollback procedure: shift traffic / redeploy previous known-good SHA tag (keep expanded DB columns intact — never rush destructive down migrations under fire).

### Phase 4 — Post-Deploy Verification & Closeout
1. Execute read-only synthetic smoke checks (health endpoint, login, critical read, metrics ingestion).
2. Monitor dashboards for 30 min (RED metrics, queue depth, dead-letter queue, client JS error rate).
3. Create signed SemVer git tag (`vX.Y.Z`), publish release notes, and schedule delayed Contract migration (Phase 4) if applicable.

---

## Verification Commands

```bash
# Pre-release check example (adapt to repo CI)
pnpm run validate
pnpm run secrets:scan
curl --fail --silent --show-error https://staging.example.com/healthz
curl --fail --silent --show-error https://api.example.com/readyz
```

---

## Exit Criteria

- [ ] 100% production traffic healthy on target SHA for >= 30 min with zero triggered alerts.
- [ ] Release tag and changelog published.
- [ ] Feature flags documented with owner and cleanup date.
- [ ] Any anomalies or delayed contract migrations tracked as follow-up tickets.
