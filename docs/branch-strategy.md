# Branch Strategy & Git Governance

Trunk-based development with **short-lived feature branches**, protected `main`, Conventional Commits, and automated CI quality/security gates. Optimizes for small, reviewable, reversible changes and eliminates long-lived merge hell.

---

## 1. Branch Model

```mermaid
flowchart LR
    main["main (Always Deployable / Protected)"]
    f1["feat/billing-idempotency (<= 2 days)"]
    fix1["fix/crm-rls-policy (<= 1 day)"]
    hot["hotfix/webhook-sig-timing (Urgent Prod)"]

    main --> f1 --> main
    main --> fix1 --> main
    main --> hot --> main
```

- **`main`:** Single source of truth. Always green, releasable, and tagged with SemVer (`vX.Y.Z`) on production release. Direct pushes, force-pushes, and branch deletion are **disabled**.
- **Short-lived branches:** Branch from `main`, merge back via Pull Request within **1–2 business days**. Hide unfinished multi-sprint work behind **feature flags** rather than maintaining long-lived `develop` or epic branches.
- **No permanent `develop` branch by default.** Add release branches (`release/v1.x`) **only** when maintaining multiple supported customer versions simultaneously (e.g., mobile store hotfix track or on-prem enterprise releases).

---

## 2. Branch Naming Format

```text
<type>/<ticket-or-area>-<short-kebab-summary>
```

Allowed prefixes: `feat/`, `fix/`, `security/`, `perf/`, `refactor/`, `docs/`, `chore/`, `test/`, `ci/`, `hotfix/`.

Examples:
- `feat/billing-credit-note-reversal`
- `fix/crm-142-export-tenant-filter`
- `security/mcp-readonly-db-roles`
- `hotfix/auth-refresh-token-race`

---

## 3. Conventional Commits (`commitlint.config.js`)

```text
<type>(<scope>): <imperative lowercase summary>

[optional body explaining WHY, impact, migration notes]

[optional footer: BREAKING CHANGE: ... | Closes #123]
```

Allowed types: `feat`, `fix`, `docs`, `chore`, `refactor`, `security`, `ci`, `test`, `perf`, `build`.

---

## 4. Branch Protection Rules (`main`)

Enforce via GitHub/GitLab repository settings:
- Require Pull Request before merging (zero direct commits, even by admins except break-glass audited emergencies).
- Require at least **1 approving review** (`2` + CODEOWNERS security-owner sign-off for `.ai/security/`, auth, billing ledger, migrations, CI workflows, and MCP policy).
- Dismiss stale approvals when new commits are pushed.
- Require **all CI status checks** green: validate, lint, typecheck, unit/integration tests, `gitleaks`, dependency audit, SAST/CodeQL.
- Require **linear history** (Squash & Merge preferred for clean revertable `main` commits; keep PR titles Conventional Commit compliant).
- Require signed commits where org policy mandates.

---

## 5. PR Sizing & Hotfix Protocol

- **PR size target:** `< 400` net changed lines excluding lockfiles/generated code. Split migrations, refactors, and behavior changes into stacked/sequential PRs.
- **Emergency Hotfix:** Branch from latest production tag/commit (`hotfix/...`), minimal surgical fix + regression test, expedited peer review, deploy, verify, and ensure commit lands on `main` immediately so the next release cannot regress it.

See [Pre-PR Checklist](../checklists/pre-pr.md) and [Release Workflow](./release-workflow.md).
