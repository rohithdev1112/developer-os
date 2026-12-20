# 3D / Three.js / React Three Fiber Review Rubric

> **Purpose:** Prevent GPU memory leaks, frame-rate collapse, oversized bundles, SSR crashes, accessibility failures, and motion sickness in WebGL / Three.js / R3F features.  
> **Enforced by:** [../agents/three-d.md](../agents/three-d.md) and [../agents/reviewer.md](../agents/reviewer.md).

---

## 1. Frame-Loop Purity & GPU Memory Lifecycle

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Calling React `setState` inside `useFrame` or `requestAnimationFrame` (`Q3`) | Mutate Three.js object/material/uniform refs directly |
| `BLOCKER` | Un-disposed `BufferGeometry`, `Material`, `Texture`, `RenderTarget`, or `ShaderMaterial` on unmount/swap (`Q4`) | Audit every manual creation / loader / hook for `.dispose()` cleanup |
| `BLOCKER` | Missing `ErrorBoundary`, `webglcontextlost` listener, or non-WebGL fallback poster (`Q4`) | Simulate WebGL disabled & context loss; verify clean static fallback |
| `HIGH` | Allocating `new THREE.Vector3()`, `Matrix4`, `Color`, `Quaternion`, or geometries/materials inside `useFrame` | Hoist reusable scratch instances outside loop/component |
| `HIGH` | Unclamped `delta` passed to physics/interpolation (massive jump after tab background/switch) | Require `Math.min(delta, 0.1)` |
| `HIGH` | Eager `three`/R3F import in SSR/Next.js critical route bundle (hydration crash or bloated LCP JS) | Verify `next/dynamic(..., { ssr: false })` + separate lazy chunk |

---

## 2. Performance Budgets & Asset Pipeline

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Uncapped `dpr` (`window.devicePixelRatio` at 3x–4x on mobile) causing GPU thermal throttling / crash | Require `dpr={[1, 2]}` max (or adaptive lower bound on weak GPUs) |
| `HIGH` | Exceeding budgets without waiver: `> 150` draw calls / `> 500k` tris (desktop hero), `> 60` draw calls / `> 100k` tris (mobile) | Inspect renderer stats (`gl.info.render.calls`, `triangles`) |
| `HIGH` | Shipping uncompressed multi-MB `.obj`/`.gltf` or 4K/8K raw PNG/EXR textures on web | Require Draco/Meshopt `.glb` + KTX2/WebP sized `<= 1024–2048px` |
| `HIGH` | Duplicate meshes rendered individually instead of `InstancedMesh` (explosion of draw calls) | Batch repeated geometry with `InstancedMesh` / merged buffers |
| `MEDIUM` | Continuous `frameloop="always"` when scene is static or scrolled offscreen / tab hidden | Pause animation with IntersectionObserver / `frameloop="demand"` |
| `MEDIUM` | Multiple dynamic shadow-casting lights or heavy un-budgeted post-processing passes (`Bloom`, `SSAO`, `DOF`) | Prefer baked shadows/env map; cap shadow map resolution & single key light |
| `LOW` | Missing `<Suspense>` progress/skeleton shell matching container aspect ratio (CLS) | Verify explicit container dimensions & placeholder |

---

## 3. Shaders, Accessibility & Reduced Motion

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `HIGH` | Continuous idle camera drift/spin ignoring `prefers-reduced-motion: reduce` | Freeze idle motion and disable parallax/auto-rotate under reduced motion |
| `HIGH` | Interactive 3D controls inaccessible via keyboard or missing text alternative / `aria-hidden` on decorative canvas | Verify keyboard HTML controls + screen-reader labeling |
| `MEDIUM` | Unsafe GLSL: unguarded division by zero, `pow(negative, x)`, unbounded loops, or missing precision qualifier on WebGL1/mobile | Audit custom vertex/fragment shaders |
| `LOW` | Loading unpinned remote HDRIs/models from arbitrary CDN without license or fallback | Self-host verified compressed assets |
| `NIT` | Minor lighting/tone-mapping/material roughness refinement | Non-blocking |

---

## 4. Required Verification Evidence

- [ ] `tsc --noEmit`, `lint`, and production `build` confirm dynamic lazy-load chunking (zero SSR crash).
- [ ] `gl.info` snapshot (draw calls, triangles, geometries, textures) reported before/after.
- [ ] Mount → unmount → remount cycle verified stable (no monotonically increasing geometry/texture count).
- [ ] `webglcontextlost` / WebGL-disabled fallback and `prefers-reduced-motion` verified.
