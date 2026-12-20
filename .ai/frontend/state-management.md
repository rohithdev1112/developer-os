# Frontend State Management Standards

> **Scope:** Authoritative state ownership hierarchy separating server state, URL state, form state, ephemeral UI state, and client global stores in React 19 / Next.js applications.  
> **Companion:** [caching-data-fetching.md](./caching-data-fetching.md), [forms.md](./forms.md), [react-standards.md](./react-standards.md), [security-frontend.md](./security-frontend.md).

---

## 1. State Ownership Matrix (Choose the Simplest Tier)

Most frontend bugs originate from putting server data or URL parameters into global client stores. Classify every piece of state before writing code:

| State Category | Examples | Canonical Tool | Forbidden Tool |
|---|---|---|---|
| **Server State** (remote, async, shared, stale-prone) | Invoices, user profile, roles, notifications, search results | **RSC** (initial read) + **TanStack Query v5** (interactive client cache) | Zustand / Redux / Context / `useEffect` |
| **URL / Navigation State** (shareable, bookmarkable, back/forward) | Filters, sort order, cursor/page, active tab, search query, selected view | **URL `searchParams`** (Zod-validated; e.g., `nuqs` or `useSearchParams` + `router.replace`) | `useState` alone / Zustand |
| **Form State** (dirty, touched, field errors, submission) | Invoice editor, onboarding wizard, checkout, settings | **React Hook Form + Zod** (or React 19 `useActionState`) | Zustand / Redux / manual `useState` per field |
| **Local Ephemeral UI State** | Modal open, popover, row selection, draft toggle, accordion | `useState` / `useReducer` colocated in nearest common parent | Global store |
| **Cross-Subtree Low-Frequency UI Config** | Theme, locale, sidebar collapsed pref, command palette open | React Context or minimal **Zustand** store with atomic selectors | Redux boilerplate for 2 booleans |
| **High-Frequency / Complex Client State** | Canvas editor, multi-step offline draft engine, audio/timeline state | **Zustand** (with `subscribeWithSelector` / Immer) or XState | Top-level React Context |

---

## 2. Rules for Each State Tier

### 2.1 URL State Discipline
- Make list filters, search queries, sort direction, pagination cursors, and primary drawer/tab selections URL-driven so deep links, reloads, and sharing work identically.
- Parse and validate all query parameters with **Zod** using safe fallbacks for invalid values (never crash on `?page=abc` or `?sort=drop_table`).
- Use `router.replace(..., { scroll: false })` for high-frequency filter updates (avoid polluting browser history with every keystroke); use `router.push` for discrete navigation changes.
- **Never place secrets, tokens, PII (email, SSN, phone), or sensitive filter values in URLs**—URLs leak into server logs, browser history, analytics, and `Referer` headers.

### 2.2 Global Client Store Discipline (Zustand)
Use Zustand only for genuine cross-component **client-only** state.

```ts
import { create } from 'zustand';

type WorkspaceUiState = {
  readonly sidebarCollapsed: boolean;
  readonly commandPaletteOpen: boolean;
  toggleSidebar: () => void;
  setCommandPaletteOpen: (open: boolean) => void;
};

export const useWorkspaceUiStore = create<WorkspaceUiState>()((set) => ({
  sidebarCollapsed: false,
  commandPaletteOpen: false,
  toggleSidebar: () => set((state) => ({ sidebarCollapsed: !state.sidebarCollapsed })),
  setCommandPaletteOpen: (open) => set({ commandPaletteOpen: open }),
}));
```

**Mandatory store rules:**
1. **Always subscribe with atomic selectors:** `const open = useWorkspaceUiStore((s) => s.commandPaletteOpen);` — never call `const store = useWorkspaceUiStore();`.
2. **Never store auth tokens, session secrets, permissions source-of-truth, or PII** in persisted client stores (`localStorage` / `sessionStorage`).
3. **Reset tenant/user-scoped client stores on sign-out and tenant switch** so Tenant A data never flashes for Tenant B.
4. **In SSR / Next.js:** avoid sharing mutable module-level singletons across server requests. Only read/mutate Zustand stores inside Client Components; if seeded per-request, instantiate via a React Context Provider (`useRef` lazy init).

### 2.3 Derived State & Reducers
- Never duplicate derived state (`filteredItems`, `selectedTotal`, `hasErrors`) in state stores—compute via pure selector functions.
- Prefer `useReducer` over 4+ interdependent `useState` calls whose transitions must remain atomic (e.g., multi-step uploader state machine).
- Model complex workflows with explicit discriminated union states (`idle | uploading | verifying | complete | failed`) rather than booleans.

### 2.4 Persistence (`localStorage` / `sessionStorage`)
- Allowed **only** for non-sensitive UX preferences (sidebar width, table column visibility, theme, dismissed onboarding tooltip).
- Always version persisted payloads (`version: 1`) and validate on read with Zod; swallow corrupted storage gracefully and fall back to defaults.
- Guard all Web Storage reads/writes inside `try/catch` (private browsing, storage quota exceeded, disabled cookies/storage).
- Never treat persisted client preferences as security controls or authoritative data.

---

## 3. Anti-Patterns (Review Rejections)

- Copying TanStack Query / RSC server data into Zustand or Context ("mirroring cache").
- Giant single-context provider holding `user`, `notifications`, `theme`, `filters`, and `modals` causing app-wide re-renders.
- Persisting JWTs, refresh tokens, API keys, customer records, or invoice totals in `localStorage`/`sessionStorage`.
- Failing to clear caches and client stores on logout or tenant switch (cross-tenant data bleed).
- Calling `setState` directly on arrays/objects via in-place mutation (`items.push(x); setItems(items)`).
- Putting `search`, `page`, or `sort` in React state when users expect reload/share to preserve them.
