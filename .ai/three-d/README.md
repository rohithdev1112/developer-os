# 3D / WebGL Engineering Specifications

> **Scope:** Production-grade React Three Fiber (R3F), Three.js, GLSL shaders, asset optimization (GLTF/GLB/Draco/KTX2), GPU lifecycle management, rendering performance budgets, camera/interaction ergonomics, post-processing, and accessible non-WebGL fallbacks.  
> **Standard:** Staff / Principal Graphics & Creative Frontend Engineer. Smooth 60fps desktop / 30–60fps mobile, zero memory leaks, zero bloated assets, progressive enhancement.  
> **Companion:** [UI/UX Specs](../ui-ux/README.md) · [AGENTS.md](../../AGENTS.md)

---

## 1. Document Index

| File | Domain | Primary Use Case |
|---|---|---|
| [r3f-architecture.md](./r3f-architecture.md) | React Three Fiber & scene architecture | Decoupling React state from render loop, Canvas config, Suspense, SSR/lazy loading |
| [scene-graph-lifecycle.md](./scene-graph-lifecycle.md) | GPU memory & resource disposal | Geometry/material/texture cleanup, WebGL context loss/restore, leak auditing |
| [materials-lighting-shaders.md](./materials-lighting-shaders.md) | PBR materials, IBL, lighting & GLSL | Physically calibrated materials, HDR environment maps, shadow hygiene, custom shaders |
| [gltf-asset-pipeline.md](./gltf-asset-pipeline.md) | Asset budgets & compression pipeline | GLB/GLTF optimization, Draco/Meshopt, KTX2/Basis textures, CI asset gates |
| [performance.md](./performance.md) | Draw calls, triangles, instancing & DPR | `useFrame` zero-allocation rules, frustum/LOD, instanced rendering, profiling |
| [interactions-controls.md](./interactions-controls.md) | Camera, controls & raycasting | Orbit/bounds clamping, damping, pointer hit-testing, BVH acceleration, scroll rigs |
| [accessibility-fallback.md](./accessibility-fallback.md) | Accessibility & non-WebGL degradation | WebGL detection, static/poster fallbacks, reduced motion, keyboard & SR parity |
| [postprocessing.md](./postprocessing.md) | Selective post-processing budgets | EffectComposer hygiene, HDR bloom, tone mapping, multisampling, mobile tiering |

---

## 2. Hard Production Budgets (Default Baseline)

| Metric | Marketing Hero / Embed | Interactive Configurator / Showcase | Mobile Floor (Low/Mid-tier) |
|---|---|---|---|
| **Draw calls / frame** | `<= 30–50` | `<= 80–120` | `<= 30–40` |
| **Visible triangles** | `<= 100k–150k` | `<= 300k–500k` | `<= 80k–120k` |
| **Initial 3D bundle (GLB + JS)** | `<= 1.5–2.5 MB` gz/compressed | `<= 5 MB` (progressive streaming for more) | `<= 2 MB` initial |
| **VRAM / GPU Textures** | `<= 64 MB` | `<= 128 MB` | `<= 48 MB` |
| **Shadow-casting lights** | `0–1` (prefer baked/contact) | `1` directional | `0` (baked AO / ContactShadows) |
| **DPR clamp** | `[1, 1.75]` or `[1, 2]` | `[1, 2]` | `[1, 1.5]` |
| **Frame time budget** | `<= 16.6ms` (60fps) | `<= 16.6ms` (60fps) | `<= 33ms` (30fps floor) |

---

## 3. Non-Negotiable 3D Engineering Laws (`MUST`)

1. **Zero `setState` inside `useFrame`.** Mutate Three.js refs (`mesh.rotation.y`, uniform `.value`, instance matrices) directly — never trigger React re-renders 60 times/sec.
2. **Zero object allocations inside `useFrame`.** Pre-allocate `THREE.Vector3`, `THREE.Quaternion`, `THREE.Matrix4`, `THREE.Color` outside the callback or in module/memo scope.
3. **Explicit disposal of imperative GPU resources.** Geometries, materials, textures, `WebGLRenderTarget`s, and `BufferAttribute`s leak GPU memory silently until tab crash unless disposed on unmount/replacement.
4. **Always clamp `dpr`** (`dpr={[1, 2]}` max; never un-clamped `window.devicePixelRatio` on 3x–4x OLED phones).
5. **Never block initial page LCP.** Dynamic-import / lazy-load `<Canvas>`, render a lightweight poster/placeholder matching exact `aspect-ratio` (CLS = 0), and stream models inside `<Suspense>`.
6. **Always handle `webglcontextlost`, reduced motion, and no-WebGL environments** with graceful fallback UI ([accessibility-fallback.md](./accessibility-fallback.md)).
7. **Always compress production assets.** Uncompressed multi-MB `.obj`, `.fbx`, or raw 4K PNG textures in `public/` fail CI review — ship Meshopt/Draco GLB + KTX2 textures ([gltf-asset-pipeline.md](./gltf-asset-pipeline.md)).

---

## 4. When NOT to Use Real-Time 3D

Avoid WebGL when a simpler, sharper, zero-GPU solution serves the user better:
- Static product angle with no user interaction → AVIF/WebP image sequence or CSS perspective.
- Looping non-interactive abstract motion → Compressed MP4/WebM (`< 800KB`, muted, `playsInline`, poster) or crisp SVG/CSS.
- Standard enterprise dashboards, charts, CRM/ERP tables → 2D Canvas/SVG charts (accessible, printable, crisp at any zoom).

Use real-time 3D when **interactivity, spatial comprehension, dynamic configuration, or bespoke material lighting** creates unmistakable product value.
