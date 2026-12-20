# Commit Conventions Standard (Conventional Commits 1.0.0)

> **Scope:** Machine-parseable commit and squash-PR title format enabling automated SemVer releases, changelogs, revertability, and auditability.  
> **Reference:** [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/) + [SemVer 2.0.0](https://semver.org/).

---

## 1. Exact Syntax

```text
<type>(<scope>)[!]: <imperative short summary>

[optional body explaining WHY, constraints, and trade-offs — wrap at 72 chars]

[optional footer(s): BREAKING CHANGE: ..., Closes #123, Refs #456, Co-authored-by: ...]
```

### Header Rules
- **Lowercase** `type` and `scope`.
- **Imperative present tense** (`add`, `fix`, `remove`, `enforce`, NOT `added`, `fixes`, `fixing`).
- **No trailing period**; maximum **72 characters** for the header line.
- **`!` suffix** denotes a breaking API/contract change (MUST pair with `BREAKING CHANGE:` footer explaining migration path).

---

## 2. Allowed Commit Types & SemVer Impact

| Type | Meaning | SemVer Bump | Appears in Changelog |
|---|---|---|---|
| `feat` | New capability or user-visible behavior | **MINOR** | Yes |
| `fix` | Bug fix (including security patch) | **PATCH** | Yes |
| `perf` | Performance improvement (no behavior change) | **PATCH** | Yes |
| `security` | Security hardening (optional alias; prefer `fix(security):` if tooling expects strict spec) | **PATCH** | Yes |
| `refactor` | Structural change, zero functional behavior change | None | No |
| `test` | Adding or updating tests only | None | No |
| `docs` | Documentation, ADRs, comments only | None | No |
| `build` | Build system, bundler, Dockerfile, external deps | None | No |
| `ci` | CI/CD pipelines, GitHub Actions, linters | None | No |
| `chore` | Routine maintenance (no src/test behavior impact) | None | No |
| `revert` | Reverts a previous commit (`revert: feat(billing): ...`) | Matches reverted | Yes |
| Any with `!` | Breaking API, schema, event, or CLI change | **MAJOR** | Yes (highlighted) |

---

## 3. Recommended Scope Conventions

Scopes identify the **bounded context or subsystem**, not the file extension:
- Domain modules: `identity`, `auth`, `crm`, `erp`, `billing`, `invoicing`, `ledger`, `inventory`, `notifications`, `tenants`
- Technical layers/apps: `api`, `web`, `mobile`, `db`, `migrations`, `infra`, `ci`, `deps`, `security`, `observability`, `3d`

---

## 4. High-Signal Examples

### Good
```text
fix(billing): enforce optimistic version check on invoice void

Concurrent void and payment webhook requests could transition the same
invoice into an inconsistent balance state. Assert version = $expected
in the UPDATE predicate and return 409 Conflict on zero affected rows.

Closes #482
```

```text
feat(api)!: switch list invoices endpoint to cursor pagination

Offset pagination degraded past 50k rows per tenant. Clients must now
pass `cursor` and `limit` query params (max 100).

BREAKING CHANGE: Removed `page` and `totalCount` fields from
GET /api/v1/invoices response. See docs/migrations/cursor-pagination.md.
```

### Rejected
- `update stuff` (no type, vague)
- `Fixed bug in login.` (past tense, period, no scope, no explanation)
- `feat: add login, refactor db, bump deps, fix typo` (non-atomic mixed commit)
- `WIP` / `temp` / `final fix 2` (never on `main`)

---

## 5. Automated Enforcement (`commitlint`)

Enforce via Husky `commit-msg` hook AND CI PR-title check (for squash-and-merge repos):

- `header-max-length`: 72
- `subject-case`: lower-case / sentence-case (no ALL CAPS)
- `subject-full-stop`: never `.`
- `type-enum`: strict list from Section 2
- `body-max-line-length`: 100

---

## 6. Verification Checklist

- [ ] PR title (when squash-merging) and every commit header match `<type>(<scope>)[!]: <subject>`.
- [ ] Body explains **why** and **impact/trade-offs**, not a restatement of the diff.
- [ ] Breaking changes include both `!` and a `BREAKING CHANGE:` migration footer.
- [ ] Referenced ticket ID (`Closes #...` / `Refs ...`) included in footer when applicable.
