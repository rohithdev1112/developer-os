# Engineering Quality Gates

> **Type:** Mandatory Lifecycle Gate Specification  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [base-contract.md](../../.ai/standards/base-contract.md) · [testing-standards.md](../../.ai/standards/testing-standards.md) · [pull-request-standards.md](../../.ai/standards/pull-request-standards.md)  
> **Companions:** [pre-commit.md](../../checklists/pre-commit.md) · [pre-pr.md](../../checklists/pre-pr.md) · [cicd-standards.md](../../.ai/standards/cicd-standards.md) · [stack-standards/README.md](../../stack-standards/README.md) · [validate-repo.ps1](../../scripts/validate-repo.ps1)  
> **Enforcement:** Local pre-commit hook + required CI status checks + mandatory code review approval

---

## 1. Gate Stage Matrix

| Gate ID | Stage | Blocking Checks | Pass Threshold | On Failure |
|---|---|---|---|---|
| `ENG-G1` | Local Pre-Commit | Format, lint, typecheck, secret scan, commit message | Zero errors; zero staged secrets; Conventional Commit valid | Commit rejected |
| `ENG-G2` | Pull Request CI | Full typecheck, lint, unit/integration/contract tests, coverage, SAST, build | 100% green on target SHA; zero unexplained `.skip`/`.only` | Merge blocked |
| `ENG-G3` | Architecture & Review | Layer boundaries, PR risk review, test quality, diff scope | Approved by code owner; zero unresolved `BLOCKER`/`HIGH` threads | Merge blocked |
| `ENG-G4` | Main / Nightly | E2E critical flows, mutation/regression check, flake tracker | Zero critical journey failures; zero unowned flaky tests > 48h | Release candidate frozen |

---

## 2. Quantitative Thresholds

| Metric | Critical Domains (Auth, Billing, Ledger, Tenant) | Standard Domain & Application Code | Adapters / UI |
|---|---|---|---|
| TypeScript / Static Strictness | `strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`; zero `any` | Same; zero unsanctioned `@ts-ignore` | Same |
| PHP Static Analysis | `declare(strict_types=1);` + PHPStan max/level 8+ | `declare(strict_types=1);` + level 8 | Strict typed controllers/DTOs |
| Branch Coverage | `>= 90%` | `>= 80%` | Key states covered |
| Line Coverage | `>= 90%` | `>= 85%` | Critical paths covered |
| Unit Test Speed | `< 10ms` / test | `< 10ms` / test | `< 50ms` / render test |
| Integration Test Speed | `< 200ms` / test (real DB/Redis) | `< 200ms` / test | Contract mock `< 100ms` |
| Static Analysis Runtime | `< 15s` incremental | `< 15s` incremental | `< 15s` incremental |
| Flaky Test Quarantine SLA | 0 unowned flakes; 48h fix SLA | 0 unowned flakes; 48h fix SLA | 0 unowned flakes; 48h fix SLA |
| PR Diff Budget | `<= 400` net LOC (excluding generated/tests) | `<= 400` net LOC | Split larger changes |

---

## 3. Pass / Conditional / Block Criteria

| Disposition | Criteria | Required Action |
|---|---|---|
| **PASS** | All `ENG-G1`–`ENG-G3` `[BLOCKER]` and `[HIGH]` checks green; coverage thresholds met; reviewer sign-off recorded | Eligible for merge to protected branch |
| **CONDITIONAL** | Non-critical `[STANDARD]` deviation only; zero `[BLOCKER]`/`[HIGH]` failures; documented owner and expiration <= 14 days | Merge allowed only with time-boxed waiver ticket and tech-lead approval |
| **BLOCK** | Any typecheck, lint, test, coverage, security, tenant-isolation, or build failure; missing regression test for bug fix; unreviewed sensitive path | Hard stop; remediation required before re-running gate |

---

## 4. Operational Gate Checklist

### Static Analysis & Typing `[BLOCKER]`

- [ ] Formatting verified via [format-all.ps1](../../automation/scripts/format-all.ps1) / [format-all.sh](../../automation/scripts/format-all.sh) with zero diff.
- [ ] Linting passes with zero warnings promoted to errors via [lint-all.ps1](../../automation/scripts/lint-all.ps1) / [lint-all.sh](../../automation/scripts/lint-all.sh).
- [ ] Typechecking passes under strict configuration with zero `any`, zero raw `as` casts bypassing validation, and zero unreferenced `@ts-ignore` / `@phpstan-ignore`.
- [ ] Forbidden patterns audited against [forbidden-patterns.md](../../.ai/memory/forbidden-patterns.md) with zero occurrences.
- [ ] Commit headers conform to [commit-conventions.md](../../.ai/standards/commit-conventions.md) and pass [check-commit.mjs](../../automation/scripts/check-commit.mjs).
- [ ] Repository structural integrity verified via [validate-repo.ps1](../../scripts/validate-repo.ps1) where applicable.

### Testing & Determinism `[BLOCKER]`

- [ ] Test execution passes on exact commit SHA via [run-tests.ps1](../../automation/scripts/run-tests.ps1) / [run-tests.sh](../../automation/scripts/run-tests.sh) and [test-matrix.yml](../../automation/github/workflows/test-matrix.yml).
- [ ] Happy path, boundary/error cases, RBAC/ABAC (`401`/`403`), and cross-tenant isolation negative tests present for every changed feature.
- [ ] Bug fixes include a regression test verified to fail before the patch and pass after.
- [ ] Integration tests execute against the real database engine (no SQLite substitution for Postgres/MySQL features).
- [ ] Zero hard-coded sleeps, real network calls, shared mutable state, or nondeterministic clocks/IDs in unit/integration suites.
- [ ] Zero unexplained `.skip`, `.only`, or commented-out assertions.
- [ ] Coverage meets tier thresholds in Section 2 without vanity tests on generated/DTO-only files.

### Code Hygiene & Architecture `[HIGH]`

- [ ] Production build succeeds cleanly via [build-all.ps1](../../automation/scripts/build-all.ps1) / [build-all.sh](../../automation/scripts/build-all.sh) and [build-artifacts.yml](../../automation/github/workflows/build-artifacts.yml).
- [ ] Domain logic remains decoupled from HTTP transport, ORM internals, and UI components per [clean-architecture.md](../../.ai/architecture/clean-architecture.md).
- [ ] External inputs validated at system boundaries using explicit schemas per [error-standards.md](../../.ai/standards/error-standards.md).
- [ ] Zero silent `catch` blocks, floating promises, dead code, commented-out blocks, or debug logging left in diff.
- [ ] No unrelated formatting churn, unrequested refactors, or unapproved lockfile changes.
- [ ] Stack-specific conventions satisfied per [stack-standards/README.md](../../stack-standards/README.md).

### Review & Traceability `[STANDARD]`

- [ ] Linked issue, ADR, or spec referenced in PR description.
- [ ] Code review completed against [pr-review.md](../../.ai/reviews/pr-review.md) by designated code owner.
- [ ] All CI check artifacts (test report, coverage summary, build output) retained on the PR.
- [ ] AI-assisted changes reviewed under [ai-review-workflow.md](../../ai-ecosystem/agents/ai-review-workflow.md).

---

## 5. Waiver & Escalation Policy

| Waiver Scope | Approving Role | Maximum Duration | Renewal Rule |
|---|---|---|---|
| `[BLOCKER]` Gate | Not waivable | 0 days | Fix required prior to merge |
| `[HIGH]` Non-Security Deviation | Staff Engineer + Engineering Manager | 7 days | Single review; escalates to backlog blocker |
| `[STANDARD]` Coverage / Style Variance | Tech Lead / Code Owner | 14 days | Ticket linked; auto-flagged in sprint exit |

---

## 6. Gate Evidence Record

| Field | Required Value |
|---|---|
| Repository / Commit SHA | Full 40-char SHA |
| Pipeline Run URL | CI run executing `ENG-G2` |
| Reviewer / Approver | Code owner handle + timestamp |
| Disposition | `PASS` / `CONDITIONAL` / `BLOCK` |
| Waiver Ticket (if conditional) | Issue ID + expiry date |
