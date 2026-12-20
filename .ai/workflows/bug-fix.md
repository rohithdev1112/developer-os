# Workflow: Root-Cause Bug Fix

> **Purpose:** Fix defects permanently with minimal surgical diffs and mandatory failing-before/passing-after regression proof — zero symptom masking or speculative churn.  
> **Companion:** [bug-report.md](../templates/bug-report.md) | **Prompt:** [../prompts/fix-bug.md](../prompts/fix-bug.md).

---

## Entry Criteria

- [ ] Reproducible symptom, expected vs actual behavior, affected environment/version, and severity classification (`SEV-1` active prod outage → escalate to [incident-response.md](./incident-response.md) / [hotfix.md](./hotfix.md)).
- [ ] Relevant logs, `traceId`, stack trace, or failing input sanitized of live customer PII/secrets.

---

## Phases & Decision Gates

### Phase 1 — Reproduce & Isolate
1. Read the full relevant call chain, DB constraints, and recent `git log` / `git blame` for regression clues.
2. Confirm a deterministic reproduction locally — never guess-patch code you cannot reproduce or prove logically.
3. **Decision Gate:** If the bug exposes an active security vulnerability, cross-tenant data leak, or financial/data corruption, escalate immediately to [security.md](../agents/security.md) and assess blast radius + historical data impact.

### Phase 2 — Root-Cause Analysis (5 Whys)
1. Distinguish **symptom** (e.g., `TypeError: Cannot read properties of undefined`) from **root cause** (e.g., nullable DB column allowed orphaned record because FK was missing, or race condition dropped update).
2. Search the repository for the **same bug class** elsewhere so adjacent endpoints/modules are checked (without expanding PR scope unnecessarily — track sibling fixes if large).
3. Document why existing tests missed the defect.

### Phase 3 — Write Failing Regression Test First
1. Add the smallest deterministic test reproducing the exact defect at the lowest appropriate layer (Unit or real-DB Integration; E2E only if browser-specific).
2. **Execute it and confirm it FAILS** for the exact expected reason before touching production code.

### Phase 4 — Minimal Surgical Fix
1. Fix the root cause cleanly without refactoring unrelated code, suppressing types/linters, or adding defensive `try/catch` swallowers.
2. If historical corrupted data exists, write a separate idempotent, dry-runnable backfill/reconciliation plan — never silently mutate prod rows inside app startup.

### Phase 5 — Verify & Review
1. Confirm the new regression test now **PASSES**, plus full affected suite, lint, typecheck, and build.
2. Inspect `git diff` to verify minimal blast radius and zero leftover debug logs.
3. Run quick PR review via [code-review.md](./code-review.md); note root cause, fix, regression test, and any data remediation needed.

---

## Verification Commands

```bash
# Confirm regression test fails pre-fix, passes post-fix:
pnpm exec vitest run path/to/regression.test.ts
# Or PHP:
vendor/bin/pest tests/Feature/RegressionTest.php

# Full gate before PR merge:
pnpm run lint
pnpm exec tsc --noEmit
pnpm test
pnpm run build
```

---

## Exit Criteria

- [ ] Root cause explained concisely in PR/commit message (not just "fixed null check").
- [ ] Regression test verified to fail before fix and pass after fix.
- [ ] Adjacent call sites checked for identical defect class.
- [ ] Blast radius / corrupted-data remediation assessed (`NONE` or linked ticket).
- [ ] All relevant CI checks green; zero `BLOCKER`/`HIGH` review findings.
