# Frontend Feature Slice Specification: `<FeatureName>`

> **Folder:** `src/features/<feature-name>/`  
> **Owner:** `<TEAM_OR_ENGINEER>`  
> **Route(s):** `/<route-segment>`  
> **Design Reference:** `<FIGMA_OR_SPEC_URL>`

---

## 1. Feature Boundary & Folder Layout

```text
src/features/<feature-name>/
├── api/
│   ├── <feature>.queries.ts      # Server fetch / TanStack Query hooks
│   └── <feature>.mutations.ts    # Optimistic updates & cache invalidation
├── components/
│   ├── <Feature>Table.tsx        # Pure presentational / interactive UI
│   ├── <Feature>Form.tsx         # Accessible Zod-validated form
│   └── <Feature>Skeleton.tsx     # Layout-matched loading state
├── schemas/
│   └── <feature>.schema.ts       # Shared Zod validation & inferred types
├── types.ts                      # Feature-local UI view models
└── index.ts                      # Explicit public barrel (no deep imports)
```

---

## 2. Explicit UI States (All 4 Required)

| State | Expected UX | Recovery / Action |
|---|---|---|
| **Loading** | Geometry-matched skeleton (zero CLS, `aria-busy="true"`) | None |
| **Empty** | Clear explanation + illustration/icon + primary CTA | Button opens create flow or clears active filters |
| **Error** | Accessible `role="alert"` inline banner using RFC 9457 `detail` + `requestId` | Retry button preserving current filter/form state |
| **Success** | Data rendered with subtle `transform`/`opacity` entrance (respects `prefers-reduced-motion`) | Inline toast or status announcement (`aria-live="polite"`) |

---

## 3. State Ownership & Data Flow

- **Server State:** TanStack Query (or Next.js RSC + Server Actions) with explicit `staleTime`, keyed by `['tenant', tenantId, '<feature>', params]`.
- **URL State:** Filters, sort column/direction, and pagination cursor synced to URL search params (shareable & back-button safe).
- **Form State:** Local component state or React Hook Form + Zod resolver (zero global store pollution).
- **Client UI State:** Ephemeral modal/drawer open flags only.

---

## 4. Accessibility (WCAG 2.2 AA) & Motion

- Keyboard navigation works end-to-end (`Tab`, `Shift+Tab`, `Enter`, `Escape`, arrow keys inside menus/tables).
- Focus returns cleanly to trigger element when dialogs/drawers close.
- Contrast >= 4.5:1 for normal text and >= 3:1 for large text & UI controls.
- Animations strictly GPU-composited (`transform`, `opacity`), interruptible, and gated by `prefers-reduced-motion`.

---

## 5. Security Checklist

- [ ] No `dangerouslySetInnerHTML`, `innerHTML`, or unsanitized `href="javascript:..."`.
- [ ] No JWTs, session IDs, or PII persisted in `localStorage`.
- [ ] UI hides unauthorized actions **for UX only**; backend enforces authorization on every request.
- [ ] User-supplied filenames/URLs validated against strict allowlists.

---

## 6. Verification Plan

- Component tests (Vitest + Testing Library): all 4 states, keyboard interaction, validation errors.
- E2E smoke test (Playwright): auth -> list -> create -> edit -> conflict handling -> archive.
- Lighthouse / Core Web Vitals check: LCP < 2.5s, CLS < 0.1, INP < 200ms.
