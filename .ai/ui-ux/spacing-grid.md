# Spacing Grid, Layout Rhythm & Elevation Specification

> **Scope:** 4px/8px spatial grid, layout containers, enterprise density modes, border radius nesting, and deterministic z-index stacking scale.  
> **Companion:** [design-tokens.md](./design-tokens.md) · [responsive-design.md](./responsive-design.md) · [data-tables-grids.md](./data-tables-grids.md)

---

## 1. Base-4 / Base-8 Spatial System (`MUST`)

All padding, margin, gap, and component dimensions derive from a **4px (`0.25rem`) sub-grid** with **8px (`0.5rem`)** as the primary structural step. Arbitrary magic numbers (`13px`, `19px`, `27px`) are prohibited unless matching an optical icon alignment or hairline border offset.

| Token | Value (`rem` / `px`) | Primary Use |
|---|---|---|
| `--space-0.5` | `0.125rem` / `2px` | Hairline offsets, badge fine alignment, inline icon nudge |
| `--space-1` | `0.25rem` / `4px` | Icon-to-text gap inside compact chips, tight label-to-hint gap |
| `--space-1.5` | `0.375rem` / `6px` | Compact control vertical padding, label-to-input gap |
| `--space-2` | `0.5rem` / `8px` | Micro component gap, button icon gap, toolbar tight group |
| `--space-3` | `0.75rem` / `12px` | Input horizontal padding, compact card padding, menu item gap |
| `--space-4` | `1rem` / `16px` | Standard card padding (mobile), grid gutter, form field stack gap |
| `--space-5` | `1.25rem` / `20px` | Comfortable card padding, dialog horizontal inset |
| `--space-6` | `1.5rem` / `24px` | Desktop page gutter, card-to-card section gap, modal padding |
| `--space-8` | `2rem` / `32px` | Major section break inside app pages, form group divider gap |
| `--space-10` | `2.5rem` / `40px` | Marketing sub-section gap |
| `--space-12` | `3rem` / `48px` | Marketing section padding (mobile) |
| `--space-16` | `4rem` / `64px` | Marketing section vertical rhythm (tablet) |
| `--space-24` | `6rem` / `96px` | Marketing hero / major band separation (desktop) |

### Law of Proximity
Internal padding **must be less than or equal to** external spacing between sibling groups:
- Label → Input: `6px` (`--space-1.5`)
- Field → Field: `16px` (`--space-4`)
- Form Section → Form Section: `32px` (`--space-8`)
- Card Padding: `16–24px` (`--space-4` to `--space-6`)

This makes grouping legible without heavy nested borders or divider clutter.

---

## 2. Enterprise Density Modes

Support semantic density tokens (`[data-density="compact" | "default" | "comfortable"]`) for power-user CRM/ERP tables and workspaces:

| Token | Compact | Default | Comfortable |
|---|---|---|---|
| `--control-height-sm` | `28px` | `32px` | `36px` |
| `--control-height-md` | `32px` | `36px` | `40px` |
| `--control-height-lg` | `36px` | `40px` | `44px` |
| `--table-row-height` | `32px` | `40px` | `48px` |
| `--table-cell-px` | `8px` | `12px` | `16px` |
| `--card-padding` | `12px` | `20px` | `24px` |
| `--page-gap` | `12px` | `20px` | `24px` |

> **Coarse pointer override:** Regardless of desktop density preference, touch devices (`@media (pointer: coarse)`) `MUST` keep interactive hit targets `>= 44x44px` via padding or invisible hit-slop (`::after` pseudo-element) without inflating visual chrome unnecessarily.

---

## 3. Structural Grid & Container Widths

| Surface | Max Width | Columns | Gutter | Outer Padding |
|---|---|---|---|---|
| **Mobile (`< 640px`)** | `100%` | 4 | `12–16px` | `16px` |
| **Tablet (`640–1023px`)** | `100%` | 8 | `16px` | `24px` |
| **App Workspace (Fluid)** | `100%` (capped `1600px` for prose/dashboards; full-bleed for wide tables/kanban) | 12 | `16–20px` | `24px` |
| **Form / Settings Detail** | `720px–840px` | 1–2 | `20px` | `24px` |
| **Marketing / Landing** | `1280px` (`max-w-7xl`) | 12 | `24px` | `24–32px` |
| **Editorial / Docs Prose** | `680px–720px` (`~65ch`) | 1 | — | `24px` |

### App Shell Geometry (Fixed Reference)
- **Top header bar:** `52px` or `56px` height, sticky `top: 0`.
- **Primary sidebar (expanded):** `240px–256px` (`collapsible` to `64px` icon rail with tooltips).
- **Contextual inspector / detail drawer:** `380px–520px` (capped at `100vw` on mobile).
- **Main content scroll region:** `min-w-0 flex-1` — omitting `min-w-0` causes flex children with tables/code blocks to overflow the viewport.

---

## 4. Nested Border Radius Rule (Optical Concentricity)

Inner radius `MUST` equal outer radius minus padding (clamped at `>= 2px`):

```text
R_inner = max(2px, R_outer - padding)
```

Examples:
- Card (`radius: 12px`, `padding: 8px`) → inner thumbnail/pill: `radius: 4px`.
- Modal (`radius: 16px`, `padding: 20px`) → inner buttons/inputs: `radius: 6px–8px` (standard control radius).
- Toolbar segmented control (`radius: 8px`, `padding: 3px`) → active thumb: `radius: 5px`.

Mismatched concentric radii (`16px` outer + `16px` inner with `8px` gap) create pinched corners that read as sloppy craftsmanship.

---

## 5. Deterministic Z-Index Stacking Scale

Never invent `z-[999]` or `z-[99999]`. Establish one shared stacking contract and create CSS isolation (`isolation: isolate`) inside components with local layering (sticky headers inside tables, card badges):

```css
:root {
  --z-base:      0;
  --z-sticky:   10;  /* Sticky table headers, pinned columns, filter bars */
  --z-header:   20;  /* Global app topbar / sidebar */
  --z-backdrop: 40;  /* Scrim behind drawers/modals */
  --z-drawer:   50;  /* Slide-over panels, mobile nav drawer */
  --z-modal:    60;  /* Centered dialogs, command palette */
  --z-popover:  70;  /* Dropdowns, comboboxes, datepickers (portaled above modals) */
  --z-tooltip:  80;  /* Transient hover/focus tooltips */
  --z-toast:    90;  /* System notifications */
}
```

- Popovers, dropdowns, and tooltips rendered inside modals/overflow-hidden tables **must portal to `document.body`** (or use native HTML `popover` / top-layer `<dialog>`) to escape clipping contexts and honor the global scale.

---

## 6. Verification Checklist

- [ ] No arbitrary pixel margins/paddings outside the 4px/8px grid.
- [ ] Flex/grid main content containers include `min-w-0` to prevent table/code blowouts.
- [ ] Law of proximity holds: label-to-input `<` field-to-field `<` section-to-section.
- [ ] Zero ad-hoc `z-index` values outside semantic tokens; popovers inside modals/tables render unclipped.
- [ ] Coarse-pointer touch targets verified `>= 44x44px`.
