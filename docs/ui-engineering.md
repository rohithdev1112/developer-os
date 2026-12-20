# UI Engineering & Design System Guide

Production craft standards for accessible, responsive, high-density SaaS dashboards (CRM/ERP/Billing) and high-conversion web interfaces. Aligns with **WCAG 2.2 AA**, token-driven theming, and GPU-composited motion.

---

## 1. Design Token Architecture

Never scatter raw hex codes, magic pixel spacing, or arbitrary z-index integers across feature components. Define three token layers via CSS variables mapped in Tailwind:

1. **Primitive tokens:** Neutral/brand/status ramps (`--slate-950`, `--emerald-600`).
2. **Semantic tokens:** Intent-mapped (`--bg-canvas`, `--bg-surface`, `--fg-primary`, `--fg-muted`, `--border-subtle`, `--accent-primary`, `--status-danger`). Switching light/dark mode remaps **only** semantic tokens.
3. **Component tokens:** Targeted overrides where needed (`--table-row-height`, `--input-radius`).

### Baseline Spacing, Typography & Elevation
- **Spacing scale:** Strict `4px` base grid (`4, 8, 12, 16, 20, 24, 32, 48, 64`).
- **Tabular numerals:** Always apply `font-variant-numeric: tabular-nums` (`tabular-nums` in Tailwind) on KPIs, currency columns, invoice line items, timestamps, and counters so digits align vertically and never jitter on updates.
- **Z-index scale:** Named layers only (`base`, `sticky`, `dropdown`, `backdrop`, `modal`, `toast`, `tooltip`).

---

## 2. Accessibility (WCAG 2.2 AA Non-Negotiables)

- **Contrast:** `>= 4.5:1` for normal body text; `>= 3:1` for large text (`>= 24px` or `18.66px` bold), icons, form borders, and focus indicators.
- **Semantic HTML first:** `<button>` for actions, `<a href>` for navigation, `<label htmlFor>` linked to inputs, `<table>` with `<th scope>` for tabular data. Never attach `onClick` to a `<div>` without role, keyboard handlers, and focusability.
- **Keyboard navigation:** Full Tab/Shift+Tab flow, visible `:focus-visible` rings, Escape closes modals/popovers, focus trap + focus restoration on Dialog/Drawer open/close.
- **Touch targets:** Minimum `24×24px` (WCAG 2.2 AA) — target `40–44px` on mobile and primary actions.
- **Color never alone:** Always pair status color with text label or icon (e.g., green badge with check + `"Paid"`, red with alert + `"Overdue"`).
- **Forms:** Associate errors with `aria-describedby` + `aria-invalid="true"`; announce async toast/status updates via `aria-live="polite"` (or `assertive` for critical errors).

---

## 3. High-Density Domain UX (CRM / ERP / Billing)

- **Data Tables & Grids:**
  - Sticky headers, pinned primary identifier column + right-aligned numeric/currency columns + explicit action menu.
  - Server-side sort/filter/cursor pagination for > 100 rows; virtualize rows when rendering large client sets.
  - Bulk selection bar appears smoothly with explicit row count and confirmation for destructive actions.
- **Invoice & Ledger Displays:**
  - Format currency using `Intl.NumberFormat(locale, { style: 'currency', currency })` sourced from ISO-4217 currency code—never hardcode `$`.
  - Clearly differentiate `Draft`, `Issued`, `Partially Paid`, `Paid`, `Overdue`, `Void`, and `Credit Note` states.
  - Show exact tax breakdown, subtotal, rounding adjustment (if any), and immutable document reference numbers.
- **Destructive Actions:** Require typed confirmation or clear modal detailing irreversible impact (or prefer undo toast for reversible soft deletes). Never silently wipe records.

---

## 4. Motion & Micro-Interaction Discipline

- **Animate GPU-composited properties only:** `transform` and `opacity` (plus `clip-path` sparingly). Avoid animating `width`, `height`, `top`, `left`, or large blurred shadows that trigger layout/paint thrashing.
- **Purposeful timing:** Micro-feedback `120–180 ms`, menus/popovers `150–220 ms`, modals/drawers `220–320 ms`. Snappy ease-out entrances; faster exits.
- **Interruptible physics:** Prefer spring/composable transitions that smoothly retarget when users cancel or toggle rapidly.
- **Reduced motion:** Always honor `@media (prefers-reduced-motion: reduce)` (`MotionConfig reducedMotion="user"`), collapsing travel/scale animations to instant or subtle opacity crossfades.

---

## 5. Component Quality Checklist

Every shared primitive under `components/ui/` supports:
- Explicit keyboard interaction & accessible name (`aria-label` on icon-only buttons).
- Disabled, loading (preserving button width to stop layout shift), focus-visible, hover, active, and error states.
- Composable ref forwarding, clean TS prop types (zero `any`), and dark/light theme parity.
- Unit/a11y assertions (`jest-axe` / `@axe-core/playwright`).

---

## 6. Related References

- [Motion & Micro-Interactions](../.ai/ui-ux/motion-microinteractions.md)
- [CRM/ERP Dashboard UX](../.ai/ui-ux/crm-erp-dashboard-ux.md)
- [Billing Invoice UX](../.ai/ui-ux/billing-invoice-ux.md)
- [Accessibility WCAG Checklist](../checklists/accessibility-wcag.md)
- [Frontend UI Checklist](../checklists/frontend-ui.md)
