# Zustand Standard (v5+)

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [Standards Index](../../.ai/standards/README.md).  
> **Canonical Module 3 References:** [state-management.md](../../.ai/frontend/state-management.md), [auth-client.md](../../.ai/frontend/auth-client.md), [security-frontend.md](../../.ai/frontend/security-frontend.md), [react-standards.md](../../.ai/frontend/react-standards.md), [rules/clean-code.md](../../.ai/rules/clean-code.md).  
> **Scope:** Operational execution blueprint for Zustand client-only state stores covering state boundaries, SSR/Next.js safety, atomic selector discipline, persistence rules, tenant reset hygiene, and testing.

---

## 1. Folder Structure

```text
src/
├── stores/
│   ├── store-reset.ts            # Central registry clearing tenant/user-scoped stores on logout
│   └── workspace-ui.store.ts     # Rare truly global client-only UI preferences (sidebar, palette)
└── features/<domain>/
    ├── stores/
    │   ├── <feature>.store.ts    # Feature-scoped client store (or factory for SSR/instance scope)
    │   └── <feature>.selectors.ts# Pure derived selectors (reused across components)
    ├── components/               # Consumers subscribing strictly via atomic selectors
    └── __tests__/                # Unit tests resetting store state cleanly between cases
```

- Stores `MUST` be colocated inside `src/features/<domain>/stores/` unless genuinely shared across 3+ unrelated features (Rule of Three).
- Multi-instance or SSR-seeded stores `MUST` export a store **creator factory** paired with a React Context Provider rather than a module-level singleton.
- Only pure client-only state belongs in `stores/`. Server caches, URL filters, and form values `MUST NOT` live in Zustand per [state-management.md](../../.ai/frontend/state-management.md).

## 2. Naming Convention

| Artifact | Convention | Example |
|---|---|---|
| Store file | `<scope>.store.ts` | `canvas-editor.store.ts` |
| Selector module | `<scope>.selectors.ts` | `canvas-editor.selectors.ts` |
| Singleton hook | `use<Scope>Store` | `useWorkspaceUiStore` |
| Factory function (SSR/scoped) | `create<Scope>Store` | `createFilterDrawerStore` |
| Context provider & hook | `<Scope>StoreProvider` / `use<Scope>Store` | `CanvasStoreProvider` |
| State type | `<Scope>State` | `WorkspaceUiState` |
| Actions | Verb-first imperative methods | `toggleSidebar`, `setCommandPaletteOpen`, `reset` |
| Persisted storage key | `<app>:<scope>:v<N>` | `devos:workspace-ui:v1` |

- Action names `MUST` describe domain transitions (`resetDraft`, `selectTool`) rather than raw generic setters (`setState`, `update`).
- Persisted storage keys `MUST` include an explicit schema version suffix or `version` field in middleware config.

## 3. Architecture

- **Strict eligibility gate:** Before creating a Zustand store, confirm the state is **NOT** (a) server state (use RSC / TanStack Query), (b) shareable/bookmarkable navigation state (use URL `searchParams`), (c) form state (use React Hook Form / `useActionState`), or (d) local subtree UI state (use `useState`/`useReducer`).
- **Slice & size discipline:** Each store `MUST` govern one cohesive domain concern. Monolithic global "app stores" combining unrelated auth, notifications, modals, and filters `MUST NOT` be created.
- **Explicit actions & immutability:** State updates `MUST` be immutable and encapsulated inside store actions. External code `MUST NOT` mutate store properties directly or bypass actions via `setState` patches scattered across components.
- **Atomic selector subscriptions:** Consumers `MUST` subscribe to minimal atomic slices (or `useShallow` when returning a small derived object/tuple). Calling the store hook without a selector (`useStore()`) `MUST NOT` occur.
- **Pure derived selectors:** Computed values (`selectedCount`, `canUndo`, `totalSelected`) `MUST` be derived via pure selector functions rather than duplicated inside stored state.
- **SSR & Next.js isolation:** Module-level Zustand singletons `MUST NOT` be read or mutated during server rendering. Client-only stores seeded with server props `MUST` instantiate per tree inside a Client Provider using `useRef` lazy initialization.
- **Mandatory `reset()` contract:** Every user- or tenant-scoped store `MUST` implement a `reset()` action returning exact initial state and register with `src/stores/store-reset.ts`.
- **High-frequency updates:** Canvas, timeline, or drag coordinates `SHOULD` use `subscribeWithSelector` or transient subscriptions to update imperative refs/canvas outside React render loops.
- **Complex transitions:** Multi-step interdependent workflows requiring strict finite transitions `SHOULD` use discriminated union state or Immer middleware — avoid boolean flags (`isOpening`, `isClosing`, `hasStarted`).

## 4. Security Rules

- **Zero secrets or tokens:** JWTs, access/refresh tokens, API keys, CSRF tokens, session IDs, passwords, and encryption keys `MUST NOT` reside in Zustand state or persisted browser storage per [auth-client.md](../../.ai/frontend/auth-client.md) and [security/sessions.md](../../.ai/security/sessions.md).
- **Zero authoritative authz state:** Client store role/permission flags `MUST` be treated strictly as UX display hints — never as an authorization boundary.
- **Persistence allowlist:** `persist` middleware `MUST` store only non-sensitive UX preferences (sidebar collapsed, table column visibility, theme, dismissed hints) via an explicit `partialize` allowlist. Customer records, PII, financial totals, and draft card/ID data `MUST NOT` be persisted to `localStorage`/`sessionStorage`.
- **Safe storage validation:** Persisted payloads `MUST` specify `version`, implement `migrate` (or safe fallback reset on version mismatch), and validate rehydrated data with Zod so tampered or corrupted storage fails closed to initial defaults.
- **Storage exception resilience:** Web Storage access `MUST` wrap or handle quota/private-browsing exceptions gracefully without crashing the application.
- **Cross-tenant bleed prevention:** Sign-out and tenant switch handlers `MUST` invoke `resetAllScopedStores()` synchronously so Tenant A UI state, selected IDs, or drafts never appear for Tenant B.
- **DevTools safety:** Redux DevTools middleware `MUST` be disabled or stripped in production builds to prevent exposing internal state transitions.

## 5. Performance Rules

- **Selector precision:** Subscribe to primitive leaf fields (`s => s.isOpen`) whenever possible; when returning a newly constructed object/array from a selector, wrap in `useShallow` (Zustand v5) to prevent infinite/redundant re-renders.
- **Stable actions:** Export or select action methods cleanly; keep action references stable across state updates so write-only consumer components never re-render when unrelated fields change.
- **No heavy derivation inside unmemoized selectors:** Expensive filtering/sorting/aggregation over large arrays `MUST` be memoized or moved outside per-render selectors.
- **Transient subscriptions for 60fps UI:** Scroll, pointer drag, audio scrub, or WebGL control values `SHOULD` subscribe via `store.subscribe(selector, listener)` without triggering React component reconciliation on every frame.
- **Avoid unnecessary persistence churn:** Debounce or throttle frequent `persist` writes (e.g., panel resizing drag) so synchronous `localStorage.setItem` never blocks main-thread frame budgets.
- **Keep stores lean:** Storing large raw API payloads or full tables in Zustand inflates memory and slows shallow diffs — delegate remote collections to TanStack Query.

## 6. Testing Rules

| Scope | Tooling | Mandatory Coverage |
|---|---|---|
| Store actions & invariants | Vitest | Initial state, every transition action, invalid/edge transitions, `reset()` restores exact baseline |
| Derived selectors | Vitest | Pure selector outputs on empty, single, and boundary collections |
| Persisted rehydration | Vitest | Valid payload restores, corrupted JSON or outdated `version` falls back safely, `partialize` excludes sensitive fields |
| Multi-tenant reset | Vitest / Playwright | Switching tenant or signing out clears all registered scoped stores |
| Component subscription | Vitest + RTL | Component reflects action updates and isolates unrelated slice updates |

- Every unit test suite `MUST` reset store state in `beforeEach`/`afterEach` so test ordering never leaks state.
- SSR-scoped factory stores `SHOULD` test independent concurrent instances to prove zero shared mutable leakage.

## 7. Code Review Checklist

- [ ] State genuinely belongs in Zustand (not server cache, URL params, form state, or local `useState`).
- [ ] Every consumer uses an atomic selector or `useShallow` — zero bare `useStore()` calls.
- [ ] Derived values computed via pure selectors, not duplicated in store state.
- [ ] Zero auth tokens, secrets, PII, or financial totals stored or persisted.
- [ ] `persist` middleware uses explicit `partialize`, `version`, Zod validation on rehydrate, and error-safe storage handling.
- [ ] Tenant/user-scoped stores implement `reset()` and register in `store-reset.ts`.
- [ ] SSR/Next.js components do not share mutable module-level stores on the server.
- [ ] DevTools middleware disabled in production.
- [ ] Store tests reset cleanly between runs and verify `reset()` + corruption fallback.

## 8. Common Mistakes

| Mistake | Impact | Required Fix |
|---|---|---|
| Calling `useWorkspaceStore()` with no selector | Component re-renders on every store mutation | Select atomic leaf field or use `useShallow` |
| Copying TanStack Query / RSC data into Zustand | Stale duplicated cache, invalidation nightmares | Keep server state strictly in RSC / TanStack Query |
| Persisting tokens or user records in `localStorage` | XSS exfiltration, privacy/compliance breach | Use HttpOnly cookies; persist only non-sensitive UI prefs |
| Returning fresh object/array from selector without `useShallow` | Re-render loops / severe sluggishness in v5 | Select primitives or wrap selector with `useShallow` |
| Missing `reset()` on logout / tenant switch | Tenant A selections/drafts leak to Tenant B | Register store in `store-reset.ts` and invoke on auth change |
| Using module-level store during Next.js SSR | Cross-request state leakage between users | Use `create*Store` factory inside Client Context Provider |
| Storing derived values (`filteredRows`, `count`) alongside source | Out-of-sync bugs after updates | Compute dynamically via pure selectors |
| Trusting unvalidated `localStorage` JSON on hydrate | Runtime crashes on schema changes or tampering | Add `version` + Zod validation + safe fallback reset |

## 9. AI Instructions

1. **Challenge the need for Zustand first:** Confirm the state is not server state, URL state, form state, or local `useState` before proposing a new store, per [state-management.md](../../.ai/frontend/state-management.md).
2. **Use Zustand v5 idioms:** Always generate atomic selectors, `useShallow` for object/array picks, strict TypeScript state typing, and zero bare hook subscriptions.
3. **Wire SSR & security hygiene automatically:** For Next.js apps, keep stores strictly `'use client'` (or factory + Context when seeded); never persist secrets/PII; always include `reset()`.
4. **Keep actions cohesive & immutable:** Never emit in-place array/object mutations outside Immer; never generate generic `setAnyField` escape hatches.
5. **Validate persistence:** Whenever adding `persist`, include explicit `partialize`, `version`, Zod rehydration check, and non-throwing storage error handling.
6. **Add clean unit tests:** Test action transitions, selector derivations, `reset()`, and malformed persistence recovery without cross-test leaks.

## 10. Production Checklist

- [ ] Every store audited to confirm zero server-state mirroring, zero secrets, and zero PII.
- [ ] Zero bare `useStore()` subscriptions detected across the codebase (review/lint enforced).
- [ ] All `persist` stores specify explicit `partialize` allowlists, `version`, Zod validation, and safe quota/disabled-storage fallback.
- [ ] `resetAllScopedStores()` verified executed on sign-out, token expiry, and tenant switching.
- [ ] DevTools middleware stripped or gated off in production builds.
- [ ] Next.js SSR build passes with zero hydration mismatch warnings tied to persisted store rehydration.
- [ ] Unit tests cover store transitions, derived selectors, `reset()`, and corrupted storage recovery.
