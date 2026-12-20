# Camera, Controls, Interactions & Raycasting Specification

> **Scope:** Ergonomic camera rigs, orbit/zoom clamping, damping, smooth preset transitions, high-speed raycasting (BVH), scroll-linked camera paths, and pointer/touch conflict resolution.  
> **Companion:** [r3f-architecture.md](./r3f-architecture.md) · [accessibility-fallback.md](./accessibility-fallback.md) · [performance.md](./performance.md)

---

## 1. Camera Rig & Comfort Defaults (`MUST`)

- **Field of view (FOV):** `32°–42°` for product/configurator/architectural showcase (natural telephoto feel, minimal barrel distortion). `45°–55°` for walkable interiors/worlds. Avoid `> 70°` fisheye distortion on product hero shots.
- **Near / far ratio:** Keep `far / near <= 1000–2000` (e.g., `near: 0.1, far: 150`) to maintain crisp 24-bit depth buffer precision and eliminate z-fighting flicker.
- **Framing & safe margins:** Account for overlapping DOM HUD chrome (header, side drawer, bottom controls) by offsetting camera target slightly or computing bounding-box fit distance (`Box3` + FOV trig) so the subject never hides behind the sidebar or bottom CTA.
- **Explicit limits on `OrbitControls`:** Users must **never** lose the model in empty space, clip underground, or zoom inside geometry:
  ```tsx
  <OrbitControls
    makeDefault
    enableDamping
    dampingFactor={0.07}
    enablePan={false}                  // Enable only for floorplans/maps/CAD
    minDistance={2.2}                  // Prevents clipping inside mesh
    maxDistance={8.5}                  // Prevents losing model into void
    minPolarAngle={0.2}                // Prevents gimbal snap at exact zenith
    maxPolarAngle={Math.PI / 2 - 0.04} // Prevents clipping under floor plane
  />
  ```

---

## 2. Preset Transitions & User Interruptibility (`MUST`)

When clicking a camera view preset (`Front`, `Side`, `Interior`, `Reset View`):
- Smoothly interpolate both `camera.position` and `controls.target` using damped easing (`~0.5–0.9s`).
- **Interrupt immediately on user input:** Listening to `controls`'s `start` event cancels any active transition instantly so the camera never fights the user's mouse or thumb!
- Under `prefers-reduced-motion: reduce`, **snap directly** to the preset angle (zero swooping flight).
- Always provide an unmistakable **Reset view** button (and `R` keyboard shortcut) in interactive viewers.

---

## 3. Touch, Scroll & Pointer Conflict Prevention

Embedded 3D canvases inside scrollable marketing/product pages easily hijack page scrolling:
- **On page-embedded heroes/sections:** Disable scroll-wheel zoom (`enableZoom={false}`) unless the user explicitly clicks *"Interact"* or holds `Ctrl`/`Cmd` — otherwise scrolling down the page gets trapped zooming the 3D scene!
- Set CSS `touch-action: pan-y;` on non-panning embedded viewers so vertical mobile swipes still scroll the page smoothly. Reserve `touch-action: none` exclusively for full-screen dedicated configurators/editors.
- Distinguish **click vs drag-orbit**: ignore `onClick` selection handlers when pointer moved `> 5px` between `pointerdown` and `pointerup` (R3F exposes `event.delta`).

---

## 4. Raycasting & Hit-Testing Performance

Standard Three.js raycasting tests every triangle of every mesh on pointer move — **catastrophically slow** on `100k+` triangle CAD/product models:

1. **Invisible proxy hit volumes:** Attach pointer events (`onClick`, `onPointerOver`) to simple low-poly bounding meshes (`Box`/`Sphere`/`Capsule`, `visible={false}` with `material` skipped or `colorWrite={false}`? **Note:** `visible={false}` skips raycasting! Keep `visible={true}` with `<meshBasicMaterial transparent opacity={0} depthWrite={false} />`).
2. **Disable raycasting on decorative meshes:** Set `raycast={() => null}` on particles, dust, backgrounds, floors, and non-interactive trim.
3. **BVH acceleration (`three-mesh-bvh`):** Mandatory for high-poly selectable meshes (`> 20k` triangles) — drops raycast cost from O(N) ms to O(log N) microseconds!
4. **Stop event propagation:** Call `e.stopPropagation()` on interactive R3F pointer handlers so clicking the foreground part doesn't fire handlers on obscured meshes behind it.
5. **Cursor feedback:** Toggle `document.body.style.cursor = 'pointer'` on `onPointerOver` and **reset to `'auto'`** on `onPointerOut` AND component unmount (prevents stuck pointer cursor after route switch!).

---

## 5. Scroll-Driven Camera Rigs

- Read native window scroll progress (or Lenis/container offset) into a **mutable ref/store field** inside `useFrame` — never pipe `window.scrollY` through React `useState`!
- Keep `pointer-events: none` on purely decorative background `<Canvas>` layers so underlying page links, text selection, and buttons remain natively interactive.
- Under `prefers-reduced-motion: reduce`, render the key resting composition frame (or subtle static camera crossfade) without dizzying dolly/rotation sweeps.

---

## 6. HTML Annotations (`<Html>`) Discipline

- Keep floating DOM labels minimal (`<= 4–6` visible simultaneously) with distance/occlusion handling so labels never overlap into clutter.
- Use `transform={false}` screen-projected `<Html>` for crisp text sharpness (CSS 3D `transform` blurs text on non-integer zoom/DPR).
- **Accessible DOM alternative:** Mirror annotation content in a semantic HTML list/tabs below or beside the canvas so keyboard and screen-reader users access every spec effortlessly.
