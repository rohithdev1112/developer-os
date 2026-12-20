# Stack Blueprint: 3D / Interactive Web (Three.js + R3F + Asset Pipeline)

> **Purpose:** End-to-end production architecture for WebGL / 3D hero scenes, product configurators, and interactive data visualizations built with Three.js, React Three Fiber (R3F), and drei.  
> **Quick loader:** [../contexts/three-d.md](../contexts/three-d.md) | **Rules:** [../rules/three-d.md](../rules/three-d.md).

---

## 1. Architecture & Component Structure

```text
src/features/scene-viewer/
├── SceneLoader.tsx               # dynamic(() => import('./SceneCanvas'), { ssr: false }) + ErrorBoundary + FallbackImg
├── SceneCanvas.tsx               # <Canvas dpr={[1,2]} frameloop="demand" gl={{ antialias: true, powerPreference: 'high-performance' }} />
├── components/
│   ├── ModelRig.tsx              # Draco/KTX2 GLTF loader, disposal hook, LOD / InstancedMesh
│   ├── LightingRig.tsx           # Procedural/compressed HDRI (<Environment>), bounded shadow map
│   └── CameraController.tsx      # OrbitControls with min/max polar & zoom clamps, reduced-motion guard
├── shaders/                      # Custom GLSL vertex/fragment modules (if needed)
├── hooks/
│   └── use-visibility-pause.ts   # Pause animation when off-screen or tab hidden
└── assets/                       # Source manifest referencing optimized .glb / .ktx2 on CDN
```

---

## 2. Production Asset Optimization Pipeline (`MUST`)

Never commit raw artist `.fbx`/`.obj`/`.blend` exports or 4K PNG textures into `public/`:

1. **Geometry decimation & compression:** Optimize via `gltf-transform optimize input.glb output.glb --compress meshopt --texture-compress webp` (or Draco + KTX2/BasisU for GPU-compressed VRAM savings).
2. **Texture sizing:** Power-of-two (`512`, `1024`, max `2048` for hero assets). Linear color space for normal/roughness/metalness/AO; `SRGBColorSpace` for albedo/emissive.
3. **Draw-call reduction:** Merge static meshes sharing a material; use `InstancedMesh` for repeated elements; bake static ambient occlusion & soft shadows into lightmaps where feasible instead of multiple real-time shadow-casting lights.
4. **CDN delivery & caching:** Serve `.glb` and `.ktx2` from immutable hashed URLs with `Cache-Control: public, max-age=31536000, immutable` and CORS headers allowing your web origin.

---

## 3. Canonical Lazy-Loaded R3F Entry (Next.js / React)

```tsx
"use client";

import dynamic from "next/dynamic";
import { Component, type ErrorInfo, type ReactNode } from "react";

const SceneCanvas = dynamic(() => import("./SceneCanvas"), {
  ssr: false,
  loading: () => <img src="/images/hero-fallback.webp" alt="Product preview" className="h-full w-full object-cover" />,
});

class WebGLErrorBoundary extends Component<{ fallback: ReactNode; children: ReactNode }, { hasError: boolean }> {
  state = { hasError: false };
  static getDerivedStateFromError() { return { hasError: true }; }
  componentDidCatch(_err: Error, _info: ErrorInfo) { /* log sanitized event */ }
  render() { return this.state.hasError ? this.props.fallback : this.props.children; }
}

export function HeroScene() {
  const fallback = <img src="/images/hero-fallback.webp" alt="Product preview" className="h-full w-full object-cover" />;
  return (
    <WebGLErrorBoundary fallback={fallback}>
      <SceneCanvas />
    </WebGLErrorBoundary>
  );
}
```

---

## 4. Operational Readiness Checklist
- [ ] Tested on low-power laptop / mobile Safari (iOS WebGL memory limits are strict).
- [ ] `webglcontextlost` listener prevents permanent blank canvas.
- [ ] Zero geometry/texture leak across repeated mount/unmount cycles (`renderer.info.memory`).
- [ ] Keyboard/screen-reader accessible description & fallback image present; `prefers-reduced-motion` halts continuous auto-rotation.
