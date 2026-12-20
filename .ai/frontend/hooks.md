# Custom Hooks Standards

> **Scope:** Authoring, typing, composition, lifecycle safety, and anti-pattern rules for React custom hooks.  
> **Companion:** [react-standards.md](./react-standards.md), [state-management.md](./state-management.md), [typescript.md](./typescript.md).

---

## 1. When to Extract a Custom Hook

Create a custom hook only when **at least one** applies:
- Stateful or effectful logic is reused across **2+ components** (e.g., `useMediaQuery`, `useDebouncedValue`, `useHotkeys`).
- A component's external-system synchronization (WebSocket, `IntersectionObserver`, clipboard, BroadcastChannel) deserves an isolated, independently testable boundary.
- Encapsulating a feature's query/mutation orchestration (`useInvoiceListQuery`, `useUpdateInvoiceMutation`) keeps the UI component focused on rendering.

**Do NOT create a hook** that merely wraps a single `useState` call, computes a trivial pure expression (extract a pure function instead), or hides a `useEffect` fetch waterfall.

---

## 2. API Design & Return Signatures

1. **Prefix with `use`** strictly for functions that call React hooks (enforced by `eslint-plugin-react-hooks`). Never name pure utility functions `use*`.
2. **Return shape:**
   - Return a **tuple** (`readonly [value, setValue]`) only when mimicking `useState` with 2 positional elements that callers routinely rename.
   - Return a **typed object** for 3+ values or named semantics (`{ data, isPending, error, retry }`)—never return positional 5-element arrays.
3. **Accept options objects** when a hook takes 3+ parameters or optional configuration (`useInfiniteScroll({ onLoadMore, enabled, rootMargin })`).
4. **Keep hooks single-purpose.** Avoid god-hooks (`useDashboard()` returning 25 unrelated queries, modals, and handlers) that force every consumer to re-render when any single field changes.
5. **Do not return JSX** from hooks (except headless render helpers when explicitly warranted); return state, handlers, and accessibility prop getters instead.

---

## 3. Lifecycle, Concurrency & Cleanup Patterns

### 3.1 Abortable / Stale-Proof Async Operations
When a hook wraps a legitimate non-query async browser API (e.g., geocoding preview, abortable upload progress, SDK init), cancel on dependency change and unmount:

```ts
import { useEffect, useState } from 'react';

export function useMediaQuery(query: string): boolean {
  const [matches, setMatches] = useState(false);

  useEffect(() => {
    const media = window.matchMedia(query);
    setMatches(media.matches);

    const onChange = (event: MediaQueryListEvent) => {
      setMatches(event.matches);
    };

    media.addEventListener('change', onChange);
    return () => media.removeEventListener('change', onChange);
  }, [query]);

  return matches;
}
```

*(Note: when SSR hydration mismatch matters, initialize with `false` and gate dependent layout via CSS media queries wherever possible rather than JS branching. Prefer CSS over `useMediaQuery` for responsive layout—see [responsive.md](./responsive.md).)*

### 3.2 `useSyncExternalStore` for External Subscriptions
For global browser/store subscriptions (online status, `matchMedia` without flash, `localStorage` cross-tab sync, third-party mutable stores), prefer `useSyncExternalStore` with a **deterministic `getServerSnapshot`**:

```ts
import { useSyncExternalStore } from 'react';

function subscribe(callback: () => void): () => void {
  window.addEventListener('online', callback);
  window.addEventListener('offline', callback);
  return () => {
    window.removeEventListener('online', callback);
    window.removeEventListener('offline', callback);
  };
}

export function useOnlineStatus(): boolean {
  return useSyncExternalStore(
    subscribe,
    () => navigator.onLine,
    () => true, // Deterministic SSR snapshot prevents hydration mismatch
  );
}
```

### 3.3 Avoiding Stale Closures in Event Listeners & Timers
- Store mutable latest callback references safely via `useEffectEvent` (when available in your React version) or a ref updated in `useEffect` (never mutated during render under React Compiler rules).
- Always clean up `setTimeout`, `setInterval`, `requestAnimationFrame`, `ResizeObserver`, `MutationObserver`, and `AbortController`.

```ts
import { useEffect, useState } from 'react';

export function useDebouncedValue<T>(value: T, delayMs = 250): T {
  const [debounced, setDebounced] = useState(value);

  useEffect(() => {
    const handle = window.setTimeout(() => {
      setDebounced(value);
    }, delayMs);

    return () => window.clearTimeout(handle);
  }, [value, delayMs]);

  return debounced;
}
```

---

## 4. Hook Layering Rules

- **Generic hooks** (`src/hooks/`): zero domain imports, zero router/API assumptions (`useDebouncedValue`, `useOnlineStatus`, `useDisclosure`).
- **Feature hooks** (`src/features/<domain>/hooks/` or `api/`): encapsulate query keys, URL search param codecs, or feature workflow logic.
- **SSR safety:** guard `window`/`document`/`navigator` access strictly inside effects, event handlers, or `useSyncExternalStore` client snapshots—never at module top level or component render body.
- **Idempotent effects:** every hook's effect must behave safely when React Strict Mode mounts → cleans up → remounts in development.

---

## 5. Testing Custom Hooks

Test hooks through **real consuming components** first via React Testing Library (`render` + `userEvent`). Use `renderHook` only for generic reusable primitives in `src/hooks/` where no natural host component exists. Verify cleanup on unmount (event listeners removed, timers cleared, observers disconnected).

---

## 6. Anti-Patterns (Review Rejections)

- **`useMount` / `useEffectOnce` wrappers** hiding missing dependency discipline and breaking Strict Mode guarantees.
- **Data-fetching hooks using `useEffect` + `useState`** instead of Server Components or TanStack Query.
- **Ref-mutation during render** (`latestRef.current = callback` directly in hook body) that breaks concurrent rendering and React Compiler invariants.
- **Missing cleanup** on listeners, intervals, observers, WebSockets, or `URL.createObjectURL()`.
- **Passing unmemoized object literals as hook dependencies** causing infinite re-render/effect loops.
