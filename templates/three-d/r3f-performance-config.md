# R3F & WebGL Performance Configuration Budget

> **Target Frame Rate:** 60 FPS desktop / 30–60 FPS mid-tier mobile  
> **Frame Budget:** `16.6 ms` total (`<= 8 ms` JS/React, `<= 8 ms` GPU)  
> **Verification:** Chrome DevTools Performance panel, Spector.js, `r3f-perf` (dev only)

---

## 1. Hard Performance Budgets

| Metric | Mobile / Integrated GPU | Desktop Dedicated GPU | Enforcement |
|---|---|---|---|
| **Draw calls / frame** | `<= 60` | `<= 150` | Merge static meshes, use `InstancedMesh` |
| **Triangles on screen** | `<= 100k` | `<= 500k` | Decimate + LODs (`<Detailed>`) |
| **Textures in VRAM** | `<= 64 MB` | `<= 256 MB` | KTX2/BasisU compression, max 1024px mobile / 2048px desktop |
| **Initial 3D payload (gz/br)** | `<= 2 MB` | `<= 5 MB` | Lazy-load `<Canvas>` + progressive GLB streaming |
| **DPR clamp** | `[1, 1.5]` | `[1, 2]` | Never render uncapped 3x/4x Retina |
| **Shadow-casting lights** | `1` directional max | `1` directional (+ optional baked AO) | Prefer `ContactShadows` / baked lightmaps |

---

## 2. React Three Fiber Best Practices

- **Never call `setState` inside `useFrame`.** Mutate refs (`meshRef.current.rotation.y += delta`) directly.
- **Clamp `delta`:** `const dt = Math.min(delta, 0.1);` to prevent physics jumps after tab backgrounding.
- **Prefer `frameloop="demand"`** for product viewers and static scenes; invoke `invalidate()` only on camera/state change.
- **Reuse allocations:** Create `THREE.Vector3`, `THREE.Matrix4`, `THREE.Quaternion`, and `THREE.Color` outside `useFrame`.
- **Dispose GPU resources explicitly** when bypassing `<primitive>`/`useGLTF` caches (geometries, materials, textures, render targets).
- **Dynamic import the canvas** (`next/dynamic` with `ssr: false`) so marketing pages keep fast LCP/TBT.

---

## 3. Adaptive Quality Tiers

```ts
export interface QualityTier {
  readonly dpr: readonly [number, number];
  readonly shadows: boolean;
  readonly shadowMapSize: 512 | 1024 | 2048;
  readonly postProcessing: boolean;
}

export const QUALITY_TIERS: Readonly<Record<'low' | 'medium' | 'high', QualityTier>> = {
  low: { dpr: [1, 1], shadows: false, shadowMapSize: 512, postProcessing: false },
  medium: { dpr: [1, 1.5], shadows: true, shadowMapSize: 1024, postProcessing: false },
  high: { dpr: [1, 2], shadows: true, shadowMapSize: 2048, postProcessing: true },
};
```

- Start on `medium` (or `detect-gpu` tier), degrade gracefully via drei `<PerformanceMonitor onDecline={...} />`.
- Always provide a static AVIF/WebP fallback image when WebGL is unavailable, context is lost, or low-power mode is active.
