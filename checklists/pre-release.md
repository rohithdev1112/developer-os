# Pre-Release Checklist

Run before tagging `vX.Y.Z` and promoting the release candidate image digest to production.

---

## Artifact & Supply Chain `[BLOCKER]`

- [ ] CI green on exact target commit SHA on `main` (no bypassed checks, no unmerged hotfix drift).
- [ ] Single immutable container/build artifact tagged with commit SHA & digest (`@sha256:...`); same digest promoted from staging to prod.
- [ ] Secret scan (`gitleaks`), dependency audit (`pnpm audit` / `composer audit`), SAST (CodeQL), and container scan (Trivy) show zero unresolved Critical/High issues with available fixes.
- [ ] Signing keys/certificates valid and non-expiring within 30 days (mobile, TLS, JWT keys, webhook secrets).

## Database & Configuration `[BLOCKER]`

- [ ] Migrations are backward-compatible (**expand** phase) with the currently running production version.
- [ ] Migrations tested on production-sized staging clone with lock times measured and acceptable.
- [ ] Verified recent backup / PITR snapshot available before running migrations.
- [ ] New/changed environment variables provisioned in production secret manager across **all** API, worker, and scheduler roles.

## Verification & Staging QA `[HIGH]`

- [ ] Staging smoke & critical E2E journeys passed (login/MFA, tenant switch, core CRUD, payment/webhook sandbox, logout).
- [ ] Performance sanity check passed (no N+1 regressions, unexpected bundle bloat, or memory climbs).
- [ ] Breaking API changes versioned properly with `Deprecation`/`Sunset` headers and partner notice sent.
- [ ] Feature flags configured (default OFF / targeted canary tenants verified).

## Rollback & Operations `[BLOCKER]`

- [ ] Previous production artifact digest recorded and verified rollback-ready (`< 5 min` revert).
- [ ] Rollback procedure explicitly covers app revert, feature flag kill-switch, and worker restart/drain.
- [ ] Dashboards, SLO burn-rate alerts, DLQ alert, and on-call engineer/IC confirmed active during rollout window.
- [ ] `CHANGELOG.md` and [Release Notes](../docs/templates/release-notes.md) drafted; support/CS notified of user-visible changes.
