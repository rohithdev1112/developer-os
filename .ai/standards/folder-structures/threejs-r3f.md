# Folder Structure Blueprint: Three.js / React Three Fiber (3D Web Production)

> **Scope:** Production WebGL/WebGPU 3D interactive web apps using React Three Fiber (R3F), Drei, Three.js, and TypeScript — structured for frame-rate budgets, GPU memory safety, lazy loading, accessibility, and clean separation between React UI and 3D scene logic.

---

## 1. Canonical Directory Tree

```text
web-3d-app/
├── public/
│   └── assets/
│       ├── models/                           # Draco/Meshopt compressed .glb (LOD0/LOD1)
│       ├── textures/                         # KTX2/Basis compressed PBR maps (power-of-two, capped size)
│       └── hdri/                             # Small pre-filtered .hdr / .exr environment maps (<=1k)
├── src/
│   ├── app/                                  # Thin Next.js/Vite routes
│   ├── ui/                                   # 2D HTML HUD, accessible controls, loaders, fallback UI
│   │   ├── scene-controls.tsx                # Keyboard-accessible overlays (outside Canvas!)
│   │   ├── webgl-fallback.tsx                # Static image/SVG + accessible description when no WebGL
│   │   └── scene-error-boundary.tsx          # Handles WebGL context lost / shader compile errors
│   ├── scene/                                # Pure 3D scene domain (lazy-loaded via React.lazy!)
│   │   ├── experience-canvas.tsx             # <Canvas> config: dpr cap, shadows, gl flags, Suspense
│   │   ├── rig/
│   │   │   ├── camera-rig.tsx                # Smooth damped controls + reduced-motion snap
│   │   │   └── lighting-rig.tsx              # Baked env/PMREM + minimal real-time shadow lights
│   │   ├── assemblies/                       # Cohesive 3D objects/sub-scenes
│   │   │   └── product-model.tsx             # Typed GLTF wrapper + explicit cleanup/dispose
│   │   ├── shaders/                          # Custom GLSL vertex/fragment modules (typed uniforms)
│   │   │   ├── glass.vert.glsl
│   │   │   └── glass.frag.glsl
│   │   ├── materials/                        # Reusable shared Material instances (avoid cloning per mesh!)
│   │   ├── hooks/
│   │   │   └── use-disposable-resource.ts    # Strict GPU resource disposal hook
│   │   ├── store/
│   │   │   └── scene.store.ts                # Transient ref/Zustand store (avoid React re-renders per frame!)
│   │   └── lib/
│   │       ├── webgl-support.ts              # Capability detection + GPU tier profiling
│   │       └── perf-budget.ts                # Dev-mode draw call / triangle / texture monitor
│   └── types/
│       └── glsl.d.ts
└── package.json
```

---

## 2. Performance, Memory & Rendering Budgets

| Metric | Mobile / Integrated GPU Budget | Desktop Budget |
|---|---|---|
| **Draw calls / frame** | <= 50 (use `InstancedMesh` / merged geometry) | <= 150 |
| **Visible triangles** | <= 150k | <= 500k–1M |
| **Pixel ratio (`dpr`)** | Cap `dpr={[1, 1.5]}` (adaptive) | Cap `dpr={[1, 2]}` (NEVER unbounded `devicePixelRatio`!) |
| **Compressed `.glb` size** | <= 3–5 MB initial payload (lazy-stream extras) | <= 10 MB |
| **Texture dimensions** | Max 1024px (2048px hero only), KTX2/Basis GPU-compressed | Max 2048px (4096px rare hero) |
| **Frame loop allocations** | **Zero `new THREE.Vector3()` / `new Matrix4()` / `setState()` inside `useFrame()`** | Zero GC churn per frame |

---

## 3. Non-Negotiable 3D Production Rules

1. **Always dispose GPU resources:** Every manually created `BufferGeometry`, `Material`, `Texture`, `RenderTarget`, and `ShaderMaterial` MUST be disposed on unmount (`.dispose()`). Listen for `webglcontextlost` and `webglcontextrestored` events.
2. **Never trigger React state updates inside `useFrame()`:** Mutate Three.js object refs or read transient Zustand store state via `store.getState()` directly in `useFrame` (clamping `delta = Math.min(rawDelta, 0.05)` so tab-switching never explodes physics!).
3. **Code-split `<Canvas>`:** Dynamically import the 3D bundle (`next/dynamic` with `ssr: false` or `React.lazy`) so Three.js never bloats initial landing-page TTI or breaks SSR.
4. **Accessibility & Reduced Motion:** Respect `prefers-reduced-motion: reduce` (disable idle auto-rotation, camera fly-throughs, and aggressive parallax). Provide keyboard-accessible 2D controls for all interactive 3D actions and meaningful fallback markup for screen readers / non-WebGL browsers.
5. **On-demand rendering when static:** Use `frameloop="demand"` (calling `invalidate()` on interaction/state change) for product viewers and CAD configurators to save battery and GPU thermals.
6. **Asset pipeline validation:** Optimize assets in CI (`gltf-transform` with Draco/Meshopt + KTX2) — never commit raw 100MB `.blend` / uncompressed `.fbx` / 8K `.png` textures into `public/`.

---

## 4. Verification Checklist

- [ ] `<Canvas>` is lazy-loaded (zero Three.js SSR crashes) and wrapped in Error Boundary + WebGL fallback.
- [ ] Zero `setState` or heap allocations (`new Vector3`, `new Color`) inside `useFrame()`.
- [ ] `dpr` capped (`<= 2`); `delta` clamped (`<= 0.05s`); GPU resources cleanly disposed on mount/unmount cycles (verified with `renderer.info.memory`).
- [ ] Draw calls and triangle counts verified within target budgets on real mid-tier mobile hardware.
- [ ] `prefers-reduced-motion` and keyboard navigation verified for all interactive views.
