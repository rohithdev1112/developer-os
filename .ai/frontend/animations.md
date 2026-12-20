# Animation & Motion Engineering Standards

> **Scope:** GPU-composited micro-interactions, physics/easing discipline, interruptibility, reduced-motion compliance, and layout/route animation performance in React / Next.js.  
> **Companion:** [performance.md](./performance.md), [accessibility.md](./accessibility.md), [components.md](./components.md).

---

## 1. Core Motion Principles

1. **Purposeful, not decorative.** Every animation must clarify spatial continuity, confirm feedback, or smooth state change. In high-frequency productivity apps (CRM/ERP/billing), keep UI snappy—never delay user tasks with theatrical choreography.
2. **GPU-composited properties only.** Animate strictly **`transform`**, **`opacity`**, and (sparingly) **`clip-path`**. Animating layout properties (`width`, `height`, `top`, `left`, `margin`, `padding`, `border-width`) triggers main-thread reflow and drops frames—see [../memory/forbidden-patterns.md](../memory/forbidden-patterns.md) `Q7`.
3. **Interruptible & stateless.** Rapid repeated triggers (spam-clicking tabs, toggling drawers, hovering fast) must retarget smoothly from the current animated position—never queue or lock input behind finished-callback chains.
4. **Reduced motion is mandatory.** Respect `prefers-reduced-motion: reduce` globally (swap spatial translations/bounces for instant swaps or subtle 100–150ms opacity crossfades).

---

## 2. Duration & Easing System

| Interaction | Duration | Curve / Spring |
|---|---|---|
| Micro-feedback (button press, hover, checkbox) | `100ms–160ms` | `cubic-bezier(0.2, 0, 0, 1)` (crisp ease-out) |
| Popovers, dropdowns, tooltips | `140ms–200ms` | Scale `0.96 → 1` + opacity, `origin-*` anchored to trigger |
| Drawers, modals, sheets | `220ms–320ms` | `cubic-bezier(0.32, 0.72, 0, 1)` (iOS-like decelerate) |
| Exiting elements | ~20–30% faster than enter | `ease-in` or brisk ease-out (never sluggish exits) |
| List / tab active indicator | `200ms–260ms` | Shared-element spring (`stiffness: 420, damping: 36`) |

- **Never use `transition-all`.** Explicitly list transitioned properties (`transition-[color,background-color,border-color,opacity,transform]`) so unintended layout properties never animate.
- Scale press feedback subtly (`active:scale-[0.98]`), never cartoonishly.
- Never scale modals from `0`—start from `0.95` + opacity `0` for natural physical presence.
- Anchor popover/menu zoom transforms to the Radix/CSS trigger origin (`origin-[var(--radix-popover-content-transform-origin)]`).

---

## 3. CSS vs. Motion Library Selection

| Use Case | Tool |
|---|---|
| Hover, focus, active, checkbox, enter/exit CSS transitions | **Native CSS transitions / `@starting-style`** (zero JS cost) |
| Radix/Headless dialog & popover open/close | CSS animations bound to `data-[state=open]` / `data-[state=closed]` |
| Shared-layout (`layoutId`), spring physics, drag gestures, complex exit orchestration | **`motion` (Framer Motion)** wrapped with `<MotionConfig reducedMotion="user">` |
| Scroll-linked subtle parallax/progress | CSS `animation-timeline: scroll()` with progressive fallback |

### Reduced-Motion Enforcement
In Tailwind CSS:
```tsx
<div className="transition-transform duration-200 ease-out hover:-translate-y-0.5 motion-reduce:transition-none motion-reduce:hover:translate-y-0" />
```

When using `motion/react` (Framer Motion):
```tsx
'use client';

import { MotionConfig } from 'motion/react';
import type { ReactNode } from 'react';

export function MotionProvider({ children }: { readonly children: ReactNode }) {
  return <MotionConfig reducedMotion="user">{children}</MotionConfig>;
}
```

- When importing `motion/react` in large apps, prefer `LazyMotion` with `domAnimation` features to keep client JS bundle overhead small (do not bundle full 3D/layout engine on pages that only fade cards).

---

## 4. `will-change` & Compositor Hygiene

- Apply `will-change: transform, opacity` **only** transiently or on known active-animation layers (never globally on `*` or 500 table rows—excessive compositor layers exhaust GPU memory on mobile).
- Keep continuous animations (`animate-pulse`, `animate-spin`) strictly on active loading states, paused/hidden when off-screen or reduced-motion.
- Never block keyboard focus or pointer interaction (`pointer-events-none` on exiting overlays immediately upon close start).

---

## 5. Anti-Patterns (Review Rejections)

- Animating `height: auto`, `width`, `top`, `left`, `margin`, or `filter: blur(...)` heavily across large surfaces (use `grid-template-rows: 0fr → 1fr` or `transform` instead).
- Using `transition-all` on interactive cards, table rows, or containers.
- Skipping `<MotionConfig reducedMotion="user">` or `motion-reduce:*` variants.
- Auto-playing bouncing, pulsing, or parallax animations on dense business forms/tables.
- Locking buttons or route navigation until a decorative animation completes.
- Starting modal/popover enter animations from `scale(0)`.
