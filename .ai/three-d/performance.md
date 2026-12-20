# WebGL & R3F Performance Engineering Specification

> **Scope:** Frame-time discipline, `useFrame` zero-allocation rules, draw-call reduction, GPU instancing, LOD, DPR scaling, memory hygiene, and profiling workflow.  
> **Companion:** [r3f-architecture.md](./r3f-architecture.md) · [gltf-asset-pipeline.md](./gltf-asset-pipeline.md) · [postprocessing.md](./postprocessing.md)

---

## 1. Frame Time & Rendering Budgets (`MUST`)

- **Desktop 60fps:** Total CPU + GPU frame `<= 16.6ms` (target `<= 10ms` headroom so browser UI/scrolling stays fluid).
- **Mobile 30–60fps:** Total frame `<= 16.6–33ms`; avoid thermal throttling by lowering DPR and post-processing automatically on weaker GPUs.
- **Draw calls:** Keep `<= 50` on marketing/mobile scenes, `<= 120` on complex desktop configurators. Every extra mesh+material pair triggers CPU state validation + WebGL dispatch overhead.

---

## 2. Zero-Allocation `useFrame` Rules (`MUST`)

Allocating objects inside a 60–120Hz callback triggers frequent garbage-collection pauses (micro-stutters every 1–3 seconds):

```ts
// Module-scoped scratch objects — reused every frame with ZERO GC pressure
const _targetPos = new THREE.Vector3();
const _dummy = new THREE.Object3D();
const _tempColor = new THREE.Color();

// WRONG inside useFrame:
//   const target = new THREE.Vector3(x, y, z);      ❌ allocates every frame
//   mesh.position.lerp(new THREE.Vector3(0,1,0), t) ❌ allocates every frame
//   setHoverState(true)                             ❌ React re-render storm

// RIGHT inside useFrame:
useFrame((state, rawDelta) => {
  const delta = Math.min(rawDelta, 0.05);
  _targetPos.set(targetXRef.current, targetYRef.current, 0);
  meshRef.current.position.lerp(_targetPos, 1 - Math.exp(-8 * delta));
});
```

- **Use frame-rate independent exponential smoothing** (`1 - Math.exp(-lambda * delta)` or `THREE.MathUtils.damp`) instead of hardcoded `lerp(x, 0.1)` — `0.1` runs twice as fast on 120Hz ProMotion screens as on 60Hz monitors!
- Never call `geometry.computeBoundingSphere()`, `material.needsUpdate = true`, `traverse()`, or `querySelector()` inside `useFrame`.

---

## 3. Draw Call Reduction Tactics (Ranked by ROI)

1. **`InstancedMesh` / `BatchedMesh`:** When rendering `> 10` identical geometries (trees, bolts, warehouse racks, data nodes, particles), use a single `<instancedMesh args={[geo, mat, count]}>` (**1 draw call instead of 500!**). Pair with `instanceColor` or vertex attributes for per-instance variation.
   - Update `instanceMatrix.needsUpdate = true` only when transforms actually change — **not** unconditionally every frame for static instances!
   - Disable `frustumCulled` only if instances span beyond the base geometry bounds, OR compute accurate bounding sphere covering all instances.
2. **Merge static geometries** sharing the same material (`mergeGeometries` from `three/examples/jsm/utils/BufferGeometryUtils.js` or at Blender export time).
3. **Texture Atlasing / ORM Packing:** Pack diffuse icons/decals into one atlas and AO/Roughness/Metalness into one RGB texture.
4. **Share geometry & material instances** across repeated components (`useMemo` or module singletons) instead of creating duplicate GPU buffers inside `.map()` loops.

---

## 4. DPR Capping & Adaptive Quality Tiering

- Always clamp DPR: `dpr={[1, 2]}` desktop, `dpr={[1, 1.5]}` mobile/tablet. A 3x OLED phone renders **2.25× more pixels** than 2x and **9× more** than 1x — fragment shaders choke immediately.
- Use drei `<PerformanceMonitor>` to adapt gracefully at runtime when real FPS drops:
  ```tsx
  <PerformanceMonitor
    onDecline={() => setQualityTier('low')}   // Drop DPR to 1, disable bloom/shadows
    onIncline={() => setQualityTier('high')}  // Restore crisp DPR & subtle effects
    flipflops={3}                             // Stop oscillating if borderline hardware
    onFallback={() => setQualityTier('low')}
  />
  ```
- Remember: **never throttle up/down aggressively every second** (visual popping looks awful); apply `flipflops={3}` hysteresis and lock settled tier.

---

## 5. Culling, LOD & Overdraw Control

- **Frustum culling:** Enabled by default (`frustumCulled={true}`); ensure bounding boxes/spheres are accurate after vertex-shader displacement (expand bounding box manually if vertices move far).
- **LOD (`<Detailed>` / `THREE.LOD`):** Swap hero meshes for lower-triangle stand-ins at medium/far camera distances in large architectural, warehouse, or map scenes.
- **Overdraw mitigation:** Avoid stacking large screen-filling semi-transparent planes (particles, smoke quads, layered glass). Use tighter alpha-trimmed billboard geometry and opaque depth-writing objects first.
- **Off-screen & tab throttling:** Toggle `frameloop="never"` when `IntersectionObserver` reports off-screen OR `document.visibilityState === 'hidden'`.

---

## 6. Profiling Workflow (Measure Before Optimizing)

1. **`gl.info.render` / `gl.info.memory`:** Check `calls`, `triangles`, `geometries`, `textures` (also via `r3f-perf` in dev builds **strictly stripped from production**).
2. **Spector.js:** Capture a single frame to inspect exact draw-call order, redundant shader switches, oversized render targets, and missing mipmaps.
3. **Chrome DevTools Performance + GPU trace:** Distinguish **CPU-bound** (long JS in `useFrame`, React re-renders, GC spikes) from **GPU-bound** (high DPR, heavy fragment shaders, post-processing fill-rate, shadows).
4. **Mid-range real device test:** Always test on at least one non-flagship mobile device (or heavily throttled GPU/CPU) — desktop M-series GPUs hide severe mobile stalls.
