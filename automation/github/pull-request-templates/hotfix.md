## Incident Summary

<!-- Briefly describe the production impact, root cause, and why this change cannot wait for the normal release train. -->

- **Incident / Ticket:** `#`
- **Severity:** `P0 / P1`
- **Affected Service / Version:** 
- **First Detected (UTC):** 
- **Customer / Tenant Impact:** 

## Root Cause & Minimal Fix

<!-- Keep the diff strictly surgical — zero unrelated refactors or formatting churn. -->

- **Root Cause:** 
- **Surgical Fix:** 
- **Why This Is Safe:** 

## Emergency Guardrails

- [ ] Diff is minimal and contains zero speculative refactors or dependency churn
- [ ] Regression test added reproducing the exact failure mode
- [ ] Security impact reviewed (no auth, validation, or tenant-scope bypass introduced)
- [ ] No irreversible database migration bundled into this hotfix
- [ ] Backport / cherry-pick plan documented for `main` and active release branch

## Verification

<!-- Record empirical checks run before and expected after deployment. -->

- [ ] Targeted reproduction test passed (failed before fix, passes after)
- [ ] Affected unit / integration suite passed
- [ ] Build & artifact checks passed
- [ ] Post-deploy smoke test steps ready:

## Rollback Plan

- **Rollback Trigger:** 
- **Rollback Command / Tag:** 
- **Estimated RTO:** 

## Post-Incident Follow-Up

- [ ] Blameless post-mortem issue opened (link: `#`)
- [ ] Permanent preventive fix / alert ticket scheduled (link: `#`)
- [ ] On-call lead and Release Manager notified
