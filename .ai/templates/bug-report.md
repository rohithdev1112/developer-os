# Bug Report Template

> **Instructions:** Provide deterministic reproduction steps and sanitized diagnostics (strip tokens, cookies, API keys, passwords, and live customer PII before submitting).  
> **Follow-up workflow:** [../workflows/bug-fix.md](../workflows/bug-fix.md) (or [../workflows/incident-response.md](../workflows/incident-response.md) for active `SEV-1`/`SEV-2` outage).

---

## Metadata
- **Title:** `[Area] Concise symptom summary`
- **Severity:** `SEV-1` (Outage / Breach / Data Loss) | `SEV-2` (Major Degradation) | `SEV-3` (Partial / Workaround) | `SEV-4` (Minor / Cosmetic)
- **Security / Tenant-Isolation Impact:** `YES (page Security Lead immediately)` | `NO` | `UNKNOWN`
- **Financial / Data-Integrity Impact:** `YES` | `NO` | `UNKNOWN`
- **Environment:** `local` | `staging` | `production`
- **Version / Commit SHA:** `<git sha or tag>`
- **Stack / Platform:** `<browser + OS | iOS/Android version | Node/PHP + DB version>`
- **Frequency:** `Always (100%)` | `Intermittent (~X%)` | `Once`
- **Reported Timestamp (UTC):** `YYYY-MM-DDTHH:MM:SSZ`

---

## Summary
One to two sentences describing the defect and user/business impact.

## Minimal Reproduction Steps
1. Precondition (role, tenant state, feature flag, seed record).
2. Action / request sent (sanitized payload or UI click sequence).
3. Observed result.

## Expected Behavior
Exact status code, UI state, DB outcome, or domain invariant that should hold.

## Actual Behavior
Exact observed status code, error payload, corrupted state, or UI failure.

## Evidence (Sanitized)
- **Correlation / Trace ID:** `<traceId / requestId>`
- **Logs / Error Output:**
```text
<paste minimal relevant redacted excerpt>
```
- **Screenshots / Trace / Video:** `<attach or link>`

## Suspect Root Cause & Regression Scope *(Optional)*
- Recent deploy/PR/migration that may have introduced it:
- Other endpoints/flows likely sharing the same defect class:

## Acceptance Criteria for Fix
- [ ] Failing regression test reproduces the exact defect prior to fix.
- [ ] Root cause fixed without masking exceptions or unrelated churn.
- [ ] Historical data impact checked (`NONE` or separate backfill ticket linked).
