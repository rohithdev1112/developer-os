# 3D Accessibility & Non-WebGL Fallback Specification

> **Scope:** Progressive enhancement, WebGL capability detection, static/poster fallbacks, reduced motion compliance, keyboard camera control, screen-reader parity, and vestibular safety for WebGL/R3F features.  
> **Companion:** [../ui-ux/accessibility-wcag.md](../ui-ux/accessibility-wcag.md) · [r3f-architecture.md](./r3f-architecture.md) · [scene-graph-lifecycle.md](./scene-graph-lifecycle.md)

---

## 1. Progressive Enhancement Principle (`MUST`)

WebGL is an **enhancement layer — never a single point of failure**. A user must still understand the product, read specs, configure variants, and complete conversion/checkout even when:
- WebGL is disabled or unsupported (corporate VDI, old hardware, Tor/strict privacy browsers, headless bots/crawlers).
- GPU context crashes or gets evicted (`webglcontextlost`).
- Hardware is severely constrained (battery saver, low RAM).
- User prefers reduced motion or uses a keyboard + screen reader exclusively.

---

## 2. WebGL Capability Detection

Check WebGL2/WebGL1 availability **before** importing heavy 3D bundles when possible (or inside the lazy client shell):

```ts
export function isWebGLAvailable(): boolean {
  if (typeof window === 'undefined') return false;
  try {
    const canvas = document.createElement('canvas');
    const gl =
      canvas.getContext('webgl2', { failIfMajorPerformanceCaveat: false }) ||
      canvas.getContext('webgl', { failIfMajorPerformanceCaveat: false });
    return Boolean(gl);
  } catch {
    return false;
  }
}
```

- Also consider `navigator.connection?.saveData` — on metered Data Saver connections, show the crisp static poster with an explicit `"Load interactive 3D (1.8 MB)"` button instead of silently downloading megabytes!
- Wrap `<Canvas>` in a React `ErrorBoundary` catching runtime WebGL initialization failures, shader compile exceptions, and corrupt GLB fetch errors — never render a broken blank box.

---

## 3. Multi-Tier Fallback Strategy

| Failure / Environment | Required Fallback UI |
|---|---|
| **Pre-load / SSR / Lazy loading** | High-res AVIF/WebP static render matching exact camera angle & `aspect-ratio` (`CLS = 0`), optional subtle non-blocking progress bar (`"Loading 3D view..."`) |
| **No WebGL / Software GPU crash / Context lost** | Same static high-res render (or multi-angle image gallery / turntable) + full working DOM variant selector, specs, and CTA + optional `"Try restoring 3D view"` button on context loss |
| **GLB asset fetch failure (network / 404)** | Static poster + concise inline notice + `Retry 3D load` button |
| **Data Saver (`saveData: true`)** | Static poster + opt-in `"Explore in 3D"` button showing asset size |

---

## 4. Vestibular Safety & `prefers-reduced-motion` (`MUST`)

- Detect via `window.matchMedia('(prefers-reduced-motion: reduce)')` and subscribe to live OS changes.
- When reduced motion is active:
  - **Stop** auto-rotation turntables, floating bobbing, parallax mouse-follow cameras, particle storms, and scroll-linked swooping flights.
  - **Snap** camera presets cleanly instead of flying across the scene.
  - **Retain** direct user-initiated rotation/inspection (user explicitly dragging the model is safe and expected).
- **Seizure / photosensitivity safety (WCAG 2.2 SC 2.3.1):** Never flash bright lights, strobe post-processing, or rapid color inversions (`> 3` flashes per second).

---

## 5. Keyboard & Screen-Reader Parity (`MUST`)

Because `<canvas>` is an opaque bitmap to assistive tech, mirror meaning and controls into real semantic DOM:

1. **Accessible container semantics:** Provide concise `role="img"` + `aria-label` (for decorative-enhanced product view) OR `role="region"` + `aria-label="Interactive 3D viewer for [Product Name]"` when containing overlaid DOM controls.
2. **Purely decorative background 3D:** Apply `aria-hidden="true"` and `tabIndex={-1}` on `<canvas>` so screen readers skip noise cleanly.
3. **DOM controls drive the scene:** Variant swatches, part selectors, camera view buttons (`Front`, `Side`, `Top`, `Reset`), and zoom `+/-` buttons are real native `<button>`s positioned outside/over the canvas with crisp visible `:focus-visible` rings (`>= 3:1` contrast over the 3D scene background!).
4. **Optional keyboard orbit:** When canvas wrapper receives keyboard focus (`tabIndex={0}`), `Arrow` keys step yaw/pitch gently, `+`/`-` zoom within clamped bounds, and `R` resets view. Display a subtle focusable help hint only when focused.
5. **State announcements:** When a user selects a variant or switches view via DOM controls, update a polite `aria-live="polite"` region (`"Finish updated to Matte Titanium. Showing Side view."`).
6. **Accessible contrast on HUD overlays:** Never place thin low-contrast white text directly over a rotating 3D scene whose bright highlights pass behind it — back HUD controls/badges with a translucent semantic pill (`backdrop-filter: blur(8px)` + solid semi-opaque fill meeting `>= 4.5:1` worst-case contrast).

---

## 6. Verification Checklist

- [ ] Tested with WebGL disabled (Chrome flag or forced fallback): page remains fully readable, interactive, and convertible.
- [ ] Tested `WEBGL_lose_context`: graceful transition to static poster + zero unhandled errors.
- [ ] `prefers-reduced-motion: reduce` stops auto-orbit, scroll sweeps, and camera flight transitions.
- [ ] Full keyboard navigation reaches every variant, annotation, camera preset, and reset button with crisp focus ring contrast.
- [ ] Purely decorative canvases marked `aria-hidden="true"` with zero focus trap.
- [ ] Container `aspect-ratio` locked across SSR fallback → hydrated canvas swap (`CLS = 0`).
