# Motion & Micro-Interactions Specification

> **Scope:** Physics-based, interruptible, GPU-composited UI animation system aligned with [Emilkowalski Motion Principles](../skills/emilkowalski-skills.md). Applies to CSS, Motion (Framer Motion), and React portals/overlays.  
> **Companion:** [design-tokens.md](./design-tokens.md) · [accessibility-wcag.md](./accessibility-wcag.md) · [ux-states.md](./ux-states.md)

---

## 1. Fundamental Principles (`MUST`)

1. **Purposeful & subordinate.** Motion explains spatial origin, state continuity, and cause-and-effect. It must never block a power user waiting to click the next button or read text.
2. **Interruptible by default.** Favor damped springs or CSS transitions over locked keyframe sequences. Clicking a toggle or closing a drawer mid-flight `MUST` smoothly reverse velocity from the current interpolated position — never snap or queue.
3. **Origin-aware geometry.** Popovers, menus, tooltips, and context cards scale from their anchor (`transform-origin` computed by positioning library, e.g., Radix/Floating UI `--radix-popper-transform-origin`), never from the screen center.
4. **GPU-composited properties only.** Animate `transform` (`translate`, `scale`, `rotate`), `opacity`, and (sparingly) `clip-path`.
   - **Forbidden (`MUST NOT`):** Animating `width`, `height`, `top`, `left`, `right`, `bottom`, `padding`, `margin`, `border-width`, or continuous `filter: blur()` over large regions — these force layout/paint on every frame and drop below 60fps.
   - Exception: height accordions implemented cleanly with CSS `grid-template-rows: 0fr → 1fr` (or FLIP/Motion `layout` transform projection) avoiding raw pixel height thrash.
5. **No `blur()` abuse or invisible LCP.** Keep backdrop-filter static or modest (`<= 12px`) on small overlays; never gate hero LCP text behind `opacity: 0` waiting for JS hydration.

---

## 2. Duration & Easing Curves

Exits are always **20–30% faster** than entrances — things leaving the screen should get out of the user's way immediately.

### Canonical Easing Tokens
```css
:root {
  --ease-out-expo:  cubic-bezier(0.22, 1, 0.36, 1);   /* Default entrance & settle */
  --ease-out-quart: cubic-bezier(0.25, 1, 0.5, 1);    /* Crisp buttons, tooltips, tabs */
  --ease-in-out:    cubic-bezier(0.4, 0, 0.2, 1);     /* On-screen state morphs (switch, indicator) */
  --ease-in-exit:   cubic-bezier(0.64, 0, 0.78, 0);   /* Decisive exit acceleration */
}
```

### Spring Configurations (Motion / React Spring)

| Preset | `stiffness` | `damping` | `mass` | Use Case |
|---|---|---|---|---|
| **Snappy UI** | `450` | `34` | `0.8` | Tabs pill, toggle thumb, popover scale, dropdown |
| **Sheet / Drawer** | `380` | `34` | `0.9` | Slide-over panels, mobile bottom sheets |
| **Tactile Press** | `520` | `30` | `0.6` | Button press release, card lift (zero visible wobble) |
| **Editorial** | `220` | `28` | `1.0` | Marketing hero elements, section reveals |

> **Calibration rule:** Enterprise CRM/ERP/Billing UIs use **critically damped or slightly over-damped springs** (zero playful bounce). Use under-damped bounce only when physics/playfulness genuinely fits brand character.

### Timing Budget Table

| Interaction | Enter | Exit | Curve / Physics |
|---|---|---|---|
| Button press (`:active`) | `80ms` | `120ms` | `scale(0.98)`, `--ease-out-quart` |
| Tooltip (after `250ms` hover delay; `0ms` when hopping between adjacent tooltips) | `120ms` | `80ms` | `opacity` + `scale(0.96 → 1)` + `4px` offset |
| Dropdown / Context menu / Combobox | `150ms` | `100ms` | `transform-origin` anchored, `scale(0.96 → 1)` |
| Toggle switch / Checkbox mark | `150ms` | `120ms` | Snappy spring / SVG `stroke-dashoffset` |
| Active tab underline / pill (`layoutId`) | `200ms` | — | Snappy UI spring |
| Centered Dialog / Modal | `200ms` | `140ms` | `opacity` + `scale(0.97 → 1)`, backdrop fade |
| Drawer / Slide-over / Bottom Sheet | `260ms` | `180ms` | Sheet spring, velocity-aware swipe dismiss |
| Toast Notification | `220ms` | `160ms` | Slide from anchor edge + fade, stack collapse |
| Accordion / Disclosure | `200ms` | `150ms` | `grid-template-rows` + inner `opacity` |
| Page Hero / Route Reveal (Marketing) | `320–500ms` | — | `--ease-out-expo`, subtle `12–16px` Y translate, CSS-first |

---

## 3. Component Interaction Specs

### A. Buttons (Tactile Press Feedback)
- Immediate visual response on pointer-down: `active:scale-[0.98]` (avoid on huge full-width banners; use subtle `translateY(1px)` or background darkening instead).
- Disable hover transitions on touch devices using `@media (hover: hover)` so tapped buttons do not stick in hover state.

### B. Modals & Dialogs
- Animate scale from `0.97 → 1` (never `0 → 1`, which feels dizzying and amateur).
- Fade backdrop simultaneously from `0 → 1` with `pointer-events` cleared immediately on exit start so users can interact with the underlying page without waiting `140ms`.
- Do not trap keyboard focus or block form submission while exit animation finishes.

### C. Drawers & Bottom Sheets
- Slide strictly along `translate3d(x, y, 0)`.
- Mobile bottom sheets support **pointer drag-to-dismiss**:
  - Track vertical drag offset (`deltaY`), add rubber-band resistance when dragging upward past `0`.
  - Dismiss if released with `velocity > 500px/s` OR `deltaY > 30%` of sheet height; otherwise spring back preserving release velocity.
  - Lock body scroll (`overscroll-behavior: contain`) without causing scrollbar layout jump (`scrollbar-gutter: stable`).

### D. Toast Stacking (Sonner-Pattern)
- Enter from bottom-right (desktop) or top-center (mobile, avoiding thumbs/keyboards).
- Stack up to 3 visible toasts with subtle scale/offset depth (`scale(1 - i * 0.05)`, `translateY`); expand cleanly on hover/focus and **pause auto-dismiss timer** on hover, focus, or tab blur (`document.hidden`).
- Support swipe-to-dismiss along the horizontal axis.

### E. Tooltips (Warm-Up Skip)
- Delay first tooltip `250–350ms` to avoid flashing during cursor sweeps.
- Once one tooltip is open, keep a `~300ms` "warm" window where hovering sibling triggers opens their tooltips instantaneously (`0ms` delay, instant cross-fade).

### F. Shared-Element Tab Indicator (`layoutId`)
- Use a single animated pill/underline moving via transform projection (`layoutId` in Motion) rather than flickering per-tab border colors. Scope `layoutId` inside `<LayoutGroup id={uniqueId}>` so two tab bars on one page never collide.

---

## 4. Reduced Motion Accessibility (`MUST`)

Respect `prefers-reduced-motion: reduce` at the root application layer:

```tsx
// Root provider (Motion / Framer Motion)
import { MotionConfig } from 'motion/react';

export function AppProviders({ children }: { children: React.ReactNode }) {
  return <MotionConfig reducedMotion="user">{children}</MotionConfig>;
}
```

```css
/* Global CSS safety net */
@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after {
    animation-duration: 0.01ms !important;
    animation-iteration-count: 1 !important;
    transition-duration: 0.01ms !important;
    scroll-behavior: auto !important;
  }
}
```

- When reduced motion is active, **do not remove state feedback entirely** — replace translations, parallax, and zooms with quick (`100ms`) opacity cross-fades or crisp instant state changes.
- Avoid `will-change: transform` permanently on hundreds of list items; apply only during active drag/transition to avoid GPU memory exhaustion.

---

## 5. High-Frequency Enterprise Rules

- **Data tables & keyboard navigation:** Row selection, cell focus ring movement, and sort arrow swaps `MUST` be instantaneous or `<= 80ms`.
- **No looping ambient motion** (pulsing dots, shimmering icons, bouncing CTAs) in CRM/ERP/Billing dashboards except genuine live-stream/sync indicators that stop on settle.
- **Avoid animating scroll-linked layouts** in ways that trigger `ResizeObserver` loops or scroll-jacking.

---

## 6. Verification Checklist

- [ ] DevTools Performance panel: animated transitions produce **zero Layout (purple)** spikes inside composited frames (60fps / `16.6ms` frame budget; 120fps on ProMotion).
- [ ] Spam-clicking toggles, drawers, and dropdowns reverses mid-flight smoothly with no snap or duplicate overlays.
- [ ] Popovers/menus originate visually from their trigger element.
- [ ] OS "Reduce Motion" enabled: slides/parallax/zooms suppressed, all workflows still communicate state clearly.
- [ ] Toasts pause auto-dismiss on hover/focus and while browser tab is inactive.
