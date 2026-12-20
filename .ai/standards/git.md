# Git Operations & Repository Hygiene Standard

> **Scope:** Repository integrity, history hygiene, security controls, and safe Git workflows for human and AI engineers.

---

## 1. Non-Negotiable Safety Rules

1. **Zero secrets in Git — ever.** Never commit `.env`, API keys, private keys, service account JSON, DB dumps with PII, or `.npmrc` tokens. Enable pre-commit secret scanning (`gitleaks` / `trufflehog`) and GitHub push protection.
   - If a secret IS committed: **rotate/revoke immediately first**, then rewrite history (`git filter-repo`). Deleting it in a follow-up commit does **not** remediate exposure.
2. **Never force-push protected branches (`main`, `master`, `release/*`).** Use `git push --force-with-lease` **only** on personal feature branches during interactive rebase.
3. **No blind `git add .` / `git add -A`.** Stage intentional paths (`git add <file>` or `git add -p`) and inspect `git diff --cached` before committing.
4. **Zero committed build artifacts or local noise.** Exclude `node_modules/`, `vendor/`, `dist/`, `build/`, `.next/`, `.expo/`, `coverage/`, `.DS_Store`, IDE user settings, and large binaries (use Git LFS if binary assets are genuinely required).
5. **Rebase vs. Merge:** Rebase short-lived personal feature branches onto `origin/main` to keep history linear. Never rebase a shared/published branch that others have based work on.

---

## 2. Commit & PR Hygiene

| Practice | Standard |
|---|---|
| **Atomic commits** | One logical change per commit; repo must build and pass checks at every commit where feasible. |
| **Separate refactors from behavior** | Never combine formatting/renaming/refactoring with bug fixes or feature logic in the same commit/PR. |
| **Lockfile integrity** | Commit lockfile changes (`pnpm-lock.yaml`, `composer.lock`) **only** when dependencies intentionally change. Zero drive-by lockfile churn. |
| **Signed commits** | Require GPG/SSH commit signing (`commit.gpgsign = true`) for protected branches and production release tags. |
| **PR size ceiling** | Target <400 lines changed (excluding generated files/migrations/lockfiles). Split large initiatives behind feature flags. |

---

## 3. Required `.gitignore` & Git Config Baseline

```ini
# Recommended global/repo git config
[pull]
    rebase = true
[rebase]
    autoStash = true
[push]
    default = current
    autoSetupRemote = true
[fetch]
    prune = true
[merge]
    conflictStyle = zdiff3
[core]
    autocrlf = input   # normalize LF in repo; pair with .gitattributes
```

Include a `.gitattributes` enforcing LF line endings for source files (`* text=auto eol=lf`) and proper binary markings (`*.png binary`, `*.pdf binary`).

---

## 4. Incident Recovery Commands (Safe Reference)

| Scenario | Safe Command | Avoid |
|---|---|---|
| Undo last commit keeping edits staged | `git reset --soft HEAD~1` | `git reset --hard` (loses uncommitted work) |
| Revert a merged commit on `main` | `git revert -m 1 <merge-sha>` | `git reset --hard` + force push on `main` |
| Recover lost local commit after bad rebase | `git reflog` -> `git checkout -b recovery <sha>` | Panic-deleting repo |
| Update personal branch with latest `main` | `git fetch origin; git rebase origin/main` | Merging `main` repeatedly into tiny feature branch |

---

## 5. Verification Checklist

- [ ] Pre-commit hooks run secret scanning (`gitleaks`), lint, and commit message validation.
- [ ] `git status` and `git diff --cached` contain only intentional scoped files — zero `.env`, debug logs, or stray temp files.
- [ ] Lockfiles modified only alongside corresponding manifest (`package.json` / `composer.json`) updates.
- [ ] Branch protection enabled on `main` (PR required, CI green, stale approvals dismissed, force-push blocked, signed commits enabled where supported).
