# Emilkowalski Skills Adapter

> **Source ID:** `emilkowalski` | **Env Var:** `EMILKOWALSKI_SKILLS_PATH` | **Vendor Policy:** Reference only — do NOT copy external skill files into `developer-os`.

## Binding Constraints When Using Emilkowalski Skills

1. **Always load first:** [../../ui-ux/motion-microinteractions.md](../../ui-ux/motion-microinteractions.md) and [../../ui-ux/accessibility-wcag.md](../../ui-ux/accessibility-wcag.md).
2. **GPU-Composited Only:** Restrict animations to `transform` and `opacity` (avoid animating `width`, `height`, `top`, `left`, or expensive blurs on large surfaces).
3. **Reduced Motion:** Honor `prefers-reduced-motion: reduce` globally across CSS and Motion (`<MotionConfig reducedMotion="user">`).
4. **Interruptibility & Restraint:** Micro-interactions stay crisp (120–250ms), interruptible, and never block form submission or enterprise data-grid workflows.
5. **Mobile / 3D Parity:** On React Native run animations on the UI thread (Reanimated); on R3F clamp `delta` and keep animations off React state.

## Fallback When Clone Is Unavailable

Use [../../ui-ux/motion-microinteractions.md](../../ui-ux/motion-microinteractions.md) and [../../frontend/animations.md](../../frontend/animations.md).
