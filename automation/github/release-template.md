## Highlights

<!-- Summarize the primary user-facing capabilities, fixes, or operational improvements in 2-5 concise bullets. -->

- **Version:** `vX.Y.Z`
- **Release Date:** `YYYY-MM-DD`
- **Commit Range:** `vPREV...vX.Y.Z`

---

## Breaking Changes

<!-- List every backward-incompatible API, schema, CLI, env var, or contract change. Write "None." if non-breaking. -->

- None.

---

## Security

<!-- Document CVEs patched, dependency upgrades, OWASP controls added, or advisories referenced. -->

- Security advisories resolved: `None / GHSA-xxxx-xxxx-xxxx`
- Dependency audit status: `Pass / Waived (ticket)`
- Secret scan & SAST status: `Pass`

---

## Migrations

<!-- Document database, queue, cache, or configuration migrations. Specify expand-contract phase and expected duration. -->

| Migration ID | Scope | Strategy | Backfill Required | Estimated Runtime |
|---|---|---|---|---|
| `N/A` | — | Expand / Contract | No | — |

---

## Upgrade Steps

<!-- Provide exact, copy-pasteable steps required by operators or downstream consumers. -->

1. Review breaking changes and migration notes above.
2. Back up database/state and verify restore integrity before upgrading.
3. Update environment variables / configuration secrets if introduced.
4. Deploy application artifacts and run pending migrations.
5. Execute smoke checks and confirm telemetry baselines.

---

## Verification

<!-- Confirm empirical checks executed against this release commit/artifact. -->

- [ ] Lint, format, and strict typecheck passed
- [ ] Unit, integration, and contract tests passed
- [ ] Build & container/artifact signing passed
- [ ] Build provenance attestation verified (`gh attestation verify`)
- [ ] Staging soak & smoke tests passed
- [ ] Backup restore rehearsal completed (if migrations present)

---

## Rollback

<!-- Define concrete rollback triggers, steps, and RTO. Do NOT use irreversible schema drops in the same release. -->

- **Rollback Trigger:** Error rate > X%, P95 latency > X ms, failed health checks, or data integrity alert.
- **Application Rollback:** Redeploy previous stable tag `vPREV` / container digest `sha256:...`.
- **Database Rollback:** Confirm forward-only expand-contract compatibility (or execute tested down migration prior to destructive phase).
- **Estimated RTO:** `< 15 minutes`

---

## Checksums

<!-- Replace with actual SHA-256 digests generated during the release build. -->

```text
<sha256-digest>  <artifact-name>.tar.gz
<sha256-digest>  <artifact-name>.sbom.spdx.json
```
