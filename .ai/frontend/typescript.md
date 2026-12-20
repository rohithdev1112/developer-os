# Frontend TypeScript Standards

> **Scope:** Strict TypeScript 5.7+ configuration, type modeling, narrowing, generics, React/Next.js typing, and runtime-boundary validation rules for production web applications.  
> **Companion:** [react-standards.md](./react-standards.md), [api-layer.md](./api-layer.md), [forms.md](./forms.md), [../memory/forbidden-patterns.md](../memory/forbidden-patterns.md).

---

## 1. Non-Negotiable `tsconfig.json` Baseline

Every frontend repository must enforce maximum strictness:

```json
{
  "compilerOptions": {
    "target": "ES2022",
    "lib": ["dom", "dom.iterable", "ES2023"],
    "module": "ESNext",
    "moduleResolution": "bundler",
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "exactOptionalPropertyTypes": true,
    "noImplicitOverride": true,
    "noFallthroughCasesInSwitch": true,
    "noPropertyAccessFromIndexSignature": true,
    "verbatimModuleSyntax": true,
    "isolatedModules": true,
    "noEmit": true,
    "skipLibCheck": true
  }
}
```

- `verbatimModuleSyntax: true` enforces `import type` / `export type` so bundlers never retain type-only imports.
- `noUncheckedIndexedAccess: true` forces explicit undefined handling on array indexing and record lookups.
- `exactOptionalPropertyTypes: true` distinguishes `{ a?: string }` (key omitted) from `{ a?: string | undefined }` (explicit `undefined` allowed).
- Never lower compiler flags to silence migration errors; use explicit boundary types or tracked remediation.

---

## 2. Type Modeling Standards

### 2.1 Discriminated Unions Over Optional Bags
Model mutually exclusive states with discriminated unions rather than optional properties and boolean flags.

```ts
export type AsyncViewState<T, E = string> =
  | { readonly status: 'idle' }
  | { readonly status: 'loading' }
  | { readonly status: 'error'; readonly error: E }
  | { readonly status: 'success'; readonly data: T };
```

### 2.2 Branded Types for Domain Identifiers & Money
Prevent accidental parameter swaps (`tenantId` passed where `userId` is expected, or raw floats passed as money):

```ts
declare const __brand: unique symbol;
export type Brand<T, B extends string> = T & { readonly [__brand]: B };

export type TenantId = Brand<string, 'TenantId'>;
export type UserId = Brand<string, 'UserId'>;
export type MinorUnitAmount = Brand<number, 'MinorUnitAmount'>; // integer cents/paise only
```

Use Zod transforms or explicit constructor guards to produce branded values at trust boundaries.

### 2.3 Exhaustiveness Checking
Every `switch` on a union or enum must enforce compile-time exhaustiveness via `never`:

```ts
export function assertNever(value: never, context = 'Unhandled variant'): never {
  throw new Error(`${context}: ${JSON.stringify(value)}`);
}
```

### 2.4 `type` vs. `interface` and Enums
- Prefer **const objects (`as const`) + union types** over TypeScript `enum` (avoids runtime emit quirks and nominal assignment surprises).
- Use `type` for unions, intersections, mapped/utility types, and React component props. Use `interface` only when declaration merging or explicit class `implements` contracts are needed.
- Mark DTOs, state objects, and props `readonly` where mutation is forbidden.

```ts
export const INVOICE_STATUS = {
  DRAFT: 'draft',
  ISSUED: 'issued',
  PAID: 'paid',
  VOID: 'void',
} as const;

export type InvoiceStatus = (typeof INVOICE_STATUS)[keyof typeof INVOICE_STATUS];
```

---

## 3. Trust-Boundary Narrowing (Zero `any`)

TypeScript types are **erased at runtime**. All external data—HTTP JSON, `searchParams`, `localStorage` preferences, `postMessage`, URL hashes, WebSocket frames, env vars, and `catch` errors—enters typed as `unknown` and **must** be narrowed via Zod schemas or type predicates before use.

| Source | Forbidden | Required |
|---|---|---|
| JSON API response | `await res.json() as User[]` | `UserSchema.array().parse(await res.json())` |
| Error in `catch (err)` | `catch (err: any) { err.message }` | `catch (err: unknown) { normalizeError(err) }` |
| Dynamic key lookup | `obj[key]` assuming defined | `Map.get(key)` or check `!== undefined` |
| Missing/partial type | `user as AdminUser` | Runtime discriminator check / type guard |
| Suppressing compiler | `@ts-ignore` | Fix root cause, or `@ts-expect-error -- TICKET-123: reason` |

### Type Predicate Safety
Only write `x is Foo` when the predicate genuinely checks all invariants required by `Foo`. Never cast blindly inside a predicate.

---

## 4. React & Component Typing Rules

- **Do not use `React.FC`.** Type props directly on the function signature (`export function Card({ title }: CardProps)`).
- Use `ComponentProps<'button'>` / `ComponentPropsWithoutRef` when extending native elements, and `Omit` conflicting custom props explicitly before intersecting.
- Prefer `ReactNode` for renderable `children` props, `ReactElement` only when cloning or inspecting element structure.
- Type polymorphic `as` / `render` props sparingly—prefer composition (`asChild` via Radix `Slot` or explicit render prop) to avoid exploding generic inference costs and slow `tsc`.
- Use `useRef<HTMLInputElement>(null)` for DOM refs and `useRef<number | null>(null)` for mutable timer/handle refs.

---

## 5. Generic & Utility Type Discipline

- Keep generic type parameters meaningful (`TItem`, `TData`, `TError`) and constrained (`extends`) where callers depend on properties.
- Prefer built-in utilities (`Pick`, `Omit`, `Partial`, `Required`, `Record`, `Readonly`, `ReturnType`, `Parameters`, `Awaited`, `NoInfer`) over duplicating shapes.
- Avoid deep recursive conditional types in application code; they degrade IDE latency and `tsc` memory.
- Remember: `Record<string, T>` with `noUncheckedIndexedAccess` yields `T | undefined` on lookup—use `new Map()` for dynamic dictionaries that are frequently mutated or queried with arbitrary keys (also prevents prototype-pollution key issues like `__proto__` or `constructor`).

---

## 6. Anti-Patterns (Review Rejections)

- Any occurrence of `any`, `as unknown as T` double-casts (except narrowly justified test mocks), or non-null assertions (`value!.id`) in production paths.
- Casting unvalidated API payloads (`as InvoiceDto`) instead of parsing with a schema or generated OpenAPI validator.
- Exporting mutable module-level objects without `readonly` / `as const`.
- `// @ts-nocheck` or `// @ts-ignore` anywhere in `src/`.
- Using TypeScript `enum` in shared client/server packages compiled with `isolatedModules` or `erasableSyntaxOnly` (Node 22 strip-types compatibility).
- Passing `undefined` to optional props under `exactOptionalPropertyTypes` without explicitly widening the prop type or conditionally spreading.
