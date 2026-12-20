# Three.js / React Three Fiber Performance & QA Checklist

Verify before deploying any interactive WebGL / 3D web experience (configurators, hero scenes, spatial viewers).

> Architecture & asset targets: [3D Web Architecture](../architecture/three-d-web-architecture.md) · [3D Guide](../docs/three-d-guide.md).

---

## Loading, Fallbacks & Core Web Vitals `[BLOCKER]`

- [ ] `three`, `@react-three/fiber`, and `@react-three/drei` dynamically imported (`next/dynamic({ ssr: false })`) — absent from SSR & main initial bundle.
- [ ] High-quality static poster image renders immediately as LCP fallback while 3D chunk loads.
- [ ] Wrapped in React Error Boundary + `webglcontextlost` (`e.preventDefault()`) / `webglcontextrestored` handlers.
- [ ] Graceful non-WebGL / low-memory / `Save-Data` fallback displays full product/content UI with zero blank box.
- [ ] Draco / Meshopt / Basis WASM decoders self-hosted and verified working under production CSP headers.

## Asset & Runtime Budgets `[HIGH]`

- [ ] GLB assets optimized via `gltf-transform` (Meshopt/Draco geometry, deduplicated, pruned unused nodes).
- [ ] Textures resized (`<= 1024px` mobile / `<= 2048px` hero) and GPU-compressed to **KTX2** (UASTC normals, ETC1S albedo).
- [ ] Initial 3D download `<= 1.5 MB` mobile / `<= 4 MB` desktop; immutable CDN caching enabled.
- [ ] Draw calls `<= 50` mobile / `<= 120` desktop (repeated meshes batched via `InstancedMesh`).
- [ ] Triangles visible `<= 100k` mobile / `<= 500k` desktop.
- [ ] `dpr` capped (`[1, 1.5]` mobile / `[1, 2]` desktop).
- [ ] Lighting uses lightweight IBL / `<Lightformer>` + at most 1 tightly bounded shadow-casting key light (static shadows baked).

## Frame Loop & GPU Memory Stability `[BLOCKER]`

- [ ] Zero React `setState` calls and zero `new THREE.*` allocations inside `useFrame` (scratch vectors/quaternions reused).
- [ ] `frameloop="demand"` used for idle configurators/viewers (triggers `invalidate()` on changes).
- [ ] Route-switch leak test passed: entering & leaving 3D route 5× stabilizes `gl.info.memory.geometries` and `textures` (zero unbounded growth).
- [ ] All manually created geometries, materials, textures, render targets, and postprocessing passes disposed on unmount.

## Accessibility & UX `[HIGH]`

- [ ] `prefers-reduced-motion: reduce` pauses auto-orbit, camera transitions, and ambient motion.
- [ ] Critical information, variant selectors, prices, and primary CTAs live in semantic keyboard-accessible HTML outside `<canvas>`.
- [ ] OrbitControls do not hijack normal vertical page scrolling on embedded marketing canvases.
- [ ] Tested on real mid-tier mobile GPU + Safari WebKit (no shader compile errors or thermal throttling).
