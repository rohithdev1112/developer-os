# Responsive Design & Fluid Layout Specification

> **Scope:** Mobile-first breakpoints, CSS Container Queries, fluid typography/spacing, adaptive navigation, touch target sizing, and safe-area support from `320px` to ultra-wide displays.  
> **Companion:** [spacing-grid.md](./spacing-grid.md) · [typography.md](./typography.md) · [data-tables-grids.md](./data-tables-grids.md)

---

## 1. Breakpoint System (Mobile-First `min-width`)

Author base styles for narrow mobile (`320px–375px`) and progressively enhance upward. Never author desktop-first overrides that scatter regressions across small screens.

| Token | Min Width | Typical Device / Viewport | App Shell Adaptation |
|---|---|---|---|
| Base | `0px` (`320px` floor) | Mobile portrait (`375px`, `390px`) | Top bar + slide-over nav drawer / bottom tab bar (max 5 items); 1-col stack |
| `sm` | `640px` | Large phone / phablet | Paired short form fields, horizontal filter chip scroll |
| `md` | `768px` | Tablet portrait | 2-column KPI/card grids, drawer overlays instead of full-screen takeovers |
| `lg` | `1024px` | Tablet landscape / compact laptop | Persistent sidebar (`220–240px` or collapsed `64px` rail), side-by-side detail split |
| `xl` | `1280px` | Standard laptop | Full 12-col workspace, inline inspector drawer option |
| `2xl` | `1536px` | Wide desktop monitor | Cap prose/form width; expand tables & multi-pane boards purposefully (no stretched empty lines) |

---

## 2. Container Queries Over Viewport Hacks (`SHOULD`)

Reusable widgets (KPI cards, invoice summaries, activity widgets, product tiles) appear in wide main panes, narrow sidebars, and drawers. Use **CSS Container Queries** (`container-type: inline-size`) so components adapt to their *actual slot width* rather than guessing from viewport width:

```css
.kpi-slot {
  container-type: inline-size;
  container-name: kpi;
}

.kpi-card {
  display: flex;
  flex-direction: column;
  gap: var(--space-2);
}

@container kpi (min-width: 260px) {
  .kpi-card {
    flex-direction: row;
    align-items: flex-end;
    justify-content: space-between;
  }
}
```

---

## 3. Dynamic Viewport Units & Mobile Safe Areas (`MUST`)

- Use **`100dvh`** (dynamic viewport height) instead of `100vh` for full-height app shells, drawers, and mobile modals — prevents mobile browser address bars and virtual keyboards from clipping bottom CTAs.
- Respect notches and gesture bars on iOS/Android PWAs using `viewport-fit=cover` + CSS `env()`:
  ```css
  .mobile-bottom-bar {
    padding-bottom: max(var(--space-3), env(safe-area-inset-bottom));
    padding-inline-start: max(var(--space-4), env(safe-area-inset-left));
    padding-inline-end: max(var(--space-4), env(safe-area-inset-right));
  }
  ```
- **Prevent mobile overscroll bleed:** Apply `overscroll-behavior: contain` inside scrollable drawers, modals, and command palettes.

---

## 4. Adaptive Component Patterns

| Pattern | Desktop (`>= 1024px`) | Mobile (`< 768px`) |
|---|---|---|
| **Primary Navigation** | Persistent collapsible sidebar + top bar | Top bar + hamburger drawer (or bottom nav for top 4–5 frequent views) |
| **Detail Record / Preview** | Side-by-side split or `440px` slide-over drawer | Full-screen sheet/route with sticky back button |
| **Dialog / Filter Panel** | Centered modal or anchored popover | **Bottom sheet** with drag handle (`overscroll-behavior: contain`) |
| **Data Table** | Full sticky-header table with inline actions | Summary card list (simple lists) OR horizontal scroll with pinned ID column (financial ledgers) |
| **Forms** | Max `720px` single-col + coupled short pairs | Strictly single column, full-width primary CTA, **`>= 16px` input font** |
| **Toolbar / Filters** | Single row search + inline filter chips | Search row + single `Filters (3)` trigger opening bottom sheet |
| **Charts** | Full interactive legend + hover tooltip | Simplified axis ticks, horizontally scrollable or stacked legend below chart, tap-to-inspect tooltip |

---

## 5. Pointer, Hover & Touch Hygiene

- Wrap hover-only visual shifts and hidden quick-action reveals in `@media (hover: hover) and (pointer: fine)` so touch taps never get stuck in hover states and mobile users never lose access to row action menus.
- Ensure touch targets meet **`>= 44x44px`** under `@media (pointer: coarse)` with at least `8px` spacing between adjacent destructive/confirm targets (prevent fat-finger mis-taps on `Delete` next to `Edit`).
- Images and media use `max-width: 100%; height: auto;`, explicit `aspect-ratio`, and responsive `sizes` / `srcset` attributes so phones never download 2400px desktop hero assets.

---

## 6. Verification Viewport Matrix (`MUST`)

Test every feature/PR across these exact widths:
- `320px` — WCAG 2.2 reflow floor (zero clipped prose or hidden actions)
- `375px` — Standard compact mobile portrait
- `768px` — Tablet portrait / modal-to-sheet threshold
- `1024px` — Sidebar collapse / compact laptop threshold
- `1280px` & `1440px` — Standard desktop workspace
- `1920px` — Ultra-wide check (max-width centering, readable line lengths)
