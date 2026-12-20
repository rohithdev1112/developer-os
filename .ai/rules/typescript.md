# Rule: TypeScript Standards

> **Scope:** All `.ts`, `.tsx`, `.mts`, `.cts` files. Baseline compiler config: [tsconfig.base.json](../../tsconfig.base.json).  
> **Target:** TypeScript 5.7+ with full strictness enabled.

---

## 1. Required Compiler Flags (`MUST`)

Projects extending `tsconfig.base.json` must preserve these invariants:

```json
{
  "compilerOptions": {
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "exactOptionalPropertyTypes": true,
    "noImplicitOverride": true,
    "noImplicitReturns": true,
    "noFallthroughCasesInSwitch": true,
    "noUnusedLocals": true,
    "noUnusedParameters": true,
    "useUnknownInCatchVariables": true,
    "verbatimModuleSyntax": true,
    "isolatedModules": true,
    "esModuleInterop": false
  }
}
```

---

## 2. DO / DON'T Matrix

| Rule | DO | DON'T |
|---|---|---|
| Unknown boundaries | Type external data as `unknown` and parse via Zod/Valibot | Use `any` or cast `res.json() as User` |
| Type imports | `import type { User } from "./user.js";` (`verbatimModuleSyntax`) | Mix value and type imports without `type` |
| Optional properties | `{ phone?: string }` with explicit omit vs `string \| undefined` | Silence `exactOptionalPropertyTypes` with `as` |
| Array/record indexing | Narrow `const item = arr[0]; if (!item) return;` | Use non-null assertion `arr[0]!` blindly |
| Exhaustiveness | Use `switch` with `assertNever(x)` helper | Omit `default` branch on discriminated unions |
| Enums | Prefer `as const` objects + union types or literal unions | Use runtime TS `enum` (breaks erasable syntax & tree-shaking) |
| Error variables | `catch (err: unknown)` and narrow with `instanceof` / type guard | `catch (err: any)` |
| Branded IDs | Brand `TenantId`, `UserId`, `InvoiceId` to stop ID swaps | Pass raw `string` for 4 adjacent ID parameters |
| Assertions | Write type predicates (`isRecord`) or runtime parsers | Use `as unknown as Foo` double casts |

---

## 3. Canonical Patterns

### Discriminated Unions + Exhaustive Matching
```ts
export type Result<T, E extends Error = Error> =
  | { readonly ok: true; readonly value: T }
  | { readonly ok: false; readonly error: E };

export function assertNever(value: never, context = "Unhandled variant"): never {
  throw new Error(`${context}: ${JSON.stringify(value)}`);
}

export type PaymentStatus = "pending" | "authorized" | "captured" | "failed" | "refunded";

export function isTerminalStatus(status: PaymentStatus): boolean {
  switch (status) {
    case "captured":
    case "failed":
    case "refunded":
      return true;
    case "pending":
    case "authorized":
      return false;
    default:
      return assertNever(status, "Unknown PaymentStatus");
  }
}
```

### Branded Domain Identifiers (Zero Cross-Entity Swaps)
```ts
declare const brand: unique symbol;
export type Brand<T, B extends string> = T & { readonly [brand]: B };

export type TenantId = Brand<string, "TenantId">;
export type InvoiceId = Brand<string, "InvoiceId">;
export type MinorUnits = Brand<number, "MinorUnits">; // safe integer cents/paise

export function asTenantId(value: string): TenantId {
  if (value.trim().length === 0) {
    throw new RangeError("TenantId must be a non-empty string");
  }
  return value as TenantId;
}
```

### Schema-First Runtime Validation (Single Source of Truth)
```ts
import { z } from "zod";

export const CreateCustomerSchema = z
  .object({
    email: z.string().trim().email().max(254),
    legalName: z.string().trim().min(1).max(200),
    taxId: z.string().trim().max(64).optional(),
  })
  .strict();

export type CreateCustomerInput = z.infer<typeof CreateCustomerSchema>;
```

---

## 4. Anti-Patterns (`MUST NOT`)
- `@ts-ignore` (forbidden). If an upstream type bug genuinely blocks compilation, use `@ts-expect-error` with an issue link and explanation — it automatically errors once fixed.
- Overly clever recursive conditional types in app code that bloat `tsc` check times beyond practical limits.
- Exporting `type` barrels (`export *`) that obscure module ownership and defeat tree-shaking.
- Using `Function`, `Object`, `{}` as types (`{}` matches every non-nullish value, not "empty object"). Use `Record<string, unknown>` or `unknown`.

---

## 5. Verification Gate
- `tsc --noEmit` (zero errors across app + test tsconfigs).
- ESLint `@typescript-eslint/no-explicit-any`, `no-floating-promises`, `no-misused-promises`, `consistent-type-imports` all set to `error`.
