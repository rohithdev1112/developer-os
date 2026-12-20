# React Native: Feature-First Folder Hierarchy

> **Purpose:** Clean Architecture feature-first directory structure inside `src/`, layer responsibilities, import boundary rules, and shared-kernel discipline.  
> **Companions:** [file-structure.md](./file-structure.md) (per-file naming & exports), [project-structure.md](./project-structure.md) (full repo/monorepo & native project layout).

---

## 1. Feature-First `src/` Hierarchy

Organize code by **business domain**, not technical file type. Type-grouped roots (`components/`, `screens/`, `hooks/` at top level) collapse as apps pass ~15 screens.

```text
src/
├── app/                         # Expo Router routes OR React Navigation root navigators (thin wrappers)
│   ├── _layout.tsx
│   ├── (auth)/
│   └── (app)/
│       └── (tabs)/
├── features/                    # Vertical business slices — isolated from sibling internals
│   ├── auth/
│   │   ├── api/                 # auth.api.ts, auth.queries.ts, auth.mutations.ts
│   │   ├── components/          # LoginForm.tsx, OAuthButtons.tsx
│   │   ├── hooks/               # useSessionGuard.ts
│   │   ├── model/               # auth.schema.ts, auth.types.ts, auth.store.ts
│   │   ├── screens/             # LoginScreen.tsx, MfaVerifyScreen.tsx
│   │   ├── __tests__/           # Unit & integration tests
│   │   └── index.ts             # Public boundary only
│   ├── orders/
│   └── billing/
├── shared/                      # Domain-agnostic infrastructure & design system
│   ├── api/                     # httpClient.ts, errors.ts, queryClient.ts
│   ├── auth/                    # tokenStorage.ts, session.ts (cross-feature session primitives)
│   ├── config/                  # env.ts (Zod-validated), featureFlags.ts
│   ├── db/                      # SQLite / WatermelonDB / MMKV adapters
│   ├── hooks/                   # useAppState.ts, useNetworkStatus.ts, useDebouncedValue.ts
│   ├── i18n/                    # Locales & translation setup
│   ├── observability/           # logger.ts, telemetry.ts, requestId.ts
│   ├── permissions/             # Camera, location, notification permission orchestrators
│   ├── theme/                   # Design tokens, runtime ThemeProvider (see theme.md / theming.md)
│   ├── ui/                      # Design-system primitives (Button, Text, Input, Sheet, ErrorBoundary)
│   └── utils/                   # Pure formatting, date, money (integer minor units) helpers
└── assets/                      # Static fonts, icons, Lottie/Rive, splash source
```

---

## 2. Unidirectional Dependency Matrix

Enforce import directions automatically via ESLint (`eslint-plugin-boundaries` or `no-restricted-imports`):

| From \ To | `app/` | `features/A` (public `index.ts`) | `features/A` (internals) | `features/B` (internals) | `shared/` |
|---|---|---|---|---|---|
| `app/` | Allowed | **Allowed** | Forbidden | Forbidden | **Allowed** |
| `features/A` | Forbidden | N/A | **Allowed** | **Forbidden** | **Allowed** |
| `shared/` | **Forbidden** | **Forbidden** | **Forbidden** | **Forbidden** | **Allowed** (no cycles) |

### Key Rule: Resolving Cross-Feature Coupling
- If `orders` needs a customer summary card from `customers`, import `CustomerBadge` through `@/features/customers` (`index.ts`) — or compose both inside an `app/` screen container.
- Never import `@/features/customers/model/customers.store` directly from `features/orders`.
- Promote code to `shared/` **only** when it is domain-agnostic and genuinely reused by 2+ features (Rule of Three for abstractions).

---

## 3. Thin Route / Thin Screen Rule

- **`app/` route files** handle strictly: route params parsing (validated via Zod), screen metadata/header config, auth guard inheritance, and rendering `<FeatureScreen />`. Target <= 40 lines.
- **`features/<domain>/screens/`** compose feature components, hooks, and screen-level ErrorBoundary/loading/empty states.
- **`features/<domain>/model/`** holds pure domain logic (validation schemas, state machines, price calculations in minor units) with zero React/RN imports so logic runs instantly under plain Jest/Vitest.

---

## 4. Path Aliases (`tsconfig.json` & Babel/Metro)

Configure a single root alias `@/* -> ./src/*` (avoid 12 redundant aliases like `@atoms/*`, `@molecules/*`). Keep `tsconfig.json` and bundler resolution in exact sync.

```json
{
  "compilerOptions": {
    "baseUrl": ".",
    "paths": {
      "@/*": ["src/*"]
    }
  }
}
```
