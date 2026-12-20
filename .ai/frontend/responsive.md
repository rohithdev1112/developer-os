# Responsive Design Standards

> **Scope:** Mobile-first fluid layout architecture, breakpoints, container queries, touch/pointer ergonomics, safe areas, responsive data tables, and zero-overflow verification.  
> **Companion:** [tailwind.md](./tailwind.md), [accessibility.md](./accessibility.md), [performance.md](./performance.md), [design-system.md](./design-system.md).

---

## 1. Core Principles

1. **Mobile-first CSS.** Base classes target narrow viewports (`320px–639px`); layer enhancements upward (`sm:`, `md:`, `lg:`, `xl:`, `2xl:`).
2. **CSS over JavaScript.** Never use `window.innerWidth` or `useMediaQuery` to switch layout grids, hide sidebars, or swap spacing—JS branching causes SSR hydration mismatches and layout shifts. Reserve JS viewport checks strictly for fundamentally different interactive engines (e.g., virtualization strategy).
3. **Content-driven fluidity.** Use `clamp()`, `minmax()`, `flex-wrap`, and CSS Grid `auto-fit`/`auto-fill` rather than rigid pixel widths.
4. **Dynamic viewport height.** Use `min-h-dvh` / `h-dvh` instead of `100vh` so mobile browser URL bars never clip sticky footers or bottom sheets.

---

## 2. Standard Breakpoints & Container Queries

| Token | Min Width | Typical Layout Shift |
|---|---|---|
| base | `0px` (`320px+` tested) | Single column, stacked controls, drawer navigation |
| `sm` | `640px` | 2-column compact cards, inline short form rows |
| `md` | `768px` | Tablet grids, split headers, collapsible side panels |
| `lg` | `1024px` | Persistent sidebar shell, multi-column workspace |
| `xl` | `1280px` | Full analytical dashboards, comfortable reading rails |
| `2xl` | `1536px` | Max-width capped containers (`max-w-7xl` / `max-w-[1600px]`) |

### Container Queries (`@container`)
For reusable cards, widgets, and dashboard panels rendered inside varying column widths (sidebar open vs closed, 1-col vs 3-col grid), prefer **CSS container queries** (`@container`, `@md:flex-row`) over viewport breakpoints so components adapt to their actual parent slot.

---

## 3. Data Tables, Charts & Dense SaaS Views

- **Tables on narrow viewports:**
  - Wrap wide tables in `overflow-x-auto` with a sticky primary identifier column (`sticky start-0 bg-surface`) and clear visual scroll affordance, **OR**
  - Reflow to stacked summary cards (`md:hidden` card list / `hidden md:block` table) when the dataset has 3–5 scannable fields per row.
  - Never let a wide table force horizontal scrolling on `document.documentElement` (`body`).
- **Charts & visualizations:** wrap inside responsive aspect-ratio containers (`aspect-[16/9]` / `min-h-[260px]`) with `ResizeObserver`-aware rendering; abbreviate axis ticks on narrow widths and ensure tooltips work on tap as well as hover.
- **Sticky chrome & safe areas:** apply `env(safe-area-inset-bottom)` / `safe-area-inset-top` padding on fixed mobile bars/drawers for notched devices (pair with `viewport-fit=cover` when needed).

---

## 4. Touch, Pointer & Fluid Media

- **Pointer-agnostic interactions:** never gate critical actions behind `:hover` alone (touch devices have no hover). Use CSS media queries `@media (hover: hover)` or keep key actions visible/accessible on touch.
- **Touch targets:** minimum **44×44 px** on coarse pointers (buttons, icon triggers, checkboxes, pagination links) with adequate spacing to avoid accidental taps.
- **Input zoom guard on iOS:** keep `<input>` / `<select>` / `<textarea>` font size at least `16px` (`text-base md:text-sm`) on mobile viewports to avoid forced Safari auto-zoom on focus.
- **Responsive images:** always supply `sizes` matching actual rendered grid width alongside Next.js `<Image fill>` or intrinsic `width`/`height` + `aspect-*`.

---

## 5. Verification Matrix

Test every major page and overlay at:
- **320px** (WCAG 2.2 reflow floor + 400% zoom equivalent)
- **375px / 390px** (modern phone portrait)
- **768px** (tablet portrait)
- **1024px / 1280px** (laptop + sidebar)
- **1920px** (wide desktop — verify max-width & readable line lengths)

Confirm **zero horizontal page overflow** (`document.documentElement.scrollWidth <= window.innerWidth`), no clipped modal buttons, and no overlapping sticky headers.

---

## 6. Anti-Patterns (Review Rejections)

- Desktop-first CSS overriding large layouts down to mobile with dozens of `max-md:*` patches.
- Fixed pixel container widths (`w-[1200px]`) causing horizontal scroll on laptops/tablets.
- Using `h-screen` (`100vh`) on full-height mobile sheets/drawers instead of `h-dvh`.
- Rendering actions strictly on row `hover` with no mobile/keyboard path to invoke them.
- Sub-16px mobile text inputs triggering disruptive Safari focus zoom.
- Shipping `overflow-x-hidden` on `<body>` to mask broken layout overflow instead of fixing the overflowing child (`min-w-0`).
