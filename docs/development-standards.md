# Development Standards & Repository Tooling

Baseline conventions enforced across the Developer OS and every derived repository to eliminate style debates, catch bugs at compile time, and maintain uniform readability for humans and AI agents.

---

## 1. Repository Quality Gates

All core configs live at repository root and are inherited by derived projects:

| Tool / Config | Purpose | Command |
|---|---|---|
| [`tsconfig.base.json`](../tsconfig.base.json) | Strict TS (`strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `useUnknownInCatchVariables`, `verbatimModuleSyntax`) | `tsc --noEmit` |
| [`eslint.config.js`](../eslint.config.js) | Correctness, async safety, security rules | `pnpm lint` / `make lint` |
| [`biome.json`](../biome.json) | Ultra-fast lint/format check | `pnpm biome:check` |
| [`.prettierrc`](../.prettierrc) | Deterministic formatting across MD/JSON/YAML/JS/TS | `pnpm format:check` |
| [`commitlint.config.js`](../commitlint.config.js) | Conventional Commits enforcement | `commit-msg` hook |
| [`lefthook.yml`](../lefthook.yml) | Parallel local `pre-commit`, `commit-msg`, `pre-push` hooks | `npx lefthook install` |
| [`.gitleaks.toml`](../.gitleaks.toml) | Secret leak detection | `pnpm secrets:scan` |
| `scripts/validate-repo.mjs` | Repo structure, JSON validity, broken markdown links, stubs | `pnpm validate` |

---

## 2. Coding Principles

1. **Strict types, zero escapes:** No `any`, no blind `as` casts across trust boundaries (parse with Zod/DTO first), no `@ts-ignore` without tracked ticket + expiration note.
2. **Fail fast, explicit errors:** Avoid silent `catch {}`, `?? ''` masking broken invariants, or boolean flags hiding error states. Propagate typed domain errors.
3. **Cohesive, shallow functions:** Prefer early returns/guard clauses over deep nesting. Keep functions focused on one level of abstraction.
4. **Explicit names:** Name booleans as predicates (`isActive`, `hasPermission`, `canApprove`), functions as verbs (`calculateTax`, `postJournalEntry`), and files consistently in `kebab-case` (or `PascalCase` for React components/PHP classes per stack convention).
5. **Comments explain *why*, not *what*:** Record business invariants, regulatory reasons, race-condition ordering, and edge-case workarounds—never narrate obvious syntax or leave dead commented-out code.
6. **Immutability by default:** Prefer `const`, `readonly`, pure functions, and immutable DTOs; isolate mutation inside controlled aggregates or transaction scopes.

---

## 3. Naming Matrix

| Artifact | Convention | Example |
|---|---|---|
| Folders / TS modules / Docs | `kebab-case` | `create-invoice.usecase.ts` |
| React components / Classes / Types / Enums | `PascalCase` | `InvoiceSummaryCard.tsx`, `MoneyValue` |
| Functions / Variables / JSON API fields | `camelCase` | `amountMinor`, `tenantId` |
| Constants / Env vars | `UPPER_SNAKE_CASE` | `MAX_PAGE_LIMIT`, `DATABASE_URL` |
| DB tables / columns / indexes | `snake_case` | `journal_lines`, `tenant_id`, `fk_lines_entry` |
| PHP namespaces & classes | `PSR-4 PascalCase` | `App\Modules\Billing\Domain\Invoice` |

---

## 4. Dependency Hygiene

Before adding any new package:
1. Confirm the standard library or an existing dependency does not already solve it cleanly.
2. Check maintenance health, license compatibility (MIT/Apache-2.0/BSD; avoid copyleft surprises in proprietary products), bundle size, transitive deps, and known CVEs.
3. Pin cleanly and commit the lockfile change in the same PR. Never run blind `npm update` inside feature PRs.

---

## 5. Related Standards

- [Universal AI Contract](../AGENTS.md)
- [Branch Strategy](./branch-strategy.md)
- [Testing Guide](./testing-guide.md)
- [Pre-Commit Checklist](../checklists/pre-commit.md)
- [Pre-PR Checklist](../checklists/pre-pr.md)
