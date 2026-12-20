# React 19 Standards

> **Scope:** Authoritative engineering specification for React 19+ components, hooks, rendering, concurrency, and architecture in production web applications.  
> **Companion:** [nextjs-standards.md](./nextjs-standards.md), [components.md](./components.md), [hooks.md](./hooks.md), [typescript.md](./typescript.md), [performance.md](./performance.md), [../memory/forbidden-patterns.md](../memory/forbidden-patterns.md).

---

## 1. Core Principles

1. **Function components and composition over inheritance.** Never create class components except Error Boundaries (`react-error-boundary` or a single isolated boundary class).
2. **Pure rendering.** During render, never mutate external variables, props, refs (read/write refs only in effects/handlers), or trigger network/storage side effects. React Strict Mode double-invokes renders and effects in development to surface impurities.
3. **Server-first mental model.** When running inside Next.js App Router, default to Server Components and isolate `'use client'` to the smallest interactive leaf nodes.
4. **Derive state; do not mirror it.** Compute derived values inline (or with `useMemo` only when profiling shows measurable cost). Never synchronize props or computed values into `useState` via `useEffect`.
5. **Single source of truth per concern.** URL for navigable/shareable state, TanStack Query (or Server Components) for server state, React Hook Form for form state, local `useState`/`useReducer` for ephemeral UI state.

---

## 2. React 19 Features & Idioms

### 2.1 Ref as a Prop (No `forwardRef`)
In React 19, `ref` is passed as a regular prop. Do **not** wrap new components in `React.forwardRef`.

```tsx
import type { ComponentProps } from 'react';

type ButtonProps = ComponentProps<'button'> & {
  readonly variant?: 'primary' | 'secondary' | 'ghost';
};

export function Button({ ref, variant = 'primary', type = 'button', ...props }: ButtonProps) {
  return <button ref={ref} type={type} data-variant={variant} {...props} />;
}
```

- Always declare explicit `type="button"` defaults so buttons inside forms do not accidentally submit.
- Reserve `useImperativeHandle` strictly for exposing minimal imperative APIs (e.g., `focus()`, `scrollToItem()`) on primitives—never expose internal DOM nodes or state setters.

### 2.2 `use()` API
- Use `use(promise)` inside Client Components **only** with promises created outside render (e.g., passed from a Server Component or cached in a query layer) and wrapped in `<Suspense>` + Error Boundary.
- Use `use(Context)` when conditional context reading is genuinely needed (e.g., after an early return). Prefer `useContext` only in React 18 compatibility packages.

### 2.3 Actions, `useActionState`, `useFormStatus`, `useOptimistic`
- Prefer React 19 form Actions + `useActionState` for server-mutated forms that require progressive enhancement or low JS overhead; see [forms.md](./forms.md) for the RHF + Zod decision matrix.
- `useFormStatus` must be called inside a **descendant** component of the `<form>`, never in the same component that renders `<form>`.
- `useOptimistic` is strictly for reversible UI feedback while an async mutation is in flight. Always reconcile against authoritative server responses and surface explicit errors on rollback.

```tsx
'use client';

import { useActionState } from 'react';

type ActionState = {
  readonly status: 'idle' | 'success' | 'error';
  readonly message?: string;
};

const INITIAL_STATE: ActionState = { status: 'idle' };

export function RenameProjectForm({
  currentName,
  action,
}: {
  readonly currentName: string;
  readonly action: (prev: ActionState, formData: FormData) => Promise<ActionState>;
}) {
  const [state, formAction, isPending] = useActionState(action, INITIAL_STATE);

  return (
    <form action={formAction} noValidate className="space-y-3">
      <label htmlFor="project-name" className="block text-sm font-medium">
        Project name
      </label>
      <input
        id="project-name"
        name="name"
        defaultValue={currentName}
        required
        aria-invalid={state.status === 'error' ? true : undefined}
      />
      {state.status === 'error' && state.message ? (
        <p role="alert" className="text-sm text-danger">
          {state.message}
        </p>
      ) : null}
      <button type="submit" disabled={isPending}>
        {isPending ? 'Saving…' : 'Save'}
      </button>
    </form>
  );
}
```

### 2.4 Transitions (`useTransition` / `startTransition`)
- Wrap non-urgent UI updates (filter input table re-renders, tab switches, heavy chart re-aggregation) in `startTransition` so typing and pointer feedback remain responsive.
- Do **not** wrap controlled text `<input value={x} />` state updates in `startTransition`; keep input state urgent and defer only the derived view state (`useDeferredValue`).

### 2.5 React Compiler Compatibility
Write components assuming the React Compiler is active:
- Never mutate objects or arrays after passing them to JSX, hooks, or props.
- Keep component props and hook returns immutable and structurally stable.
- Do not depend on manual `useMemo`/`useCallback` execution timing as a correctness mechanism (e.g., never use `useMemo` to fire side effects).
- When `useMemo`/`useCallback` is used (compiler disabled or explicit reference identity for third-party APIs), ensure dependency arrays are complete and pass `react-hooks/exhaustive-deps`.

---

## 3. Rules for Effects (`useEffect`)

`useEffect` is an **escape hatch** for synchronizing React with external systems (DOM listeners, `ResizeObserver`, WebSockets, media elements, third-party imperative SDKs).

| Use Case | Correct Mechanism | Forbidden Pattern |
|---|---|---|
| Fetch server data | Server Component / TanStack Query | `useEffect(() => { fetch(...) }, [])` |
| Transform props/state | Inline computation (or `useMemo`) | `useEffect(() => setFiltered(...), [items])` |
| Reset state on entity change | `key={entity.id}` on child component | `useEffect(() => setDraft(initial), [id])` |
| Handle user interaction | Event handler | `useEffect` watching a boolean trigger flag |
| Subscribe to external store | `useSyncExternalStore` | `useEffect` + manual `setState` on listener |
| Analytics page view / route sync | Framework router event / dedicated effect | Multiple ad-hoc effects per leaf component |

Every legitimate `useEffect` **must**:
1. Return a cleanup function (abort controller, unsubscribe, `removeEventListener`, `clearTimeout`, `.disconnect()`).
2. Guard async completions against unmounted/stale executions (`AbortSignal` or `let cancelled = false`).
3. Include every referenced reactive value in its dependency array (zero suppressed `exhaustive-deps` warnings).

---

## 4. Keys, Reconciliation & Lists

- Never use array index (`index`) as `key` for lists that can reorder, insert, delete, or filter. Use a stable domain identifier (`item.id`).
- Use `key` intentionally to reset component subtree state when switching entities (e.g., `<UserEditor key={userId} userId={userId} />`).
- Never define components inside another component's render body—this creates a new component identity every render, unmounting subtrees and destroying focus/state.
- Avoid spreading opaque objects (`{...props}`) onto DOM elements where unknown attributes could leak or break semantics; explicitly destructure domain props before forwarding valid HTML attributes.

---

## 5. Context Discipline

- Context is for **low-frequency, subtree-wide dependencies**: authenticated user summary (non-sensitive display fields), theme, locale, feature flags, compound-component coordination.
- Never put high-frequency mutable state (mouse coordinates, scroll offset, live table rows, full API caches) in a single top-level Context.
- Split state and dispatch contexts when both read and write consumers exist so write-only components do not re-render on state changes.
- Always expose a dedicated hook (`useDialogContext()`) that throws an explicit error when called outside its Provider.

---

## 6. Anti-Patterns (Review Rejections)

- **`useEffect` data fetching** (waterfall requests, race conditions, missing caching/cancellation).
- **Boolean explosion** (`isLoading`, `isError`, `isSuccess`, `isEmpty` as independent booleans) — use discriminated unions instead.
- **Conditional rendering with `&&` on numbers** (`items.length && <List />` renders literal `0`) — use `items.length > 0 ? <List /> : null`.
- **Prop drilling > 3 levels** without evaluating composition (`children`/slots) first before reaching for Context/Zustand.
- **Suppressing ESLint `react-hooks/*` rules** to mask stale closure bugs.
- **Direct DOM manipulation** (`document.querySelector`) bypassing React refs and lifecycle.
