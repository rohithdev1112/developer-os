# Context Loader: 3D / Interactive Web (Three.js & R3F)

> **Purpose:** Compact, high-signal AI context loader for Three.js, React Three Fiber (R3F), drei, shaders, and GLTF web experiences.  
> **Deep blueprint:** [../stack/three-d.md](../stack/three-d.md) | **Rules:** [three-d.md](../rules/three-d.md), [performance.md](../rules/performance.md), [react.md](../rules/react.md), [tailwind.md](../rules/tailwind.md).

---

## Active Invariants (Always Enforce)

- **SSR & Lazy Loading:** Dynamic import with `ssr: false`; never block initial page LCP/SSR on WebGL bundle download.
- **Hardware Budgets:** Hero `<= 150k` tris / `<= 60` draw calls / `<= 64MB` textures / GLB `< 3MB`. Cap DPR (`dpr={[1, 2]}` desktop, `[1, 1.5]` mobile/heavy). Use `frameloop="demand"` + `invalidate()` when scene is idle.
- **Assets:** Draco/Meshopt compressed GLB/GLTF + KTX2/Basis Universal textures (power-of-two). Correct color space (`SRGBColorSpace` for albedo/emissive; linear for normal/roughness/metalness).
- **Zero React thrashing & Zero leaks:** Never call `setState` or allocate `new THREE.Vector3()` inside `useFrame`. Clamp `delta <= 0.05`. Dispose every manually created geometry, material, texture, and render target on unmount.
- **Resilience & A11y:** Wrap `<Canvas>` in Error Boundary, handle `webglcontextlost`, provide static image fallback for no-WebGL, respect `prefers-reduced-motion: reduce`, pause loop when off-screen or tab hidden.

---

## Pre-Finish Verification

- Verify `renderer.info.memory` returns to baseline across 5 mount/unmount cycles.
- Verify `renderer.info.render.calls` stays inside budget on target mid-tier GPU / mobile viewport.
- Verify static fallback (WebGL disabled) and `prefers-reduced-motion` behavior.
