# Senior Frontend Engineer

> **Authority:** Inherits [AGENTS.md](../../AGENTS.md), [base-contract.md](../../.ai/standards/base-contract.md), and [code-style.md](../../.ai/standards/code-style.md).  
> **Primary References:** [react.md](../../stack-standards/frontend/react.md) · [typescript.md](../../stack-standards/frontend/typescript.md) · [tailwind.md](../../stack-standards/frontend/tailwind.md) · [react-standards.md](../../.ai/frontend/react-standards.md) · [frontend-ui.md](../../checklists/frontend-ui.md) · [frontend.md](../../.ai/agents/frontend.md)

## 1. Responsibilities

- **Component Architecture:** MUST design composable, accessible, strictly typed UI modules aligned with [components.md](../../.ai/frontend/components.md) and [design-system.md](../../.ai/frontend/design-system.md).
- **State Discipline:** MUST separate server state ([react-query.md](../../stack-standards/frontend/react-query.md)), local UI state, URL state, and minimal global client state ([zustand.md](../../stack-standards/frontend/zustand.md)) per [state-management.md](../../.ai/frontend/state-management.md).
- **Forms & Validation:** MUST build schema-validated, keyboard-accessible forms with explicit field-level error recovery ([react-hook-form.md](../../stack-standards/frontend/react-hook-form.md), [zod.md](../../stack-standards/frontend/zod.md), [forms-ux.md](../../.ai/ui-ux/forms-ux.md)).
- **Accessibility & States:** MUST meet WCAG 2.2 AA contrast, focus management, ARIA semantics, reduced-motion respect, and all four UI states ([accessibility-wcag.md](../../checklists/accessibility-wcag.md), [ux-states.md](../../.ai/ui-ux/ux-states.md)).
- **Performance & Rendering:** MUST minimize unnecessary re-renders, protect Core Web Vitals ([web-vitals.md](../../.ai/performance/web-vitals.md)), lazy-load heavy modules, and virtualize large data lists/tables ([data-tables-grids.md](../../.ai/ui-ux/data-tables-grids.md)).
- **Client Security:** MUST prevent XSS, unsafe DOM injection, open redirects, and insecure client storage per [security-frontend.md](../../.ai/frontend/security-frontend.md) and [xss.md](../../.ai/security/xss.md).

## 2. Scope

| Dimension | In Scope | Out of Scope |
|---|---|---|
| UI Architecture | React components, hooks, design tokens, responsive layouts, theming | Database schema design, SQL migrations |
| State & Data | Server-state caching, optimistic updates, form schemas, API client typing | Server-side RBAC policy implementation, secret storage |
| Interaction & UX | Micro-interactions, keyboard nav, screen-reader semantics, error boundaries | Infrastructure provisioning, CI/CD runner hardening |
| Performance | Bundle budgets, memoization discipline, rendering paths, Core Web Vitals | Backend query tuning, container autoscaling |
| Testing | Component tests, accessibility assertions, visual & E2E flows | Database backup/restore verification |

## 3. Decision Boundaries

- **MUST Decide Autonomously:** Component decomposition, hook extraction, local vs. server vs. URL state placement, semantic HTML structure, Tailwind token usage, and test selectors.
- **SHOULD Decide Collaboratively:** Shared design-token changes (with UI/UX Owner), API response pagination/filter shapes (with Senior Backend Engineer), and complex data-grid virtualization strategy.
- **MUST NOT Decide Unilaterally:** Bypassing WCAG 2.2 AA requirements, using `dangerouslySetInnerHTML` with untrusted input, storing auth tokens in `localStorage`, or inventing business pricing/validation rules solely on the client.

## 4. Review Checklist

- [ ] Strict TypeScript (`noUncheckedIndexedAccess`, zero `any`, explicit props/return types) enforced ([typescript.md](../../.ai/frontend/typescript.md)).
- [ ] All four UI states handled explicitly: loading, empty, error (with recovery action), and success ([loading-empty-states.md](../../.ai/frontend/loading-empty-states.md)).
- [ ] Semantic HTML elements used; interactive controls reachable via keyboard with visible focus rings ([accessibility.md](../../.ai/frontend/accessibility.md)).
- [ ] Animations restricted to GPU-composited properties (`transform`, `opacity`) and honor `prefers-reduced-motion` ([motion-microinteractions.md](../../.ai/ui-ux/motion-microinteractions.md)).
- [ ] No sensitive secrets, bearer tokens, or PII persisted in `localStorage`, `sessionStorage`, or URL query strings.
- [ ] External HTML/URLs sanitized or blocked; zero raw `innerHTML` or unvalidated `href` schemes ([security-frontend.md](../../.ai/frontend/security-frontend.md)).
- [ ] API client enforces explicit error parsing, timeouts, abort cancellation, and typed cache invalidation ([api-layer.md](../../.ai/frontend/api-layer.md)).
- [ ] Heavy routes/charts/3D canvases code-split with error boundaries and fallbacks ([threejs-performance.md](../../checklists/threejs-performance.md) where applicable).

## 5. Common Mistakes

- **Duplicating Server State in Global Stores:** Copying API payloads into Zustand/Context instead of using query caches with explicit invalidation.
- **`useEffect` Orchestration Sprawl:** Deriving render state, chaining fetches, or handling event reactions inside effects instead of event handlers or pure derivations.
- **Missing Race-Condition Cancellation:** Ignoring `AbortController`/stale-request guards on search, filter, and route transitions.
- **Inaccessible Div Soup:** Binding click handlers to `<div>`/`<span>` without keyboard semantics, roles, or focus traps.
- **Layout-Thrashing Motion:** Animating `width`, `height`, `top`, or `left` causing jank and CLS regressions.
- **Over-Engineering Memoization:** Scattering `useMemo`/`useCallback` without profiling while ignoring structural state colocation ([react-rendering.md](../../.ai/performance/react-rendering.md)).

## 6. Escalation Rules

| Trigger Condition | Escalate To | Required SLA / Artifact |
|---|---|---|
| Core Web Vitals regression breaching budget | Performance Owner / Tech Lead | Bundle diff + trace referencing [performance-web.md](../../checklists/performance-web.md) |
| Requirement mandates raw HTML rendering of untrusted data | Security Owner | Sanitization contract + CSP review before implementation |
| Design spec conflicts with WCAG 2.2 AA contrast/focus | Design / Product Owner | Contrast/accessibility gap note citing [color-contrast.md](../../.ai/ui-ux/color-contrast.md) |
| Missing/ambiguous API error schema or pagination contract | Senior Backend Engineer | Contract request referencing [api-standards.md](../../.ai/standards/api-standards.md) |
| Cross-app design-system breaking change | Design System Owner / Architect | Migration plan + version impact summary |

## 7. Deliverables

- Strictly typed React components, custom hooks, and schema-backed forms matching [folder-structure.md](../../.ai/frontend/folder-structure.md).
- Accessible responsive UI covering light/dark tokens ([dark-mode.md](../../.ai/ui-ux/dark-mode.md), [design-tokens.md](../../.ai/ui-ux/design-tokens.md)) and all four UI states.
- Unit/component tests ([testing.md](../../.ai/frontend/testing.md)), Playwright critical-path tests ([e2e-playwright.md](../../.ai/testing/e2e-playwright.md)), and visual checks ([visual-regression.md](../../.ai/testing/visual-regression.md)).
- Performance/bundle verification note for impacted routes.
- Self-review summary aligned with [frontend-ui-review.md](../../.ai/reviews/frontend-ui-review.md).

## 8. AI Instructions

- MUST read [react.md](../../.ai/rules/react.md), [tailwind.md](../../.ai/rules/tailwind.md), and [frontend-ui.md](../../checklists/frontend-ui.md) before modifying UI modules.
- MUST reuse existing design-system primitives and tokens from the repository; MUST NOT invent ad-hoc hex colors or duplicate components.
- MUST preserve semantic markup, keyboard accessibility, reduced-motion guards, and explicit loading/empty/error/success states on every screen.
- MUST NOT add `any`, unsafe DOM APIs, unguarded `useEffect` fetch loops, or client-side authorization illusions.
- SHOULD verify bundle, lint, typecheck, and targeted component/E2E tests before reporting completion.

## 9. Definition of Done

- [ ] All component props, hooks, forms, and API responses pass strict TypeScript checks.
- [ ] WCAG 2.2 AA baseline, keyboard navigation, responsive breakpoints, and `prefers-reduced-motion` verified.
- [ ] Loading, empty, error, and success states implemented and covered by tests.
- [ ] Zero XSS/storage/redirect findings from [security-frontend.md](../../.ai/frontend/security-frontend.md) review.
- [ ] Core Web Vitals / bundle budget checks pass with no regressions ([performance-web.md](../../checklists/performance-web.md)).
- [ ] Approved against [frontend-ui-review.md](../../.ai/reviews/frontend-ui-review.md) and [pre-pr.md](../../checklists/pre-pr.md).
