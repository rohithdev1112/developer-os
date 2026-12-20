# Rule: 3D, Three.js & React Three Fiber (R3F)

> **Scope:** Interactive 3D web scenes, product configurators, hero canvases, shaders, and GLTF pipelines using Three.js, R3F, and drei.  
> **Companion:** [../contexts/three-d.md](../contexts/three-d.md), [../stack/three-d.md](../stack/three-d.md), [performance.md](./performance.md).

---

## 1. Frame Budget & Hardware Limits (`MUST`)

| Target | Triangles (Scene) | Draw Calls | Texture Memory | DPR Cap |
|---|---|---|---|---|
| Marketing Hero (Mobile + Desktop) | `<= 150k` | `<= 60` | `<= 64MB` | `[1, 1.5]` (mobile) / `[1, 2]` (desktop) |
| Interactive Configurator | `<= 300k` | `<= 120` | `<= 128MB` | `[1, 2]` |
| Desktop CAD / Heavy Viewer | `<= 750k` | `<= 200` | `<= 256MB` | `[1, 2]` |

- **Cap devicePixelRatio:** Always set `dpr={[1, 2]}` (or `[1, 1.5]` for heavy shaders) on `<Canvas>` — never render unconstrained 3x/4x DPR on mobile.
- **On-demand rendering when idle:** Use `frameloop="demand"` + `invalidate()` for static configurators/diagrams; reserve `frameloop="always"` for continuously animated scenes and pause when off-screen (`IntersectionObserver` / `document.visibilitychange`).

---

## 2. Memory Management & Disposal (`MUST`)

WebGL resources are **not** garbage-collected automatically. Every manually created `BufferGeometry`, `Material`, `Texture`, `WebGLRenderTarget`, and `ShaderMaterial` `MUST` be disposed on unmount or swap:

```tsx
useEffect(() => {
  const geometry = new THREE.BoxGeometry(1, 1, 1);
  const material = new THREE.MeshStandardMaterial({ color: "#3b82f6" });
  return () => {
    geometry.dispose();
    material.dispose();
  };
}, []);
```

- Handle `webglcontextlost` and `webglcontextrestored` events gracefully with a clean fallback UI.
- Wrap every `<Canvas>` inside a React Error Boundary **plus** a non-WebGL / reduced-motion static image fallback.

---

## 3. Render Loop & Asset Rules

### DO (`MUST`)
- **Zero allocations inside `useFrame`:** Pre-allocate `THREE.Vector3`, `THREE.Matrix4`, `THREE.Quaternion`, and `THREE.Color` outside the frame callback.
- **Clamp `delta`:** `const dt = Math.min(delta, 0.05);` so tab-switching spikes never explode physics/springs.
- **Use `InstancedMesh` or merged geometries** for repeated objects (particles, foliage, racks, bolts).
- **Asset pipeline:** Compress GLB/GLTF models with **Draco / Meshopt** and textures with **KTX2 / Basis Universal** (power-of-two dimensions `512/1024/2048`). Keep hero GLB `< 3MB`.
- **Lazy-load `<Canvas>`:** Dynamically import (`ssr: false`) 3D scenes below the fold or after hydration so SSR and initial LCP remain fast.
- **Respect `prefers-reduced-motion`:** Disable auto-rotation, camera flythroughs, and aggressive parallax when reduced motion is enabled.

### DON'T (`MUST NOT`)
- Never call React `setState` inside `useFrame` (causes 60 re-renders/sec and kills FPS). Mutate refs directly.
- Never load uncompressed 20MB OBJ/FBX/PNG assets directly into production.
- Never stack multiple expensive post-processing passes (SSAO + SSR + heavy Bloom + DOF) without profiling on mid-tier integrated GPUs.
- Never forget `colorSpace = THREE.SRGBColorSpace` on albedo/emissive maps (keep normal/roughness/metalness linear).

---

## 4. Verification Gate
- Verify **zero** GPU memory growth across 5 route mount/unmount cycles (`renderer.info.memory.geometries` / `textures` returns to baseline).
- Verify `renderer.info.render.calls` stays inside budget.
- Verify graceful fallback when WebGL is disabled and under `prefers-reduced-motion: reduce`.
