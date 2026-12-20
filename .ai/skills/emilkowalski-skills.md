# Emilkowalski Skills Integration Guide (Motion & Interaction Craft)

> **Scope:** Physics-based UI motion, micro-interactions, drawers/sheets/popovers, tactile feedback, and animation performance across web (CSS / Motion) and React Native (Reanimated).  
> **Companion:** [../rules/tailwind.md](../rules/tailwind.md), [../rules/performance.md](../rules/performance.md), [../rules/react.md](../rules/react.md).

---

## 1. Core Motion Principles (`MUST`)

1. **Purposeful & fast:** UI animations guide spatial orientation and confirm state — they never delay power users.
   - Micro-interactions (buttons, toggles, tooltips, menus): `120ms–180ms`.
   - Overlays, drawers, modals, accordions: `200ms–300ms`.
   - Page/layout hero entrances: `300ms–500ms` (rarely longer).
2. **Physics & easing discipline:**
   - Entrances / state settles: strong **ease-out** (`cubic-bezier(0.22, 1, 0.36, 1)`) or damped spring (`stiffness: 380–450, damping: 30–36, mass: 0.8`).
   - Exits: faster, crisp **ease-in** or quick ease-out (exits should be ~20–30% shorter than entrances).
   - Never use linear easing for spatial movement or exaggerated bouncy springs on enterprise CRM/ERP/Billing UIs.
3. **Origin-aware animations:** Popovers, dropdowns, and context menus scale from their trigger (`transform-origin`), not from the viewport center.
4. **Interruptible & gesture-friendly:** Prefer springs or CSS transitions over locked keyframes so rapid clicks/toggles reverse smoothly mid-flight without snapping.
5. **GPU-composited properties only:** Animate `transform`, `opacity`, and (sparingly) `clip-path`. Never animate `width`, `height`, `top`, `left`, `padding`, `margin`, or continuous `filter: blur()`.

---

## 2. Accessibility & Reduced Motion (`MUST`)

```tsx
// CSS / Tailwind
className="transition-transform duration-150 ease-out active:scale-[0.98] motion-reduce:transition-none motion-reduce:active:scale-100"
```

- Respect `prefers-reduced-motion: reduce` globally (Motion `<MotionConfig reducedMotion="user">`, Reanimated `useReducedMotion()`). Replace large slides/parallax with subtle instant opacity fades or no motion.
- Never block keyboard focus, tab order, or form submission while an exit animation runs.

---

## 3. Enterprise vs Marketing Motion Calibration

| Product Surface | Motion Tone | Do | Don't |
|---|---|---|---|
| **CRM / ERP / Billing tables & forms** | Crisp, restrained, zero fatigue | Subtle row highlight, instant modal fade+scale (`0.97 → 1`), press feedback | Looping pulse badges, bouncy numbers, slow 600ms drawer transitions |
| **Marketing / Landing pages** | Editorial, tactile, memorable | Scroll-linked GPU reveals, staggered hero headline, interactive card tilt | Hijacking scroll, illegible text waiting for fade-in, LCP delayed by opacity:0 |
| **Mobile (React Native)** | Native 60/120fps gesture parity | Velocity-preserving sheet dismiss, haptic feedback on decisive actions | JS-thread `Animated` loops competing with `FlashList` scroll |
