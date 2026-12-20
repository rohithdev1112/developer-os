# Rule: React Standards (React 19+)

> **Scope:** React web components, hooks, context, state, forms, and UI architecture.  
> **Companion:** [../frontend/react-standards.md](../frontend/react-standards.md), [typescript.md](./typescript.md), [tailwind.md](./tailwind.md), [security.md](./security.md).

---

## 1. Component & Architecture Rules

### DO (`MUST`)
- **Explicit 4 UI states:** Every data-driven view handles `loading`, `empty`, `error` (with recovery action), and `success`.
- **Single source of truth:** Derive values during render (`const total = items.reduce(...)`) instead of duplicating them into `useState` + `useEffect`.
- **Key stability:** Use stable domain IDs (`key={row.id}`) for list items; never use array index for lists that reorder, filter, insert, or delete.
- **Semantic HTML & WCAG 2.2 AA:** Use `<button>` for actions, `<a>`/`<Link>` for navigation, proper `<label htmlFor>`, `aria-invalid`, `aria-describedby`, visible `:focus-visible` outlines, and keyboard support (Escape to close, Tab trapping in dialogs).
- **Abort stale async requests:** Pass `AbortController.signal` or rely on TanStack Query cancellation inside data fetching.
- **Error Boundaries:** Wrap route sections, third-party widgets, and WebGL canvases in explicit Error Boundaries with fallback UI.
- **Controlled form validation:** Use React Hook Form + Zod (or Server Actions + Zod) with accessible inline error messages and disabled-while-submitting state to prevent double submits.

### DON'T (`MUST NOT`)
- **Never use `useEffect` for data fetching** in production apps — use Server Components, TanStack Query, SWR, or loader patterns that handle caching, race conditions, deduping, and cancellation.
- **Never use `useEffect` to sync derived props into state** — compute inline or reset state via `key={entityId}`.
- **Never define components inside components** — remounts the subtree every render and destroys focus/state.
- **Never spread untrusted props** (`{...userProps}`) onto DOM elements or links (risk of `href="javascript:..."` or unintended event handlers).
- **Never use `dangerouslySetInnerHTML`** without strict server-verified sanitization (`DOMPurify` allowlist) and documented justification.
- **Never optimize blindly:** Do not wrap every value in `useMemo`/`useCallback` without profiling or a referential-stability requirement (e.g., dependency of memoized child or effect). React Compiler handles routine memoization where enabled.

---

## 2. State Placement Decision Matrix

| State Type | Where It Lives | Example |
|---|---|---|
| Server / remote cache | TanStack Query / Server Components | Invoices list, customer profile |
| Shareable UI state | URL search params | Filters, sort, pagination, active tab |
| Local ephemeral UI | `useState` / `useReducer` | Modal open, draft toggle, accordion |
| Complex form state | React Hook Form + Zod | Multi-step quote/invoice builder |
| Truly global client state | Zustand (minimal store) or narrow Context | Sidebar collapse, theme preference, active toast queue |

> **Anti-pattern:** Copying server entities into Zustand/Redux and manually keeping them in sync with mutations.

---

## 3. Canonical Component Pattern

```tsx
import type { ReactNode } from "react";

interface InvoiceStatusBadgeProps {
  readonly status: "draft" | "posted" | "paid" | "void";
  readonly icon?: ReactNode;
}

const STATUS_STYLES: Record<InvoiceStatusBadgeProps["status"], string> = {
  draft: "bg-muted text-muted-foreground",
  posted: "bg-blue-500/10 text-blue-700 dark:text-blue-300",
  paid: "bg-emerald-500/10 text-emerald-700 dark:text-emerald-300",
  void: "bg-rose-500/10 text-rose-700 dark:text-rose-300",
};

export function InvoiceStatusBadge({ status, icon }: InvoiceStatusBadgeProps) {
  return (
    <span
      className={`inline-flex items-center gap-1.5 rounded-full px-2.5 py-0.5 text-xs font-medium capitalize ${STATUS_STYLES[status]}`}
    >
      {icon}
      {status}
    </span>
  );
}
```

---

## 4. Verification Gate
- ESLint `react-hooks/rules-of-hooks` (`error`), `react-hooks/exhaustive-deps` (`error`), `jsx-a11y` recommended rules enabled.
- Component tests via Testing Library verify accessible roles/labels (`getByRole`, `getByLabelText`) — never brittle CSS class assertions.
