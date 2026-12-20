# TypeScript Standard (Strict 5.7+)

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [Standards Index](../../.ai/standards/README.md).  
> **Canonical Module 3 References:** [frontend/typescript.md](../../.ai/frontend/typescript.md), [rules/typescript.md](../../.ai/rules/typescript.md), [rules/coding.md](../../.ai/rules/coding.md), [rules/error-handling.md](../../.ai/rules/error-handling.md), [memory/forbidden-patterns.md](../../.ai/memory/forbidden-patterns.md).  
> **Scope:** Operational execution blueprint for strict compiler configuration, domain type modeling, runtime-boundary narrowing, React/Next.js typing, and zero-`any` engineering across frontend applications.

---

## 1. Folder Structure

```text
src/
├── types/
│   ├── brand.ts                  # Shared Brand<T, B> utility & core ID brands
│   ├── result.ts                 # Shared Result<T, E> & assertNever helpers
│   └── global.d.ts               # Minimal ambient module augmentations only
├── features/<domain>/
│   ├── types/                    # Domain-only types not derived from Zod
│   └── schemas/                  # Zod schemas exporting inferred DTO types
├── lib/
│   └── errors/                   # Typed error normalization (unknown -> AppError)
├── tsconfig.json                 # Strict baseline (shared across CI & IDE)
└── tsconfig.build.json           # Optional build-time config excluding tests only
```

- Shared DTO types `MUST` be inferred from runtime schemas (`schemas/`) or generated OpenAPI contracts — never hand-duplicated in parallel `.d.ts` files.
- `src/types/global.d.ts` `MUST` contain only unavoidable ambient augmentations, never domain models.
- Domain-specific branded IDs and unions `SHOULD` remain colocated inside their owning feature unless shared across 3+ features.
- Test files `MUST` be typechecked by `tsc --noEmit` alongside production source so mocks never silently drift.

## 2. Naming Convention

| Artifact | Convention | Example |
|---|---|---|
| Type alias / interface | `PascalCase` (no `I` prefix) | `InvoiceSummary`, `ActionResult` |
| Branded domain primitive | `PascalCase` semantic noun | `TenantId`, `UserId`, `MinorUnitAmount` |
| Generic type parameter | `T` + descriptive noun | `TItem`, `TData`, `TError` |
| Const enum-replacement map | `UPPER_SNAKE_CASE` + `as const` | `INVOICE_STATUS` |
| Union derived from const map | `PascalCase` singular | `InvoiceStatus` |
| Type guard predicate | `is<Condition>` / `has<Property>` | `isApiError`, `hasPermission` |
| Exhaustiveness helper | `assertNever` | `assertNever` |
| Type-only imports/exports | Mandatory `import type` / `export type` | `verbatimModuleSyntax: true` |

- TypeScript `enum` `MUST NOT` be used in frontend or shared packages; use `as const` objects with derived union types for erasable syntax compatibility.
- Use `type` for unions, intersections, mapped utilities, and React props; reserve `interface` solely for declaration merging or explicit class `implements` contracts.

## 3. Architecture

- **Mandatory strict `tsconfig.json` flags:** Every frontend repository `MUST` enable `strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `noImplicitOverride`, `noFallthroughCasesInSwitch`, `noPropertyAccessFromIndexSignature`, `verbatimModuleSyntax`, `isolatedModules`, and `noEmit`. Lowering compiler flags to silence errors `MUST NOT` occur.
- **Discriminated unions over boolean bags:** Mutually exclusive states (async views, mutations, wizards, API results) `MUST` be modeled as tagged unions with a literal `status`/`ok`/`kind` discriminant rather than multiple optional properties or independent booleans.
- **Branded domain primitives:** Cross-entity identifiers (`TenantId`, `UserId`, `InvoiceId`) and integer monetary amounts (`MinorUnitAmount`) `MUST` use branded types created exclusively at validated trust boundaries (Zod transforms or constructor guards) to prevent positional argument swaps.
- **Exhaustive branching:** Every `switch` over a discriminated union `MUST` terminate with an `assertNever` check so adding a new variant fails compilation across every unhandled call site.
- **Immutability by default:** DTOs, props, hook return objects, and shared state contracts `SHOULD` be marked `readonly` / `ReadonlyArray<T>`. Exported module-level config maps `MUST` use `as const`.
- **Trust-boundary typing:** Every external payload (HTTP JSON, `searchParams`, Web Storage, `postMessage`, WebSocket frames, env vars, `catch` bindings) `MUST` enter typed as `unknown` and be narrowed via Zod or verified type predicates before access.
- **React typing rules:** `React.FC` `MUST NOT` be used; type props directly on the function signature. Extend native elements with `ComponentProps<'tag'>` and explicitly `Omit` conflicting keys before intersecting. Use `ReactNode` for `children`. Avoid heavy polymorphic generic wrappers that degrade `tsc` latency.
- **Dynamic dictionary hygiene:** Use `Map<K, V>` instead of plain `Record<string, V>` for arbitrary user-keyed lookups or frequent mutations (enforces explicit `undefined` handling and avoids prototype-pollution keys).
- **Generic restraint:** Keep generics constrained (`extends`) and minimal. Deeply recursive conditional types `MUST NOT` appear in application code.

## 4. Security Rules

- **Zero unsafe assertions at boundaries:** Casting unvalidated JSON (`as UserDto`), double-casting (`as unknown as T`), or non-null assertions (`value!.id`) on external/optional data `MUST NOT` appear in production code.
- **Zero `any` escape hatch:** `any` `MUST NOT` be used in production paths; strict `unknown` narrowing is mandatory so missing properties or unexpected types fail closed rather than causing runtime injection/logic bugs.
- **Honest type predicates:** Type guard functions (`x is T`) `MUST` verify every structural invariant required by `T` at runtime — never cast inside a predicate without checking.
- **Prototype-pollution prevention:** Arbitrary dynamic string keys `MUST` be accessed via `Map` or `Object.hasOwn()` checks — never blind bracket mutation on plain objects with untrusted keys.
- **Currency & precision safety:** Money, tax, discount, and balance types `MUST` model integer minor units or fixed-precision decimal strings — never raw IEEE-754 floating-point numbers disguised as `number`.
- **Error-handling type safety:** Every `catch` block `MUST` type the caught value as `unknown` and pass it through a central error normalizer so attacker-controlled or non-`Error` throws cannot crash handlers or leak raw internals.
- **Suppression governance:** `@ts-ignore` and `@ts-nocheck` `MUST NOT` exist in `src/`. Any unavoidable `@ts-expect-error` `MUST` carry a linked ticket ID and rationale, and requires an ADR waiver for security-sensitive modules per [base-contract.md](../../.ai/standards/base-contract.md).

## 5. Performance Rules

- **Fast compilation & IDE responsiveness:** Enable `incremental: true` where supported and `skipLibCheck: true` (while vetting third-party `.d.ts` quality). Keep `include`/`exclude` tightly scoped to skip `dist/`, `.next/`, `coverage/`, and generated outputs.
- **Type-only import erasure:** `verbatimModuleSyntax: true` `MUST` remain active so bundlers never retain dead runtime references from type imports.
- **Avoid type-level bloat:** Prefer built-in utilities (`Pick`, `Omit`, `Partial`, `Record`, `Readonly`, `ReturnType`) and flat explicit DTOs over deep recursive mapped/conditional types or giant polymorphic `as` generics.
- **Schema-once compilation:** Derive DTO types from Zod/OpenAPI definitions instead of duplicating massive type hierarchies that slow down `tsc` and drift from runtime code.
- **Era-compatible emit:** Keep code compatible with `isolatedModules` and `erasableSyntaxOnly` (no `enum`, namespaces, or parameter properties) for fast SWC/esbuild/Node strip-types tooling.

## 6. Testing Rules

| Check | Tooling | Gate Requirement |
|---|---|---|
| Full typecheck (src + tests) | `tsc --noEmit` | Zero errors in CI |
| Static type anti-patterns | ESLint (`@typescript-eslint/*`) | Zero `no-explicit-any`, `no-non-null-assertion`, `no-unsafe-*`, `consistent-type-imports` violations |
| Type-level contracts | Vitest `expectTypeOf` | Critical discriminated unions, branded constructors, and public generic utilities |
| Runtime guard accuracy | Vitest | Branded parsers, `assertNever`, `catch (unknown)` normalizer, and type predicates tested with malformed inputs |

- Unit tests `SHOULD` avoid `as any` mocks; construct typed test builders/factories matching real DTOs so contract changes break tests immediately.
- TypeScript tests `MUST` cover `undefined`/missing key edge cases exposed by `noUncheckedIndexedAccess` and `exactOptionalPropertyTypes`.

## 7. Code Review Checklist

- [ ] `tsconfig.json` keeps all required strict flags enabled without local overrides.
- [ ] Zero `any`, `as unknown as T`, non-null assertions (`!`), `@ts-ignore`, or `@ts-nocheck` in `src/`.
- [ ] All external inputs (`fetch`, `searchParams`, storage, `postMessage`, env, `catch`) enter as `unknown` and narrow safely.
- [ ] Mutually exclusive states modeled with discriminated unions and exhaustive `assertNever` switches.
- [ ] Branded types applied to cross-entity IDs and minor-unit monetary values where confusion is risky.
- [ ] `import type` / `export type` used consistently; no TypeScript `enum` declarations.
- [ ] `React.FC` absent; native element extensions properly `Omit` conflicting keys.
- [ ] Dynamic arbitrary-key lookups use `Map` rather than unguarded plain object indexing.
- [ ] `tsc --noEmit` passes across both source and test files.

## 8. Common Mistakes

| Mistake | Impact | Required Fix |
|---|---|---|
| Casting `await res.json() as DTO` | Zero runtime check; crashes on API drift | Validate with Zod schema at boundary |
| Typing `catch (err: any)` | Crashes when non-`Error` value is thrown | Use `catch (err: unknown)` + central normalizer |
| Using `enum` in shared/Next.js modules | Breaks `erasableSyntaxOnly` and emit expectations | Use `as const` map + derived union type |
| Optional-property bags (`loading?`, `error?`, `data?`) | Permits impossible UI states | Model with discriminated union |
| Passing explicit `undefined` under `exactOptionalPropertyTypes` | Type error or subtle prop overwrite | Widen prop intentionally or omit key conditionally |
| Using plain `{}` with user-supplied keys | Prototype pollution & unsafe indexing | Use `Map` or validate keys with `Object.hasOwn` |
| Weakening `tsconfig.json` to finish a migration | Spreads untyped bugs repo-wide | Keep strict flags on; narrow cleanly at edges |
| Using `React.FC` everywhere | Legacy implicit conventions and awkward generics | Type props directly on function declaration |

## 9. AI Instructions

1. **Ground against `tsconfig.json`:** Inspect actual compiler flags before writing code so generated types pass `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, and `verbatimModuleSyntax` on the first pass.
2. **Never emit shortcuts:** `MUST NOT` write `any`, `@ts-ignore`, `as unknown as T`, or unvalidated `as DTO` casts to silence compiler errors — fix the underlying type model or add boundary validation.
3. **Model state tightly:** Prefer discriminated unions, `readonly` properties, `as const` maps, and branded IDs/money types over loose objects.
4. **Reuse canonical types:** Check feature `schemas/` and `src/types/` before creating duplicate DTO interfaces.
5. **Verify empirically:** Execute `tsc --noEmit` and ESLint type-aware checks after edits; fix root causes rather than adding inline suppressions.
6. **Document unavoidable waivers:** Any `@ts-expect-error` requires an explicit ticket reference and concise explanation of why upstream types block clean resolution.

## 10. Production Checklist

- [ ] `tsc --noEmit` exits `0` across application source, scripts, and tests.
- [ ] Type-aware ESLint rules (`no-explicit-any`, `no-floating-promises`, `no-misused-promises`, `no-unsafe-*`) pass in CI.
- [ ] Zero `@ts-ignore` / `@ts-nocheck` occurrences; every `@ts-expect-error` has a tracked ticket and valid justification.
- [ ] Build configs do not skip typechecking (`ignoreBuildErrors` disabled).
- [ ] All trust boundaries parse `unknown` inputs via runtime schemas before exposing typed DTOs.
- [ ] Branded types protect multi-tenant IDs and financial minor-unit amounts in core modules.
- [ ] Third-party `.d.ts` gaps tracked via explicit minimal augmentation files with zero global pollution.
- [ ] CI verifies `isolatedModules` and `verbatimModuleSyntax` compatibility.
