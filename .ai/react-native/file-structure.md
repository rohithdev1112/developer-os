# React Native: Per-File Naming & Module Export Rules

> **Purpose:** Strict conventions for individual file naming, suffix taxonomy, component/hook/module anatomy, colocation rules, and barrel export safety.  
> **Companions:** [folder-structure.md](./folder-structure.md) (feature-first folder hierarchy), [project-structure.md](./project-structure.md) (full repo/monorepo & native project layout).

---

## 1. File Naming Matrix

Choose one unambiguous naming convention per artifact type and enforce it with ESLint (`eslint-plugin-check-file` / `unicorn/filename-case`):

| Artifact Type | Convention | Example |
|---|---|---|
| React Component (UI) | `PascalCase.tsx` | `InvoiceSummaryCard.tsx` |
| Screen Component | `PascalCaseScreen.tsx` | `CheckoutReviewScreen.tsx` |
| Expo Router Route File | Framework-mandated lowercase/brackets | `app/(tabs)/orders/[orderId].tsx` |
| Custom Hook | `useCamelCase.ts` | `useDebouncedSearch.ts` |
| Feature API Module | `<domain>.api.ts` | `orders.api.ts` |
| TanStack Query Hooks | `<domain>.queries.ts` / `<domain>.mutations.ts` | `orders.queries.ts` |
| Domain / Zod Schemas | `<domain>.schema.ts` | `orders.schema.ts` |
| Pure Types / DTOs | `<domain>.types.ts` | `orders.types.ts` |
| Zustand Store | `<domain>.store.ts` | `cart.store.ts` |
| Pure Domain Utils | `<name>.ts` (kebab or camel; pick one repo-wide) | `formatCurrency.ts` |
| Platform Split File | `<Name>.ios.tsx` / `<Name>.android.tsx` | `BiometricPrompt.ios.tsx` |
| Theme / Styles Module | `<Name>.styles.ts` | `InvoiceCard.styles.ts` |
| Unit / Component Test | `<File>.test.ts(x)` colocated or `__tests__/` | `useDebouncedSearch.test.ts` |
| Maestro E2E Flow | `<nn>-<flow-name>.yaml` | `01-login-and-checkout.yaml` |
| Constants / Enums | `<domain>.constants.ts` | `billing.constants.ts` |

---

## 2. Export Rules (Zero Barrel Cycles)

- **Prefer named exports** for components, hooks, stores, and utilities. Default exports are allowed **only** where required by the framework (Expo Router route files, `app.config.ts`, lazy `React.lazy()` targets).
- **One primary component per file.** Co-locate trivial private subcomponents (< 30 lines, single caller) inside the same file; extract reusable or stateful ones into siblings.
- **No wildcard re-exports (`export * from ...`) across feature boundaries.** Wildcard barrels break Metro tree-shaking, hide circular dependencies, and inflate startup parse cost on Hermes.
- **Explicit public API barrel per feature (`index.ts`):** Export only what other features or `app/` routes are allowed to import. Internal helpers, raw API clients, and private subcomponents remain unexported.
- **Avoid circular imports:** Enforce `import/no-cycle` (`maxDepth: 3`) in ESLint. A cycle between stores, theme tokens, and screens causes runtime `undefined` imports under Hermes `inlineRequires`.

```ts
// features/orders/index.ts — explicit, minimal public surface
export { OrderListScreen } from './screens/OrderListScreen';
export { OrderDetailScreen } from './screens/OrderDetailScreen';
export { useOrderSummary } from './api/orders.queries';
export type { Order, OrderStatus } from './model/orders.types';
```

---

## 3. Recommended File Anatomy Order

Keep every `.tsx` file predictable for rapid code review:

1. Imports grouped: React / RN core → third-party packages → `@/shared/*` → feature-internal relative imports → `import type` last.
2. Public Props interface (`export interface FooProps { ... }`).
3. Pure file-scoped constants / static config (outside render so references remain stable).
4. Component function (named export).
   - Hooks in deterministic order: navigation/route → stores/context → server queries → local state/refs → memo/callbacks → effects.
   - Early returns for loading / error / empty states.
   - Main JSX render.
5. Small file-private helper components (if tightly coupled).
6. Static `StyleSheet.create(...)` or token style factory at bottom.

---

## 4. Platform-Specific File Splitting Rules

Use `.ios.tsx` / `.android.tsx` **only** when platform divergence exceeds ~15 lines or pulls platform-exclusive native modules. For minor spacing/elevation tweaks, keep a single file with `Platform.select(...)` so shared business logic never drifts between OS implementations. Always maintain identical exported TypeScript signatures across `.ios`, `.android`, and optional `.d.ts`/fallback files.

---

## 5. Size & Cohesion Budgets

- Screen orchestrators: target **<= 200 lines** (delegate queries to hooks, UI blocks to feature components).
- Reusable components: target **<= 150 lines**.
- Pure utility modules: cohesive single topic; split when unrelated helpers accumulate.
- Never commit `*.old.ts`, `*.bak.tsx`, `temp.ts`, or commented-out alternative implementations.
