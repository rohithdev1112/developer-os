# React Standard (React 19+)

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [Standards Index](../../.ai/standards/README.md).  
> **Canonical Module 3 References:** [react-standards.md](../../.ai/frontend/react-standards.md), [components.md](../../.ai/frontend/components.md), [hooks.md](../../.ai/frontend/hooks.md), [rules/react.md](../../.ai/rules/react.md), [ui-ux/accessibility-wcag.md](../../.ai/ui-ux/accessibility-wcag.md), [security/xss.md](../../.ai/security/xss.md).  
> **Scope:** Operational execution blueprint for React 19+ function components, hooks, rendering purity, composition, concurrency, and accessibility in production web applications.

---

## 1. Folder Structure

```text
src/
├── components/
│   ├── ui/                       # Domain-agnostic primitives (Button, Dialog, Input)
│   ├── layout/                   # Persistent shells (AppShell, Sidebar, Topbar)
│   └── feedback/                 # ErrorState, EmptyState, Skeleton, ConfirmDialog
├── features/
│   └── <domain>/
│       ├── components/           # Feature-scoped UI components
│       ├── hooks/                # Feature-scoped custom hooks
│       ├── context/              # Low-frequency subtree Context providers only
│       ├── utils/                # Pure view-model mappers (no React/DOM imports)
│       ├── __tests__/            # Colocated component & hook tests
│       └── index.ts              # Public client-safe barrel only
├── hooks/                        # Cross-feature generic hooks (Rule of Three)
└── lib/                          # Framework-agnostic infrastructure helpers
```

- Components `MUST` live inside `src/features/<domain>/components/` until reused by 3+ unrelated features (Rule of Three), per [folder-structure.md](../../.ai/frontend/folder-structure.md).
- `components/ui/` `MUST NOT` import from `features/` or domain-specific modules.
- `features/<domain>/index.ts` `MUST` export only public client-safe symbols; internal subcomponents `MUST NOT` be imported cross-feature.
- Colocated test files `SHOULD` live in `__tests__/` adjacent to the owning component or hook.

## 2. Naming Convention

| Artifact | Convention | Example |
|---|---|---|
| Component file | `kebab-case.tsx` (repo default; match one style per repo) | `invoice-summary-card.tsx` |
| Component export | `PascalCase` named export (no default export except framework routes) | `InvoiceSummaryCard` |
| Props type | `<Component>Props` | `InvoiceSummaryCardProps` |
| Custom hook file / symbol | `use-<name>.ts` / `use<Name>` | `use-debounced-value.ts` / `useDebouncedValue` |
| Event handler prop | `on<Event>` (callback contract) | `onSelectRow`, `onConfirmDelete` |
| Internal event handler | `handle<Event>` | `handleSelectRow`, `handleSubmit` |
| Context & consumer hook | `<Scope>Context` / `use<Scope>Context` | `DialogContext` / `useDialogContext` |
| Test file | `<file>.test.tsx` / `<hook>.test.ts` | `invoice-summary-card.test.tsx` |
| Static lookup constants | `UPPER_SNAKE_CASE` | `VARIANT_STYLES`, `DEFAULT_PAGE_SIZE` |

- Boolean props `MUST` use positive adjective prefixes (`isOpen`, `isDisabled`, `hasError`) — never double negatives (`notDisabled`).
- File names `MUST NOT` use catch-all names (`utils.tsx`, `helpers.tsx`, `misc.tsx`).
- See [rules/naming.md](../../.ai/rules/naming.md) for repo-wide casing invariants.

## 3. Architecture

- **Composition first:** Components `MUST` be function components. Class components `MUST NOT` be created except a single isolated Error Boundary wrapper (prefer `react-error-boundary`).
- **Rendering purity:** Render bodies `MUST` be pure — zero mutations of props/external objects, zero ref reads/writes during render, zero network/storage side effects. Components `MUST` remain React Compiler-compatible.
- **React 19 ref passing:** New primitives `MUST` accept `ref` as a standard prop and `MUST NOT` wrap components in `React.forwardRef`. Reserve `useImperativeHandle` strictly for minimal imperative handles (focus, scroll), never exposing internal DOM nodes or setters.
- **Explicit button semantics:** Reusable button primitives `MUST` default `type` to `"button"` to prevent accidental form submission.
- **State derivation:** Derived values `MUST` be computed inline during render (or `useMemo` only when profiling proves cost). Mirroring props or computed state into `useState` via `useEffect` `MUST NOT` occur.
- **Effect discipline:** `useEffect` `MUST` be restricted to synchronizing with external systems (DOM observers, media, WebSockets, imperative SDKs). Every effect `MUST` return a cleanup function, abort/guard stale async completions, and list every reactive dependency cleanly.
- **State resets:** Entity-switch resets `MUST` use `key` on the child subtree rather than `useEffect` watchers.
- **Context scope:** Context `MUST` hold only low-frequency dependencies (theme, locale, compound-component state, non-sensitive user display summary). High-frequency mutable state `MUST NOT` live in a top-level Context. State and dispatch contexts `SHOULD` be split when write-only consumers exist. Every consumer hook `MUST` throw an explicit error when mounted outside its Provider.
- **Four UI states:** Every async view `MUST` explicitly model and render `loading`, `empty` (first-use vs filtered), `error` (with recovery action), and `success` states via discriminated unions, per [ux-states.md](../../.ai/ui-ux/ux-states.md) and [loading-empty-states.md](../../.ai/frontend/loading-empty-states.md).
- **Concurrency:** Non-urgent view updates `SHOULD` use `startTransition` or `useDeferredValue`; controlled text input updates `MUST NOT` be wrapped in `startTransition`. `use()` `MUST` receive only promises created outside render and `MUST` sit inside `<Suspense>` plus an Error Boundary.
- **Accessibility:** Interactive primitives `MUST` use semantic HTML elements, full keyboard navigation, visible focus states, and ARIA attributes conforming to [ui-ux/accessibility-wcag.md](../../.ai/ui-ux/accessibility-wcag.md) and [frontend/accessibility.md](../../.ai/frontend/accessibility.md).

## 4. Security Rules

- **Auto-escaping invariant:** Components `MUST` rely on JSX text escaping. `dangerouslySetInnerHTML`, `innerHTML`, `outerHTML`, `document.write`, `eval`, `new Function`, and string-based timers `MUST NOT` be used.
- **Rich HTML/Markdown exception:** Untrusted HTML `MUST` be sanitized immediately before the render sink with strict allowlists (no script/event-handler attributes or `javascript:` URIs) per [security-frontend.md](../../.ai/frontend/security-frontend.md) and [security/xss.md](../../.ai/security/xss.md). Inline untrusted SVG rendering `MUST NOT` be allowed.
- **Safe URLs & links:** All dynamic `href`, `src`, and redirect URLs `MUST` pass protocol allowlist validation (`https:`, `http:`, `mailto:`, `tel:`, or safe single-slash relative paths). External links opening in a new tab `MUST` include `rel="noopener noreferrer"`.
- **No client-side security boundary:** Conditional UI rendering (hiding admin buttons) `MUST` be treated strictly as UX; authorization `MUST` be enforced server-side per [security/authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md).
- **Error boundaries & leak prevention:** Error boundaries `MUST` display generic user-safe copy with a correlation/trace ID and `MUST NOT` render stack traces, internal paths, or raw server error dumps.
- **DOM prop hygiene:** Opaque prop spreads onto DOM elements `MUST` be avoided when custom domain props could leak into HTML attributes; explicitly destructure domain props first.
- **Reduced motion & privacy:** Animations `MUST` respect `prefers-reduced-motion` per [ui-ux/motion-microinteractions.md](../../.ai/ui-ux/motion-microinteractions.md). PII/secrets `MUST NOT` be logged to `console.*` or embedded in `data-*` attributes.

## 5. Performance Rules

- **Reconciliation keys:** Dynamic/reorderable/filterable lists `MUST` use stable domain IDs as `key`; array index keys `MUST NOT` be used unless the list is static, immutable, and never reordered.
- **Component identity:** Components `MUST NOT` be declared inside another component's render function (causes full subtree unmount and focus loss every render).
- **Memoization discipline:** `useMemo` and `useCallback` `SHOULD` be applied only where profiling identifies measurable cost or where downstream consumers require referential stability (virtualizers, external subscriptions, memoized heavy subtrees). Correctness `MUST NOT` depend on memoization cache hits.
- **Code splitting:** Heavy non-critical interactive widgets (charts, rich-text editors, 3D canvases, PDF viewers) `MUST` be lazy-loaded behind `<Suspense>` boundaries.
- **Virtualization:** Lists/tables exceeding ~100 complex visible rows `MUST` be virtualized per [ui-ux/data-tables-grids.md](../../.ai/ui-ux/data-tables-grids.md) and [frontend/performance.md](../../.ai/frontend/performance.md).
- **Context fan-out:** Providers `MUST` avoid passing newly allocated inline object literals when consumers render frequently; split read/write contexts or migrate volatile state to dedicated stores.
- **Transitions & responsiveness:** Urgent pointer/typing feedback `MUST` stay outside `startTransition` while heavy filtering/tab computation defers via `useDeferredValue`.
- **Bundle & media hygiene:** Barrel re-exports inside `components/ui/` `MUST` be avoided when tree-shaking is impaired. Images `MUST` define explicit dimensions to prevent CLS.

## 6. Testing Rules

Follow [frontend/testing.md](../../.ai/frontend/testing.md) and [standards/testing-standards.md](../../.ai/standards/testing-standards.md):

| Scope | Tooling | Mandatory Coverage |
|---|---|---|
| Pure UI helpers / reducers | Vitest | Edge cases, state transitions, malformed inputs |
| Component behavior | Vitest + React Testing Library | All 4 UI states, keyboard navigation, focus restoration, error recovery |
| Network-connected views | RTL + MSW | Success, empty, 400/403/404/429/500 responses, cancellation |
| Critical flows + A11y | Playwright + axe-core | Core user paths, zero serious/critical WCAG 2.2 AA violations |

- Tests `MUST` query by accessible semantics (`getByRole`, `getByLabelText`) first; `getByTestId` `MUST` be a last resort for non-semantic containers.
- User interactions `MUST` use `userEvent` rather than `fireEvent`.
- Tests `MUST` assert observable behavior and DOM accessibility state (`aria-invalid`, `aria-expanded`, `role="alert"`), never internal hook state, class names, or instance properties.
- Security sanitizers and URL guards `MUST` have adversarial payload tests (`javascript:`, `//evil.com`, inline event handlers).

## 7. Code Review Checklist

- [ ] Component is a pure function component with zero render-time side effects or mutations.
- [ ] No `forwardRef` on newly introduced React 19 primitives; buttons default to `type="button"`.
- [ ] No `useEffect` fetching server data, mirroring derived state, or resetting state on entity ID change.
- [ ] Every legitimate `useEffect` includes cleanup, stale-response guard, and clean dependency array (zero suppressed `exhaustive-deps`).
- [ ] Stable domain IDs used for list `key` props; no inline nested component declarations.
- [ ] Numeric conditional renders avoid falsy `0` leaks (explicit boolean condition or ternary).
- [ ] All 4 UI states (`loading`, `empty`, `error`, `success`) implemented with accessible semantics.
- [ ] Zero `dangerouslySetInnerHTML`, unvalidated `href`/`src`, or missing `rel="noopener noreferrer"`.
- [ ] Keyboard navigation, focus management, labels, and `prefers-reduced-motion` verified.
- [ ] Tests verify user-observable behavior using role/label queries and `userEvent`.

## 8. Common Mistakes

| Mistake | Impact | Required Fix |
|---|---|---|
| Fetching API data inside `useEffect` | Waterfalls, race conditions, no cache/dedup | Use Server Components or TanStack Query |
| Copying props into `useState` via `useEffect` | Double renders, stale sync bugs | Compute derived state inline or reset via `key` |
| Using `count && <Badge />` | Renders literal `0` into the DOM | Use `count > 0 ? <Badge /> : null` |
| Defining child components inside parent render | Unmounts subtree, drops input focus & state | Hoist component to module scope |
| Using array index as `key` on mutable lists | Misaligned input values, animation bugs | Use stable unique entity ID |
| Giant single Context for unrelated state | Full-tree re-renders on every update | Split contexts or colocate/use Zustand |
| Suppressing `react-hooks/exhaustive-deps` | Stale closures, silent data corruption | Fix reactive model or restructure effect |
| Calling `useFormStatus` in the `<form>` owner | Always returns idle status | Extract submit button into descendant component |

## 9. AI Instructions

1. **Read before writing:** Inspect [react-standards.md](../../.ai/frontend/react-standards.md), adjacent feature components, and existing `components/ui/` primitives before creating new UI.
2. **Reuse design primitives:** Never invent ad-hoc modals, dialogs, buttons, or icon wrappers when canonical primitives exist in `src/components/ui/`.
3. **Default to pure, minimal components:** Keep components cohesive and shallow; extract custom hooks only when stateful logic is reused or obscures readability.
4. **Never generate anti-patterns:** `MUST NOT` emit `useEffect` data fetching, `forwardRef` on React 19 code, `dangerouslySetInnerHTML`, index keys on dynamic lists, or swallowed errors.
5. **Verify empirically:** Run typecheck, lint (including `react-hooks/*`), unit/component tests, and check `git diff` for unrelated churn before reporting completion.
6. **Respect scope:** Flag missing accessibility labels, error states, or authorization gaps explicitly instead of shipping stub UI.

## 10. Production Checklist

- [ ] ESLint `react-hooks/rules-of-hooks` and `react-hooks/exhaustive-deps` pass with zero warnings/suppressions.
- [ ] React Strict Mode enabled in development and clean of double-invocation bugs.
- [ ] Error Boundaries wrap root layout, route segments, and isolated volatile widgets.
- [ ] Suspense fallbacks match final geometry to prevent layout shift (CLS within budget).
- [ ] Zero `console.log`/`console.error` leaks containing PII, tokens, or stack traces.
- [ ] Heavy interactive modules lazy-loaded; bundle budget check passes in CI.
- [ ] Axe accessibility audit passes with zero `serious` or `critical` WCAG 2.2 AA violations.
- [ ] Cross-browser smoke tests verify keyboard navigation, focus traps, and reduced-motion behavior.
- [ ] All PR-added waivers (if any) have a documented ADR and expiry per [base-contract.md](../../.ai/standards/base-contract.md).
