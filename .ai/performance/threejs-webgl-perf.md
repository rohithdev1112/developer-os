# Performance: Three.js, WebGL & React Three Fiber Budgets

> **Purpose:** GPU, CPU, draw-call, triangle, shader, and VRAM budgets for interactive 3D web experiences (Three.js / React Three Fiber), including disposal hygiene, DPR capping, instancing, LOD, and graceful mobile fallbacks.  
> **Companions:** [README.md](./README.md), [web-vitals.md](./web-vitals.md), [react-rendering.md](./react-rendering.md).

---

## 1. Frame & Asset Budgets by Device Tier

| Budget Metric | Desktop Target | Mobile / Integrated GPU Target |
|---|---|---|
| **Target Frame Rate** | `60 fps` (`<= 16.6ms` frame) | `>= 30–60 fps` (adaptive DPR) |
| **Draw Calls / frame** | **`< 100`** (hard cap `150`) | **`< 50`** (hard cap `75`) |
| **Rendered Triangles** | `< 500k` (hero scene `< 250k`) | `< 100k–150k` |
| **GPU VRAM (textures + geometries)** | `< 256 MB` | `< 64–96 MB` |
| **DPR Cap** | `Math.min(window.devicePixelRatio, 2)` | `1.0–1.5` (never `3` — renders 9× pixels!) |
| **Compressed Model Asset (GLB)** | `< 5 MB` (Draco / Meshopt) | `< 2 MB` (Draco / Meshopt + KTX2) |
| **Real-time Shadow Maps** | `1–2` directional max (`1024–2048px`) | `0–1` baked or `1024px` PCF |

---

## 2. Draw-Call Reduction Playbook (Biggest Win)

Every distinct mesh + material pair issues a GPU draw call; CPU command submission overhead kills FPS long before raw polygon count does:

- **Instancing (`InstancedMesh`):** Render repeated elements (trees, screws, particles, bolts, buildings, chairs) as **1 draw call** instead of 500 meshes.
- **Merge static geometry:** Use `mergeGeometries` (BufferGeometryUtils) for non-moving objects sharing one material.
- **Texture Atlases:** Combine small UI decals, icons, and modular props into shared atlases to eliminate material switches.
- **Share Materials & Geometries:** Instantiate shared `MeshStandardMaterial` / `BufferGeometry` once outside render loops — never recreate them inside `useFrame` or component bodies.

---

## 3. Textures, Compression & Lighting

- **Power-of-two textures max `1024–2048px`** (rarely `4K` on hero backdrops only). Prefer **KTX2 / Basis Universal** (GPU-compressed directly in VRAM — cuts GPU memory 4–8× compared to PNG/JPEG, which decompress fully to RGBA8 in VRAM!).
- **Bake static global illumination & ambient occlusion** into lightmaps inside Blender instead of piling 10 real-time `PointLight` / `SpotLight` objects (every dynamic light multiplies fragment shader cost).
- **Use lightweight environment lighting (PMREM / low-res HDR `256–512px`)** over multi-light rigs.
- **Geometry Compression:** Compress GLB assets via **Draco** or **Meshopt** (`gltf-transform optimize`) + **Level of Detail (`THREE.LOD`)** for distant objects.

---

## 4. Zero-Leak React Three Fiber & Disposal Rules

- **Never call React `setState` inside `useFrame`.** Mutate `ref.current.position/rotation/uniforms` directly. Triggering React reconciliation 60×/sec guarantees GC stutters and dropped frames.
- **Zero heap allocations inside `useFrame`:** Pre-allocate `new THREE.Vector3()`, `new THREE.Quaternion()`, and `new THREE.Matrix4()` at module/ref scope and reuse via `.set()` / `.copy()`.
- **Deterministic GPU disposal:** Three.js does **not** automatically garbage-collect GPU buffers! Dispose `geometry`, `material`, and `texture` (`dispose()`) on unmount/swap — and call `renderer.forceContextLoss()` if tearing down transient canvases cleanly.
- **Lazy-load 3D canvases & pause when offscreen:** Use `IntersectionObserver` to set `frameloop="never"` (or `frameloop="demand"` for static product configurators!) when scrolled out of view or when tab is hidden (`document.hidden`).
- **Handle `webglcontextlost` gracefully:** Provide a static fallback poster image / SVG and call `event.preventDefault()` to attempt recovery without crashing the page.
- **Bundle Discipline:** Dynamically import the 3D viewport chunk so non-3D initial HTML/LCP stays fast (see [web-vitals.md](./web-vitals.md)).
