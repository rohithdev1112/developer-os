# React Three Fiber (R3F) Production Architecture

> **Scope:** Scene architecture, strict React-vs-Three.js state separation, `<Canvas>` production config, SSR safety, Suspense streaming, and deterministic testing/debugging boundaries.  
> **Companion:** [scene-graph-lifecycle.md](./scene-graph-lifecycle.md) · [performance.md](./performance.md) · [accessibility-fallback.md](./accessibility-fallback.md)

---

## 1. Core Mental Model: Two Separate Worlds (`MUST`)

R3F bridges **React (declarative, infrequent state transitions)** and **Three.js (imperative, 60–120fps render loop)**:

```text
┌─────────────────────────────┐         refs / transient store          ┌─────────────────────────────┐
│ React Layer (UI / State)    │  ────────────────────────────────────►  │ Three.js Layer (useFrame)   │
│ · HUD, controls, dialogs    │  (color pick, variant, camera preset)   │ · Smooth damping, rotation  │
│ · Route state, selected ID  │  ◄────────────────────────────────────  │ · Physics, shader uniforms  │
│ · Accessibility / ARIA DOM  │         discrete callbacks only         │ · InstancedMatrix updates   │
└─────────────────────────────┘   (onSelect, onReady, onError — never   └─────────────────────────────┘
                                   continuous pointer/angle per frame!)
```

- **State that changes `<= 10Hz` (discrete):** Variant selection, selected part ID, camera preset name, lighting mode → React state or Zustand store.
- **State that changes `60–120Hz` (continuous):** Scroll progress, drag delta, animation phase, hover lerp, shader `uTime`, physics body transforms → **refs or mutable store fields read via `store.getState()` inside `useFrame`** (zero React re-renders).

---

## 2. Recommended Feature Folder Layout

Keep pure Three.js helpers and shaders decoupled from React components so they stay testable and portable:

```text
src/features/product-viewer/
├── index.ts                     # Public lazy-loaded entry component
├── ProductViewer.tsx            # ErrorBoundary + WebGL check + Fallback + Suspense + <Canvas>
├── ProductViewerFallback.tsx    # High-res poster / static specs / accessible DOM controls
├── scene/
│   ├── Experience.tsx           # Scene root: lighting, environment, camera rig, model mount
│   ├── CameraRig.tsx            # Bounds, damping, preset transitions, reduced-motion snap
│   ├── LightingRig.tsx          # HDR env / Lightformers, key/fill calibration
│   └── ProductModel.tsx         # GLTF bindings, material swaps, interaction handlers
├── shaders/
│   ├── fresnel.vert.glsl        # Pure GLSL vertex shader
│   └── fresnel.frag.glsl        # Pure GLSL fragment shader
├── state/
│   └── viewerStore.ts           # Scoped Zustand store (discrete UI + mutable transient refs)
└── utils/
    ├── dispose.ts               # Recursive GPU resource disposal helper
    └── qualityTier.ts           # GPU capability / mobile tiering selector
```

---

## 3. Production `<Canvas>` Configuration

```tsx
'use client';

import { Canvas } from '@react-three/fiber';
import { Suspense } from 'react';
import * as THREE from 'three';

export function SceneCanvas({
  frameloop = 'demand',
  children,
}: {
  frameloop?: 'always' | 'demand' | 'never';
  children: React.ReactNode;
}) {
  return (
    <Canvas
      frameloop={frameloop}
      dpr={[1, 2]}
      camera={{ position: [0, 1.4, 4.2], fov: 38, near: 0.1, far: 100 }}
      gl={{
        antialias: true,
        powerPreference: 'high-performance',
        alpha: true,
        stencil: false, // disable unless explicitly masking/portals
        toneMapping: THREE.ACESFilmicToneMapping,
        toneMappingExposure: 1.0,
      }}
      onCreated={({ gl }) => {
        // Explicit context loss listener attached in lifecycle wrapper
        gl.domElement.addEventListener('webglcontextlost', (e) => e.preventDefault(), false);
      }}
      role="img"
      aria-label="Interactive 3D product preview"
    >
      <Suspense fallback={null}>{children}</Suspense>
    </Canvas>
  );
}
```

### Key Configuration Choices
- **`frameloop="demand"` by default** for configurators, product viewers, and architectural scenes where the camera settles — burns **0% GPU/battery** when idle! Call `invalidate()` when animating, changing material props, or moving camera via OrbitControls/scroll. Switch to `frameloop="always"` only for continuously animated hero scenes (and **pause when off-screen or tab hidden**!).
- **Camera `near` / `far` discipline:** Never use `near: 0.001, far: 100000` (destroys depth-buffer precision and causes z-fighting). Keep `far / near <= 1000–2000`.
- **Single `<Canvas>` per viewport (`MUST`).** Browsers hard-cap active WebGL contexts (`8–16` total; iOS Safari often lower). For multiple 3D cards on one page, use a single shared full-screen `<Canvas>` with drei `<View>` scissor-rect tracking rather than mounting 12 separate `<Canvas>` elements.

---

## 4. Next.js / SSR & Bundle Isolation (`MUST`)

Three.js references `window`, `document`, and WebGL APIs — never import R3F into Server Components or eager main app chunks:

```tsx
'use client';

import dynamic from 'next/dynamic';
import { ProductViewerFallback } from './ProductViewerFallback';

export const LazyProductViewer = dynamic(
  () => import('./ProductViewer').then((m) => m.ProductViewer),
  {
    ssr: false,
    loading: () => <ProductViewerFallback />,
  }
);
```

- Reserve explicit container dimensions (`aspect-[16/10] w-full` or fixed responsive height) around both fallback and canvas so mount swap causes **CLS = 0**.
- Gate below-the-fold canvases with `IntersectionObserver` (`rootMargin: '200px'`) so users who never scroll past the hero download **0 bytes** of Three.js/GLB assets.

---

## 5. Multi-Scene Visibility Pausing

Pause rendering (`frameloop` toggled to `'never'` or guarded animation) when:
- Canvas scrolls outside viewport (`IntersectionObserver`).
- Browser tab is hidden (`document.visibilityState === 'hidden'`).
- User enables `prefers-reduced-motion: reduce` (render settled hero frame cleanly; keep direct user drags interactive).

---

## 6. Zustand Transient Subscription Pattern

```ts
// Inside useFrame — ZERO React re-renders on continuous updates
useFrame((_, rawDelta) => {
  const delta = Math.min(rawDelta, 0.05); // clamp spike after tab switch!
  const target = useViewerStore.getState().targetRotationY;
  meshRef.current.rotation.y = THREE.MathUtils.damp(
    meshRef.current.rotation.y,
    target,
    6,
    delta
  );
});
```

> **Always clamp `delta` (`Math.min(delta, 0.05)`):** Switching tabs pauses `requestAnimationFrame` and delivers a `3.2s` delta on return — unclamped physics/lerps teleport objects off-screen or explode springs.

---

## 7. Verification Checklist

- [ ] Zero `useState` / `setState` calls inside `useFrame`.
- [ ] `delta` clamped (`<= 0.05s`) in every frame update.
- [ ] R3F dynamically imported with `ssr: false` and explicit `aspect-ratio` wrapper (`CLS = 0`).
- [ ] Single `<Canvas>` architecture (uses `<View>` if multiple 3D cards exist on one route).
- [ ] `frameloop="demand"` used for static/idle-capable viewers; off-screen pausing verified.
- [ ] React `ErrorBoundary` wraps `<Canvas>` to catch shader compile errors or WebGL failures gracefully.
