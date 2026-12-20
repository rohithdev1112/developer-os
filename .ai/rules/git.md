# Rule: Git, Commits & PR Hygiene

> **Scope:** All branches, commits, pull requests, tags, and release operations.  
> **Config:** [../../commitlint.config.js](../../commitlint.config.js), [../../lefthook.yml](../../lefthook.yml), [../../.gitleaks.toml](../../.gitleaks.toml).

---

## 1. Branching & Naming (`MUST`)

- Default branch (`main`) is protected: no direct pushes, no force-pushes, require passing CI checks + code-owner approval.
- Branch format: `<type>/<ticket>-<short-kebab-slug>`
  - Examples: `feat/bil-204-partial-refunds`, `fix/auth-88-refresh-reuse`, `chore/deps-zod-v3`.
- Keep branches short-lived (`1–3 days`) and focused on one cohesive change.

---

## 2. Conventional Commits (Enforced by Commitlint)

Format: `<type>(<scope>): <imperative lowercase summary>`

| Type | Use For |
|---|---|
| `feat` | New user-facing capability or API endpoint |
| `fix` | Bug fix (include regression test) |
| `security` | Vulnerability remediation or hardening |
| `perf` | Measured performance improvement |
| `refactor` | Internal restructuring with zero behavior change |
| `test` | Adding or improving tests |
| `docs` | Documentation, ADRs, AI rules |
| `build` / `ci` / `chore` | Tooling, pipelines, dependency updates |

- Mark breaking changes with `!` (e.g., `feat(api)!: switch invoice list to cursor pagination`) and document migration notes in the commit footer (`BREAKING CHANGE: ...`).
- Subject line `<= 72` characters, no trailing period, imperative mood ("add", not "added").

---

## 3. Pull Request Contract

- **Size discipline:** Target `<= 400` lines changed (excluding lockfiles/generated code/snapshots). Split large migrations/refactors into reviewable stacked PRs.
- **Required PR description sections:**
  1. What changed & why (link issue/ADR).
  2. Risk & blast radius (DB migration? auth change? billing impact? feature flag?).
  3. Verification performed (exact test/lint/typecheck/build commands & results).
  4. Rollback plan (for deploys touching schema, auth, or billing).
- **Zero noise in diffs:** Exclude `.env*`, build artifacts (`dist/`, `.next/`, `vendor/`), editor junk, and unrelated reformatting.

---

## 4. Forbidden Git Operations (`MUST NOT`)
- Never use `git push --force` (use `--force-with-lease` only on your own unmerged feature branch).
- Never bypass hooks (`--no-verify`) to evade lint, typecheck, commitlint, or gitleaks secret scanning.
- Never commit secrets, certificates, `.env`, or production database dumps — if committed accidentally, **rotate the secret immediately** (removing it from HEAD is not enough).
- Never rewrite shared/released history or squash unrelated PRs into a single un-revertable mega-commit.

---

## 5. Verification Gate
- Lefthook pre-commit checks pass (format, lint, gitleaks).
- Commit message passes `commitlint`.
- Diff reviewed with `git diff --staged` before committing and before requesting review.
