# Code Style & Static Analysis Standard

> **Scope:** Formatting, strict compiler/static-analysis baselines, function cohesion, and clean control flow across TypeScript/JS and PHP 8.3+.  
> **Rule:** Never argue style preferences in PR reviews — enforce formatting automatically with **Prettier/Biome** and **PHP-CS-Fixer/Pint**, and semantics with **ESLint/TypeScript** and **PHPStan/Psalm**.

---

## 1. TypeScript Strict Baseline (`tsconfig.json`)

Every TypeScript project/package MUST enable:

```json
{
  "compilerOptions": {
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "exactOptionalPropertyTypes": true,
    "noImplicitOverride": true,
    "noFallthroughCasesInSwitch": true,
    "noPropertyAccessFromIndexSignature": true,
    "useUnknownInCatchVariables": true,
    "verbatimModuleSyntax": true,
    "isolatedModules": true,
    "forceConsistentCasingInFileNames": true,
    "skipLibCheck": true
  }
}
```

### Non-Negotiable TS Rules
- **Zero `any`:** Use `unknown` + Zod/type-guard narrowing at external boundaries.
- **Zero non-null assertions (`foo!.bar`)** in production code unless preceded immediately by an explicit runtime guard or invariant check.
- **Zero `@ts-ignore`:** Use `@ts-expect-error -- TICKET-123: <reason>` only as a last resort when upstream types are demonstrably broken.
- **Exhaustive unions:** Assert completeness with `never` in `switch` default branches.
- **Explicit return types** on exported functions, public methods, and port interfaces.

---

## 2. PHP 8.3+ Strict Baseline

Every PHP source file MUST begin with:

```php
<?php

declare(strict_types=1);
```

- Native parameter, return, and property types on 100% of methods/properties (including `readonly` classes and promoted constructor properties).
- PHPStan **level 8 minimum** (`level: max` preferred for `Domain/` and `Application/`).
- PSR-12 / PER Coding Style 2.0 enforced via `pint` or `php-cs-fixer`.
- Use `match` expressions (exhaustive by default) instead of loose `switch`.
- Never use loose equality (`==` / `!=`); always strict (`===` / `!==`).

---

## 3. Structural & Cohesion Rules

| Metric | Target Guideline | Action When Exceeded |
|---|---|---|
| **Nesting depth** | <= 3 levels | Extract guard clauses / early returns |
| **Function length** | ~10–40 lines cohesive logic | Split into named cohesive steps if > 50–60 lines |
| **Parameter count** | <= 3 positional parameters | Introduce typed options/DTO object (`params: CreateInvoiceInput`) |
| **File length** | <= 300–400 lines (excluding tests/schemas) | Decompose by responsibility / sub-module |
| **Cyclomatic complexity** | <= 10 per function | Extract strategy map, lookup table, or guard clauses |
| **Imports** | Sorted, grouped (stdlib -> external -> internal -> relative), zero unused | Enforce via ESLint/Biome/PHP-CS-Fixer |

---

## 4. Control Flow & Readability Patterns

1. **Early returns (Guard Clauses):** Check invalid/edge cases first and exit early; keep the main happy path unindented.
2. **Prefer immutability:** `const` over `let`, `readonly` arrays/properties, pure transformations (`.map`/`.filter`) over in-place mutation of inputs.
3. **Explicit boolean conditions:** Write `if (items.length === 0)` rather than relying on truthy/falsy quirks (`if (!amount)` treats `0` as missing — classic money/quantity bug!).
4. **No nested ternaries:** Use `if/else`, helper function, or lookup map (`Record<Status, Label>`).
5. **Avoid clever one-liners:** Optimize for fast human comprehension during incident debugging at 2 AM.

---

## 5. Formatting Baseline

- **Indentation:** 2 spaces (TS/JS/JSON/YAML/MD), 4 spaces (PHP).
- **Line endings:** LF (`\n`) enforced via `.editorconfig` and `.gitattributes`.
- **Trailing commas:** `all` (clean minimal git diffs on multi-line edits).
- **Final newline:** Always.
- **Line width:** 100 chars (120 max for PHP/Markdown tables).

---

## 6. Verification Checklist

- [ ] Formatter check (`prettier --check` / `biome format` / `pint --test`) passes with zero diffs.
- [ ] Type checker (`tsc --noEmit` / `phpstan analyse`) passes at strict/level 8+ with zero suppressed errors.
- [ ] Linter enforces no `any`, no floating promises, no unused vars, no `console.log`, and strict equality.
- [ ] Zero truthy/falsy bugs on numeric `0` or empty-string edge cases in business logic.
- [ ] Diff contains zero unrelated formatting churn outside edited lines.
