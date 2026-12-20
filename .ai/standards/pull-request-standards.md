# Pull Request Standards

> **Base Contract:** [base-contract.md](./base-contract.md).  
> **Scope:** All repositories, feature branches, hotfixes, infra/config changes, and AI-assisted PRs.

---

## 1. PR Sizing & Cohesion

- **`[PR-1]`** Every PR `MUST` represent **one logical concern** (feature slice, bug fix, migration, or refactor — never mixed).
- **`[PR-2]`** Target **≤ 400 changed lines** (excluding lockfiles/generated artifacts/snapshots). Split larger initiatives behind feature flags or stacked PRs.
- **`[PR-3]`** Separate pure formatting/rename churn from behavioral changes so reviewers inspect logic cleanly.

---

## 2. Title & Description Contract

- **`[PR-4]`** PR titles `MUST` follow Conventional Commits (`<type>(<scope>): <imperative summary>`), matching [commit-conventions.md](./commit-conventions.md).
- **`[PR-5]`** Use [../../.github/PULL_REQUEST_TEMPLATE.md](../../.github/PULL_REQUEST_TEMPLATE.md) and include:
  - Problem statement & linked issue/ADR
  - Scope of changes & explicit out-of-scope items
  - Security / tenant-isolation / migration / financial impact
  - Verification commands run with exact outcomes (and what was NOT run)
  - Rollback / feature-flag plan for medium+ risk changes
  - Screenshots or short recording for UI/UX/3D/mobile changes

---

## 3. Approval & Merge Matrix

| Risk Tier | Examples | Min Approvals | Extra Required Gates |
|---|---|---|---|
| Standard | Isolated UI, tests, docs, small non-sensitive fix | 1 peer | Green CI + secret scan |
| High | Public API contract, DB migration, infra/CI, dependencies | 2 peers (incl. owner) | Contract diff / migration safety check |
| Critical | Auth/authz, RLS/tenancy, crypto, billing/ledger, MCP/security rules | 2 peers (incl. Security/Arch owner) | Threat check + negative auth tests |

- **`[PR-6]`** Authors `MUST NOT` self-approve or bypass branch protection.
- **`[PR-7]`** Use **Squash and Merge** for feature branches into `main` to preserve linear, revertible history (preserve merge commits only for release/backport workflows if ADR-mandated).
- **`[PR-8]`** Delete head branch after merge. Review turnaround SLA: acknowledge within 1 business day (urgent hotfix: immediate).

---

## 4. Verification Gate
- **Automated:** `.github/workflows/pr-checks.yml` (title check, size warning, forbidden-file check, required status checks).
- **Manual:** [../../checklists/pre-pr.md](../../checklists/pre-pr.md) completed before converting Draft → Ready for Review.

## Cross-References
- [./branching.md](./branching.md) · [./commit-conventions.md](./commit-conventions.md) · [../reviews/pr-review.md](../reviews/pr-review.md) · [../../.github/CODEOWNERS](../../.github/CODEOWNERS)
