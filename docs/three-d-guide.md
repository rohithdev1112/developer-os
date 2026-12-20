# 3D Web Engineering Guide (Three.js / React Three Fiber)

Practical engineering guide for shipping smooth, accessible, memory-safe interactive 3D scenes in production web apps using **Three.js**, **React Three Fiber (R3F)**, and **drei**.

> For system boundaries, lazy-loading architecture, and asset budgets, see [3D Web Architecture](../architecture/three-d-web-architecture.md).

---

## 1. Scene Architecture Principles

1. **Declarative scene graph, imperative frame updates:** Use JSX/R3F to describe meshes, lights, and hierarchy; perform per-frame animation strictly via refs inside `useFrame`.
2. **Never call React `setState` in `useFrame`:** Triggers 60 component re-renders per second and stalls the main thread.
3. **Reuse scratch math objects:** Allocate `const tempVec = new THREE.Vector3()` outside components/hooks to eliminate GC frame hitches.
4. **Cap DPR & pick smart antialiasing:** Set `dpr={[1, 2]}` (or `[1, 1.5]` on mobile/heavy postprocessing). Skip MSAA when rendering through supersampled or FXAA/SMAA postprocessing passes.

---

## 2. Asset Pipeline Commands (`gltf-transform`)

Standardize raw `.glb`/`.gltf` exports before committing or uploading to CDN:

```bash
# Resize textures, deduplicate, prune, transcode to KTX2 & compress geometry with Meshopt
npx @gltf-transform/cli optimize input.glb output.glb \
  --texture-compress ktx2 \
  --texture-size 1024 \
  --compress meshopt \
  --simplify 0.9
```

- Always verify normal maps use **UASTC** (lossless-ish) while albedo/ORM maps can use **ETC1S** for massive VRAM reduction.
- Inspect draw calls, vertex count, and texture memory in Blender/gltf.report before shipping.
- Bake static lighting/ambient occlusion into lightmaps whenever dynamic real-time shadows are unnecessary.

---

## 3. Lighting, Materials & Postprocessing

- **Preferred lighting recipe:** Lightweight `<Environment>` (low-res HDR/EXR <= `256–512px` or procedural `<Lightformer>`) + **1** key shadow-casting directional light with tightly fitted shadow frustum (`shadow-mapSize={[1024, 1024]}`).
- **Avoid:** Multiple dynamic shadow-casting lights, unbatched `MeshPhysicalMaterial` transmission passes on mobile, and stacking unnecessary postprocessing passes.
- **Instancing:** Whenever repeating > 10 similar meshes (bolts, trees, tiles, data points), use `<Instances>` / `THREE.InstancedMesh` to collapse draw calls from N to 1.

---

## 4. Lifecycle, Disposal & Error Resilience

- **Dispose manually created resources:** Textures, `BufferGeometry`, `Material`, `WebGLRenderTarget`, and custom shaders created with `new THREE.*` must call `.dispose()` in `useEffect` cleanup.
- **Verify zero leaks:** Navigate into the 3D route and back out 5× in a row; inspect `gl.info.memory` (`geometries`, `textures`)—counts must stabilize, never climb linearly.
- **Context loss & Error Boundary:** Always wrap `<Canvas>` in a React Error Boundary and bind `webglcontextlost` (`event.preventDefault()`). Fall back gracefully to high-resolution poster imagery.
- **Frameloop demand:** Use `frameloop="demand"` for interactive viewers/configurators that sit idle between user drags, triggering `invalidate()` on changes.

---

## 5. Accessibility & UX

- Honor `prefers-reduced-motion` (freeze auto-rotation and spring camera flights).
- Mirror every essential control (product color, size, camera presets, specs, price, buy CTA) in semantic keyboard-accessible HTML outside `<canvas>`.
- Never let a full-viewport `<Canvas>` trap page scroll unintentionally (disable OrbitControls zoom on scroll unless activated or explicitly full-screen).

See [Three.js Performance Checklist](../checklists/threejs-performance.md) and [3D AI Standards](../.ai/three-d/README.md).
