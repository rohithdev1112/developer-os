# Performance: React 19 Rendering & Bundle Optimization

> **Purpose:** Principal-level React 19 / Next.js rendering optimization covering Server Components, React Compiler, eliminating waterfalls, concurrent rendering, list virtualization, memoization hygiene, and bundle trimming.  
> **Companions:** [web-vitals.md](./web-vitals.md), [caching-strategies.md](./caching-strategies.md), [react-native-perf.md](./react-native-perf.md).

---

## 1. Shift Work Out of the Client Bundle First

Before adding `useMemo`, eliminate JS shipped to the browser:

- **Default to React Server Components (RSC):** Keep markdown parsers, date formatters, schema validators (when server-only), icon lookup tables, and data fetching strictly on the server. Add `'use client'` at the **smallest interactive leaf** possible.
- **Eliminate request waterfalls:** Fetch independent server/client resources in parallel with `Promise.all([...])` and wrap slow secondary widgets in independent `<Suspense fallback={...}>` boundaries so fast hero sections stream immediately.
- **Code-split heavy client modules:** Lazy-load rich text editors, charting libraries, PDF viewers, map SDKs, and 3D canvases via `next/dynamic` / `React.lazy()` with `ssr: false` where browser-only.

---

## 2. React Compiler & Manual Memoization Discipline

- **React 19 with React Compiler enabled:** Compiler auto-memoizes components and values cleanly — **remove speculative manual `useMemo`/`useCallback` clutter** unless profiling explicitly shows a miss or referential identity is required by an external subscription/effect.
- **Without React Compiler:** Apply `React.memo`, `useMemo`, and `useCallback` **strictly where profiling proves cost** (heavy child subtrees > ~5ms render, hot list rows, context value objects). Blindly memoizing trivial elements wastes memory and obscures code.
- **Push state down ("Colocate State"):** Putting a search input string or tooltip hover boolean in a top-level page component forces the entire page tree to reconcile on every keystroke. Isolate volatile state inside its own tiny child component.
- **Composition beats memoization:** Pass static heavy subtrees as `children` (`<ScrollWrapper><HeavyChart /></ScrollWrapper>`) so state changes in `ScrollWrapper` skip reconciling `HeavyChart`.

---

## 3. Context Performance Rules

Single giant `AppContext` holding `{ user, theme, notifications, filters, socketStatus }` causes **every** consumer to re-render when *any* field changes.

1. **Split contexts by update frequency:** Auth identity vs Theme vs Notifications vs Feature Flags.
2. **Separate State and Dispatch contexts** when writers don't need to subscribe to reads.
3. **Memoize the Provider value object** (`useMemo`).
4. For rapidly mutating shared client state (filters, selection sets, real-time dashboards), switch to **Zustand / Jotai atomic selectors**.

---

## 4. Lists, Tables & Concurrent APIs

- **Always use stable domain IDs for `key`** — never array index `i` on sortable/filterable/editable lists (corrupts DOM state, focus, and animations while forcing wasted work).
- **Virtualize > 100 rows** using `@tanstack/react-virtual` (or server-side cursor pagination of 25–50 rows for data grids).
- **Use `useTransition` for expensive filter/tab/sort switches** and `useDeferredValue` for derived expensive displays (live search highlights, syntax preview, client-side charts) to preserve crisp typing INP.
- **Avoid `useEffect` derived state:** Never copy props/query data into `useState` via `useEffect` (causes double render + flash of stale state). Compute derived values inline during render (or memoize if expensive).

---

## 5. Profiling & Bundle Audit Checklist

- [ ] Inspect **React DevTools Profiler** ("Highlight updates when components render" + Flamegraph commit duration) on top 3 interactive workflows.
- [ ] Run bundle analyzer (`@next/bundle-analyzer` / `rollup-plugin-visualizer`) before major releases; verify zero accidental imports of entire icon packs, `moment`, full `lodash`, or server-only SDKs in client chunks.
- [ ] Verify `"sideEffects": false` / clean ESM imports so tree-shaking drops unused exports.
- [ ] Check hydration warnings and mismatched timestamps/locales (hydration bailouts fall back to expensive full client re-renders).
