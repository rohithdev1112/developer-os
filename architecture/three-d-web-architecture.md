# 3D Web Architecture (Three.js / React Three Fiber)

Production architecture for interactive 3D experiences embedded inside Next.js / React web applications—product configurators, hero scenes, architectural previews, and spatial dashboards—without sacrificing Core Web Vitals, accessibility, or GPU memory stability.

---

## 1. Isolation & Loading Architecture

```mermaid
flowchart TB
    page["Next.js Server Component / Marketing Shell (SSR HTML, SEO, LCP Hero Fallback)"]
    page --> boundary["Client Error Boundary + WebGL Capability Check"]
    boundary -- "No WebGL / Reduced Motion / Save-Data" --> fallback["High-Quality Poster Image + Interactive Spec UI"]
    boundary -- "Capable Device" --> lazy["next/dynamic({ ssr: false }) Lazy Chunk"]
    lazy --> canvas["R3F Canvas (DPR Capped, On-Demand/Adaptive Frameloop)"]
    canvas --> assets["CDN Asset Pipeline (Draco/Meshopt GLB + KTX2 Textures)"]
    canvas --> state["Decoupled Scene Store (Zustand Refs — Zero React Re-Renders per Frame)"]
```

### Mandatory Separation Rule
**Never import `three`, `@react-three/fiber`, or `@react-three/drei` into top-level SSR layout bundles or core domain state.** Always isolate behind a dedicated client chunk loaded lazily when near the viewport (`IntersectionObserver`) or after LCP settles.

---

## 2. Hard Performance & Memory Budgets

| Metric | Mobile Mid-Tier Target | Desktop Target |
|---|---|---|
| Initial 3D JS chunk (gzip) | `<= 220 KB` | `<= 300 KB` |
| GLB total download (initial view) | `<= 1.5 MB` | `<= 4 MB` |
| Draw calls per frame | `<= 50` (use `InstancedMesh` & atlas) | `<= 120` |
| Triangles visible | `<= 100k` | `<= 500k` |
| VRAM textures (KTX2/Basis GPU-compressed) | `<= 64 MB` | `<= 192 MB` |
| Device Pixel Ratio (`dpr`) | `[1, 1.5]` | `[1, 2]` |
| Frame pacing | Stable `30–60 fps` (adaptive downscaling) | Stable `60 fps` |

---

## 3. Asset Pipeline (Source → Production CDN)

1. **Authoring:** Export clean transforms, meters scale, triangulated meshes, minimal material slots, baked ambient occlusion where static.
2. **Compression CLI (`gltf-transform`):**
   - Geometry: Meshopt (faster decode than Draco on web) or Draco.
   - Textures: Resize max `1024px` (mobile) / `2048px` (hero desktop) and transcode to **KTX2 (UASTC for normals/roughness, ETC1S for albedo)**.
   - Deduplicate, prune unused nodes, strip embedded source metadata.
3. **Delivery:** Immutable content-hashed filenames on CDN with `Cache-Control: public, max-age=31536000, immutable` and strict CORS headers.
4. **Decoders:** Self-host Draco/Meshopt/Basis WASM decoders in `public/decoders/` (avoid fragile third-party CDN runtime dependencies blocked by strict CSP).

---

## 4. Runtime Lifecycle & State Rules

- **Zero allocations / `setState` inside `useFrame`:** Reuse module-level scratch `THREE.Vector3`, `THREE.Quaternion`, and `THREE.Matrix4` objects. Mutate Three.js refs directly or subscribe transiently via Zustand (`store.getState()`).
- **Explicit disposal:** Every manually instantiated `BufferGeometry`, `Material`, `Texture`, `WebGLRenderTarget`, and `EffectComposer` pass must be disposed on unmount. Never leak GPU memory across SPA route changes.
- **Frameloop choice:** Use `frameloop="demand"` (`invalidate()` on control/state change) for configurators, CAD viewers, and static scenes to preserve battery and thermal headroom.
- **WebGL Context Loss:** Attach `webglcontextlost` (`e.preventDefault()`) and `webglcontextrestored` listeners on the canvas element; render the static fallback image if GPU context drops permanently.
- **CSP Compatibility:** Ensure WebGL shaders and WASM decoders respect your app's Content Security Policy (`worker-src 'self' blob:`, `'wasm-unsafe-eval'` only when strictly required for decoders).

---

## 5. Accessibility & Fallback First

- Respect `prefers-reduced-motion: reduce` by disabling auto-orbit, camera swoops, and idle particle drift.
- Provide semantic HTML controls (keyboard-operable variant pickers, color swatches, angle buttons) outside the `<canvas>`—never trap critical product information or checkout actions inside WebGL-only UI.
- Provide meaningful `aria-label` / sibling description and ensure non-WebGL browsers, low-power devices, and crawlers see crisp poster media and full DOM text.

See [3D Web Guide](../docs/three-d-guide.md), [R3F Architecture](../.ai/three-d/r3f-architecture.md), and [Three.js Performance Checklist](../checklists/threejs-performance.md).
