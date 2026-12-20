# Workflow: Emergency Hotfix

> **Purpose:** Safely patch active production `SEV-1`/`SEV-2` defects or exploited vulnerabilities under time pressure **without** dropping security, verification, or rollback guardrails.  
> **Companion:** [incident-response.md](./incident-response.md) | **Speed Rule:** Cut scope, **never** cut safety checks.

---

## Entry Criteria

- [ ] Confirmed production impact (`SEV-1` outage/data leak/revenue stoppage or `SEV-2` severe degradation) **and** rollback/feature-flag kill switch alone cannot resolve it (or is insufficient for a live vulnerability).
- [ ] Incident Commander (IC) approved hotfix scope.

---

## Phases & Decision Gates

### Phase 1 — Contain First (Minutes 0–10)
1. Prefer **instant mitigation** before writing code: toggle feature flag off, roll back last deploy, rate-limit offending IP/endpoint, revoke compromised secret/session, or pause broken queue consumer.
2. Only proceed to code hotfix if containment leaves unacceptable ongoing impact.

### Phase 2 — Minimal Branch & Fix
1. Branch cleanly from the **exact production tag** (`git checkout -b hotfix/inc-123-short-slug vX.Y.Z`) — never branch from dirty `main` carrying unreleased risky features.
2. Apply the **smallest possible root-cause patch** — zero refactors, zero formatting sweeps, zero unrelated dependency bumps.
3. Add a targeted regression test reproducing the exact production failure.

### Phase 3 — Expedited Review & CI Gate
1. Mandatory **at least one** senior reviewer (plus Security/DB owner if touching auth/tenant/billing/data).
2. Run **full required automated gates**: lint, typecheck, secret scan, targeted + affected tests, regression test, and production build.
   - **Never bypass** `gitleaks`, authz checks, or regression verification.
   - Only non-critical long-running visual/docs suites may be waived temporarily with IC approval and post-hotfix run ticket.

### Phase 4 — Deploy & Verify
1. Build immutable SHA-tagged artifact; deploy to staging for rapid smoke check (skip only if total prod outage requires immediate canary with IC sign-off).
2. Deploy canary → verify error rate/latency/specific bug signal drops to baseline → promote 100%.
3. Monitor closely for 30 min; confirm zero new regressions.

### Phase 5 — Backport & Postmortem (Mandatory)
1. **Cherry-pick / merge hotfix back to `main`** immediately so the next regular release does **not** re-introduce the bug!
2. Cut patch release tag (`vX.Y.Z+1`) and update `CHANGELOG.md`.
3. Schedule blameless postmortem using [postmortem-ai.md](../templates/postmortem-ai.md) within 48 hours.

---

## Exit Criteria

- [ ] Production impact resolved and SLOs healthy for >= 30 min.
- [ ] Hotfix commit cherry-picked/merged into `main` with CI green.
- [ ] Patch tag published and stakeholders updated.
- [ ] Regression test retained permanently in CI.
- [ ] Blameless postmortem scheduled/completed (ticket linked).
