# Workflow: Structured Code Review

> **Purpose:** Fast, thorough, low-friction PR review loop enforcing Staff/Principal correctness, security, multi-tenancy, and maintainability gates.  
> **Agent:** [../agents/reviewer.md](../agents/reviewer.md) | **Base Rubric:** [../reviews/pr-review.md](../reviews/pr-review.md).

---

## Entry Criteria

- [ ] PR is non-draft, linked to ticket/spec, includes concise summary, risk level, rollback plan, and verification output.
- [ ] Automated CI static gates (`lint`, `format`, `typecheck`, `gitleaks`, unit tests) are already green — reviewers do not spend human/AI attention policing formatting.

---

## Phases & Decision Gates

### Phase 1 — Scope & Rubric Selection
1. Inspect `git diff --stat` and PR description. Confirm scope matches ticket (no stealth refactors or bloated unrelated changes).
2. Select all matching domain rubrics:
   - Always: [../reviews/pr-review.md](../reviews/pr-review.md)
   - Path-triggered: `security-review.md`, `architecture-review.md`, `database-review.md`, `performance.md`, `frontend-ui-review.md`, `react-native-review.md`, `php-review.md`, `three-d-review.md`.

### Phase 2 — High-Risk First Pass
Read files in risk order (never blindly top-to-bottom alphabetical):
1. Migrations, DDL, RLS, ledger/billing math, crypto, auth/authz middleware.
2. Core domain/use cases, external integrations (webhooks, SSRF, uploads, payments), queue jobs.
3. HTTP/UI/Mobile transport layers, validation schemas, OpenAPI changes.
4. Tests (verify assertions actually test behavior, negatives, and tenant isolation — not mocks).
5. CI/CD, Dockerfile, dependencies/lockfile delta.

### Phase 3 — Adversarial Trace
1. Trace callers and callees **outside** the diff hunks for broken invariants, stale caches, or missing error handling.
2. Check every item in [../memory/forbidden-patterns.md](../memory/forbidden-patterns.md) (`S1`–`S14`, `D1`–`D6`, `Q1`–`Q8`).
3. Mentally simulate: unauthenticated user, wrong role, Tenant A → Tenant B ID, duplicate concurrent POST, external timeout, empty dataset, null/max boundary.

### Phase 4 — Evidence-Based Findings
1. Classify strictly: `BLOCKER` → `HIGH` → `MEDIUM` → `LOW` → `NIT` (max 3 `NIT`s).
2. Every finding includes: `file:line`, concrete exploit/failure scenario, proof/trace, and exact remediation.
3. **Decision Gate:**
   - Any `BLOCKER` → **BLOCK**
   - Any unresolved `HIGH` → **REQUEST_CHANGES**
   - Only `MEDIUM` (tracked) / `LOW` / `NIT` → **APPROVE** with notes

### Phase 5 — Author Response & Re-Review
1. Author addresses each `BLOCKER`/`HIGH` with focused follow-up commits (avoid force-pushing during active review so diffs stay traceable).
2. Reviewer re-verifies resolved findings **and** regression tests; dismisses stale resolved threads cleanly.

---

## Verification Commands (Reviewer Spot-Check)

```bash
git diff --stat main...HEAD
git diff main...HEAD -- '*.sql' '*migration*' '*auth*' '*security*'
pnpm run lint
pnpm run validate:links   # when docs/markdown changed
pnpm run secrets:scan
```

---

## Exit Criteria

- [ ] All `BLOCKER` and `HIGH` findings resolved and empirically re-verified.
- [ ] All `MEDIUM` findings either fixed or linked to tracked follow-up tickets.
- [ ] Required CODEOWNERS (security/database/platform) approved when sensitive paths touched.
- [ ] Review comment includes explicit verdict, scope inspected, and residual risks.
