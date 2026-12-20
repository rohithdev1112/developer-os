# Release Workflow & Change Management

Repeatable, low-risk release process spanning **SemVer**, automated artifact promotion, database migration sequencing, canary verification, feature flags, and instant rollback.

---

## 1. Release Lifecycle

```mermaid
flowchart LR
    merge["Merged to main (Green CI)"] --> build["Build Immutable Artifact + SBOM + Image Scan"]
    build --> staging["Deploy Staging + Run Migrations + Smoke/E2E"]
    staging --> gate{"Pre-Release Gate & Changelog OK?"}
    gate -- "No" --> fix["Fix Forward on main"]
    gate -- "Yes" --> tag["Tag vX.Y.Z + Canary Deploy (5% -> 25% -> 100%)"]
    tag --> monitor{"SLO Burn / Errors Nominal (15-30 min)?"}
    monitor -- "No" --> rb["Rollback App / Flip Feature Flag + Incident"]
    monitor -- "Yes" --> done["Publish Release Notes + Post-Release Check"]
```

---

## 2. Semantic Versioning (`vMAJOR.MINOR.PATCH`)

| Segment | Bump Trigger | Example |
|---|---|---|
| `MAJOR` | Breaking public API, removed contract, incompatible config/schema | Drop `/api/v1` endpoint, change event payload field type |
| `MINOR` | Backward-compatible feature, additive API field, new module | Add webhook event `invoice.overdue` |
| `PATCH` | Backward-compatible bug fix, security patch, perf fix | Fix currency rounding edge case on 3-decimal currencies |

> Build **once**, promote **the exact same immutable image digest (`@sha256:...`)** from staging to production. Never rebuild per environment.

---

## 3. Release Notes & Changelog Discipline

- Maintain [`CHANGELOG.md`](../CHANGELOG.md) following Keep a Changelog format (`Added`, `Changed`, `Deprecated`, `Removed`, `Fixed`, `Security`).
- Call out **breaking changes**, **required env vars**, **manual backfill steps**, and **minimum client app versions** explicitly.
- Use the [Release Notes Template](./templates/release-notes.md) for customer-facing release communications.

---

## 4. Staged Rollout & Feature Flags

- Decouple **deploy** (shipping code to servers) from **release** (exposing behavior to users) with server-side feature flags.
- Default canary progression for Tier 0/1 services:
  1. Internal / smoke tenant (`5 min` sanity check).
  2. `5%` traffic (`15 min` — compare error rate, p95 latency, saturation vs baseline).
  3. `25%` traffic (`15 min`).
  4. `100%` rollout.
- Clean up stale feature flags within `1–2` sprints after 100% rollout so dead branches never accumulate.

---

## 5. Rollback vs Roll-Forward Policy

- **App-only regression (no contract migration):** Roll back immediately to previous container digest (`< 5 min`). Do **not** debug live while bleeding SLO error budget.
- **Database schema changes:** Because migrations follow **expand → contract** ([Database Guide](./database-guide.md)), rolling back app code keeps working seamlessly against the expanded schema.
- **Data corruption / ledger posting bug:** Halt offending worker/flag immediately, assess blast radius, write an audited forward correction (reversing ledger entry—never delete history), and file a blameless [Postmortem](./templates/postmortem.md).

---

## 6. Related Checklists & Templates

- [Pre-Release Checklist](../checklists/pre-release.md)
- [Production Launch Checklist](../checklists/production-launch.md)
- [Release Notes Template](./templates/release-notes.md)
- [Migration Plan Template](./templates/migration-plan.md)
