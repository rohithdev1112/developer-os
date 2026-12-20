# Linters, Formatters & Static Analysis

Enforce code correctness, strict typing, and consistent style automatically on save and in CI. Never rely on code-review nitpicks for anything a tool can enforce deterministically.

---

## 1. TypeScript / JavaScript / React / Next.js

### Recommended Stack Options
Choose **one** of these two baselines per repository (do not double-format):

| Option | Formatter | Linter | Typecheck | Best For |
|---|---|---|---|---|
| **Option A (Standard Ecosystem)** | Prettier | ESLint v9 (Flat Config) | `tsc --noEmit` | Next.js, Expo, projects relying on React/a11y/security ESLint plugins |
| **Option B (High-Speed Unified)** | Biome | Biome | `tsc --noEmit` | Monorepos, Node APIs, libraries prioritizing speed |

### Non-Negotiable `tsconfig.json` Compiler Flags
```json
{
  "compilerOptions": {
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "exactOptionalPropertyTypes": true,
    "noImplicitOverride": true,
    "noFallthroughCasesInSwitch": true,
    "noEmit": true
  }
}
```

### Recommended ESLint Plugins
- `typescript-eslint` (`strictTypeChecked` + `stylisticTypeChecked`)
- `eslint-plugin-react-hooks` (exhaustive deps & rules of hooks)
- `eslint-plugin-jsx-a11y` (WCAG keyboard/ARIA baseline)
- `@next/eslint-plugin-next` (App Router & image/font rules)
- `eslint-plugin-security` or Semgrep rules for sink detection (`dangerouslySetInnerHTML`, `eval`, dynamic `RegExp`)

### Standard CI Script Gate
```bash
pnpm lint
pnpm exec tsc --noEmit
pnpm exec prettier --check .
```

---

## 2. PHP 8.3+ & Laravel

| Tool | Role | Minimum Bar |
|---|---|---|
| **PHPStan** (with Larastan for Laravel) | Static type & contract analysis | Level 8 minimum (Level 9 / `max` for new greenfield services) |
| **Laravel Pint** or **PHP-CS-Fixer** | Formatting (PER-CS 2.0 / PSR-12) | Zero diff in CI (`--test` / `--dry-run`) |
| **Rector** | Safe automated upgrades & strictness rules | Dry-run in PRs; never mix large refactors with feature fixes |
| **Deptrac** | Architectural boundary enforcement | Block Domain → Infrastructure / Controller illegal imports |

### Standard CI Script Gate
```bash
vendor/bin/pint --test
vendor/bin/phpstan analyse --memory-limit=1G
```

---

## 3. SQL, Docker, Markdown & YAML

| Domain | Tool | Purpose |
|---|---|---|
| **SQL** | `sqlfluff` or `squawk` (Postgres migrations) | Catch table locks, unsafe `NOT NULL` adds, and style drift |
| **Dockerfiles** | `hadolint` | Enforce pinned versions, non-root users, minimal layers |
| **Shell scripts** | `shellcheck` + `shfmt` | Catch quoting bugs, unescaped expansions, POSIX issues |
| **PowerShell** | `PSScriptAnalyzer` | Enforce approved verbs, secure parameter handling, strict mode |
| **Markdown** | `markdownlint-cli2` | Clean headings, links, and code fence consistency |
| **GitHub Actions YAML** | `actionlint` | Catch invalid workflow expressions, permissions, and shell bugs |
| **Editor baseline** | `.editorconfig` | Enforce UTF-8, LF, indentation, and trailing newline |

---

## 4. Suppression Governance

- Never add `eslint-disable`, `@ts-ignore`, `@phpstan-ignore-next-line`, or `// biome-ignore` silently.
- Every inline suppression **must** specify the exact rule ID and a concise rationale (plus ticket/issue ID for temporary tech debt).
- Security rule suppressions require explicit security review approval in the PR.
