# Scene Graph & GPU Resource Disposal Lifecycle

> **Scope:** Deterministic lifecycle ownership, geometry/material/texture/render-target disposal, `useGLTF` caching semantics, WebGL context loss/restore recovery, and VRAM leak verification.  
> **Companion:** [r3f-architecture.md](./r3f-architecture.md) · [performance.md](./performance.md) · [accessibility-fallback.md](./accessibility-fallback.md)

---

## 1. Why GPU Memory Leaks Kill Web Apps (`MUST`)

JavaScript garbage collection **does NOT automatically free WebGL resources** (`WebGLBuffer`, `WebGLTexture`, `WebGLProgram`, `WebGLFramebuffer`). Every undisposed geometry, material, texture, or `WebGLRenderTarget` stays pinned in VRAM until the browser forcibly kills the tab or triggers `webglcontextlost` — especially catastrophic in SPAs where users navigate back and forth across product pages.

---

## 2. R3F Auto-Disposal vs Manual Ownership

| Resource Origin | R3F Auto-Disposes on Unmount? | Required Action |
|---|---|---|
| Declarative JSX `<boxGeometry />`, `<meshStandardMaterial />` | **Yes** (unless `dispose={null}`) | Never manually dispose inside refs shared elsewhere |
| Imperatively created (`new THREE.BufferGeometry()`, `new THREE.CanvasTexture()`, `new THREE.WebGLRenderTarget()`, `new THREE.ShaderMaterial()`) | **No** | **MUST** call `.dispose()` in `useEffect` cleanup |
| Attached via `primitive={clonedScene}` or dynamically swapped materials/textures | Depends — **never rely on implicit cleanup for clones or swapped maps** | Track ownership explicitly and dispose in cleanup |
| `useGLTF(url)` cached asset | **No** (intentionally cached across mounts) | Leave cache intact while asset is reused; call `useGLTF.clear(url)` when leaving section permanently |
| Shared texture / material across multiple meshes | **No** — disposing it breaks sibling meshes! | Use `dispose={null}` on shared primitives; dispose only when ref count hits `0` or route unmounts |

---

## 3. Canonical Recursive Disposal Helper

Always dispose textures attached to **every** PBR material map slot (not just `material.map`!), plus uniforms holding `THREE.Texture`:

```ts
import * as THREE from 'three';

const TEXTURE_SLOTS = [
  'map',
  'normalMap',
  'roughnessMap',
  'metalnessMap',
  'aoMap',
  'emissiveMap',
  'alphaMap',
  'bumpMap',
  'displacementMap',
  'envMap',
  'lightMap',
  'clearcoatMap',
  'clearcoatNormalMap',
  'clearcoatRoughnessMap',
  'sheenColorMap',
  'sheenRoughnessMap',
  'transmissionMap',
  'thicknessMap',
  'specularIntensityMap',
  'specularColorMap',
] as const;

export function disposeMaterial(material: THREE.Material): void {
  const matRecord = material as unknown as Record<string, unknown>;

  for (const slot of TEXTURE_SLOTS) {
    const tex = matRecord[slot];
    if (tex instanceof THREE.Texture) {
      tex.dispose();
    }
  }

  if (material instanceof THREE.ShaderMaterial) {
    for (const uniform of Object.values(material.uniforms)) {
      if (uniform.value instanceof THREE.Texture) {
        uniform.value.dispose();
      }
    }
  }

  material.dispose();
}

export function disposeObjectTree(root: THREE.Object3D, options?: { keepSharedTextures?: boolean }): void {
  const seenGeometries = new Set<THREE.BufferGeometry>();
  const seenMaterials = new Set<THREE.Material>();

  root.traverse((node) => {
    if (!(node instanceof THREE.Mesh) && !(node instanceof THREE.Points) && !(node instanceof THREE.Line)) {
      return;
    }

    if (node.geometry && !seenGeometries.has(node.geometry)) {
      seenGeometries.add(node.geometry);
      node.geometry.dispose();
    }

    const materials = Array.isArray(node.material) ? node.material : [node.material];
    for (const mat of materials) {
      if (!mat || seenMaterials.has(mat)) continue;
      seenMaterials.add(mat);
      if (options?.keepSharedTextures) {
        mat.dispose();
      } else {
        disposeMaterial(mat);
      }
    }
  });
}
```

### Safe Cleanup Pattern for Swapped Textures & Render Targets
```ts
useEffect(() => {
  const rt = new THREE.WebGLRenderTarget(width, height, { samples: 0 });
  rtRef.current = rt;
  return () => {
    rt.dispose();
    rtRef.current = null;
  };
}, [width, height]);
```

- For dynamically created `ShaderMaterial` or `CanvasTexture` instances inside React, memoize with `useMemo` and dispose inside `useEffect` return (remember React StrictMode double-mounts in dev — ensure creation + disposal is idempotent!).

---

## 4. Cloning GLTF Scenes Without Mutating Cache

`useGLTF` returns a **shared cached scene graph**. Mutating `scene.traverse(m => m.material.color.set(...))` directly corrupts every other component using that GLB.
- Clone with `SkeletonUtils.clone(scene)` for rigged/skinned meshes, or `scene.clone(true)` for static meshes.
- When swapping material colors per instance, clone only the **specific material** you mutate (preserving shared textures!), and dispose that cloned material on unmount (`options: { keepSharedTextures: true }`).

---

## 5. WebGL Context Loss & Restoration (`MUST`)

Handle abrupt GPU resets (driver crash, iOS background eviction, VRAM pressure) gracefully:

```ts
useEffect(() => {
  const canvas = gl.domElement;

  const handleContextLost = (event: Event) => {
    event.preventDefault(); // Allows browser to restore context later
    onContextLost();        // Swap UI to crisp static fallback banner/poster
  };

  const handleContextRestored = () => {
    onContextRestored();    // Re-initialize procedural textures/renderTargets & invalidate()
  };

  canvas.addEventListener('webglcontextlost', handleContextLost, false);
  canvas.addEventListener('webglcontextrestored', handleContextRestored, false);

  return () => {
    canvas.removeEventListener('webglcontextlost', handleContextLost, false);
    canvas.removeEventListener('webglcontextrestored', handleContextRestored, false);
  };
}, [gl, onContextLost, onContextRestored]);
```

- In `onContextRestored`, re-upload any procedural `DataTexture` / `CanvasTexture` (`needsUpdate = true`), re-compile custom post-processing passes, and trigger `invalidate()`.
- If context fails to restore after timeout (e.g., `3s`), stay permanently on the accessible static fallback rather than showing a blank black rectangle.

---

## 6. Leak Verification Protocol (`MUST` Before Release)

1. Log `gl.info.memory` (`{ geometries, textures }`) and `gl.info.render` (`{ calls, triangles, points, lines }`) in dev overlay/console.
2. Navigate **Into 3D Route → Wait Loaded → Navigate Away → Repeat 5×**.
3. **Pass criterion:** `geometries` and `textures` return to exact baseline (±0) after each cycle (excluding intentionally cached singleton textures). Any monotonic climb indicates an undisposed GPU leak.
4. Test `WEBGL_lose_context` extension manually in DevTools Console (`ext.loseContext()`, wait `1s`, `ext.restoreContext()`) to verify seamless fallback & recovery.
