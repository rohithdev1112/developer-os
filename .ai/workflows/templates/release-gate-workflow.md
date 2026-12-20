# Release Gate Workflow Template

> Reusable release promotion playbook enforcing OWASP, migration safety, observability, and rollback readiness.

## Gate 1 — Pre-Freeze
- [ ] All PRs merged with green CI, security scan, and required approvals.
- [ ] OpenAPI/API contract compatibility verified (no unversioned breaking changes).
- [ ] Expand-contract DB migrations tested forward and verified non-destructive.

## Gate 2 — Build & Provenance
- [ ] Immutable versioned artifact built once from tagged commit.
- [ ] SCA / container vulnerability scan and secret scan clean (0 critical/high unmitigated).
- [ ] Release notes and `CHANGELOG.md` updated.

## Gate 3 — Staging Verification
- [ ] Smoke tests, critical E2E paths, and auth/tenant negative checks pass.
- [ ] Rollback procedure and feature-flag kill switches verified.

## Gate 4 — Production Rollout
- [ ] Deploy during approved window with canary/phased rollout where supported.
- [ ] Monitor error rate, p95/p99 latency, DB locks/pool saturation, and queue depth for `<WINDOW>`.
- [ ] Trigger rollback immediately if any SLO burn-rate threshold breaches.

## Gate 5 — Post-Release
- [ ] Confirm synthetic checks green and announce completion.
- [ ] Schedule contract-phase cleanup migration if expand-phase shipped.
