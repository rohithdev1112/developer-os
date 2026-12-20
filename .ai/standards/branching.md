# Branching Strategy Standard

> **Scope:** Branch topology, naming rules, protection policies, and release flow.  
> **Default Strategy:** **Trunk-Based Development (TBD)** with short-lived feature branches and feature flags. Use Release Branches only when maintaining multiple shipped versions (mobile apps, on-prem ERP, versioned SDKs).

---

## 1. Branch Strategy Decision Matrix

| Product Type | Strategy | Long-Lived Branches | Deploy Trigger |
|---|---|---|---|
| **Web SaaS / API / Microservice (Continuous Delivery)** | Trunk-Based Development | `main` only | Merge to `main` -> auto staging -> gated/auto prod |
| **Mobile App / Versioned SDK / Multi-Version ERP** | Trunk-Based + Release Branches | `main` + `release/vX.Y` | Cut `release/vX.Y` from `main`; cherry-pick hotfixes |
| **Avoid for Continuous SaaS** | Classic GitFlow (`develop`, `release`, `hotfix`, `main`) | Too many long-lived branches | Causes merge hell, drift, and delayed integration |

---

## 2. Branch Naming Convention

Format: `<type>/<ticket-id>-<kebab-description>` (lowercase ASCII, max 60 chars, no spaces/underscores/trailing slashes).

| Prefix | Purpose | Example | Max Lifetime |
|---|---|---|---|
| `feat/` | New user-facing or internal capability | `feat/bil-142-invoice-pdf-export` | 1–3 days |
| `fix/` | Non-urgent bug fix | `fix/crm-88-deal-stage-race` | 1–2 days |
| `hotfix/` | Urgent production incident fix (P0/P1) | `hotfix/sec-19-tenant-header-bypass` | Hours |
| `refactor/` | Pure structural change (zero behavior change) | `refactor/erp-204-extract-stock-policy` | 1–2 days |
| `chore/` | Tooling, CI, dependency bumps, build config | `chore/deps-bump-zod-v3` | 1 day |
| `docs/` | Documentation / ADR only | `docs/adr-012-outbox-relay` | 1–2 days |
| `test/` | Test-only coverage improvements | `test/bil-210-ledger-property-tests` | 1–2 days |
| `release/` | Stabilizing a versioned release (mobile/SDK) | `release/v2.4` | Support window |

---

## 3. Branch Protection Rules (`main` & `release/*`)

Configure at Git host level (GitHub Rulesets / GitLab Protected Branches):

- Require pull request before merging (no direct pushes, even by admins except emergency break-glass audited flow).
- Require at least **1 approving review** (2 approvals for `security/`, `billing/`, `migrations/`, and auth changes via `CODEOWNERS`).
- Require **all CI status checks green** (`lint`, `typecheck`, `unit`, `integration`, `security-scan`, `build`).
- Require branch up-to-date or merge queue enabled (prevents semantic merge breakage).
- Dismiss stale approvals when new commits are pushed.
- Block force-pushes and branch deletion.
- Auto-delete head branches after merge.

---

## 4. Merge Method Policy

| Merge Target | Required Method | Rationale |
|---|---|---|
| Feature PR -> `main` | **Squash and merge** | Keeps `main` history linear, 1 commit = 1 PR, clean `git bisect` & revert |
| Cherry-pick hotfix -> `release/*` | `git cherry-pick -x <sha>` | Preserves traceability back to original `main` commit |
| Release tag | Annotated signed tag `vX.Y.Z` (SemVer 2.0.0) | Immutable release anchor + automated changelog generation |

---

## 5. Handling Incomplete Features (Instead of Long-Lived Branches)

Never let a feature branch live > 3–5 days. Merge dark behind a **server-side feature flag**:
1. Ship schema expansion (nullable/additive) + repository code.
2. Ship business logic gated behind `flags.isEnabled('billing.new_tax_engine', tenantId)`.
3. Roll out: internal -> canary 5% -> 25% -> 100%.
4. Delete flag and legacy path within 30 days of 100% GA.

---

## 6. Verification Checklist

- [ ] Branch name matches `<type>/<ticket>-<kebab-description>`.
- [ ] Feature branch rebased onto latest `origin/main` before requesting final review.
- [ ] Changes larger than 3–5 days of work split into small incremental PRs behind feature flags.
- [ ] `main` branch protection rules enforced with `CODEOWNERS` on critical paths.
