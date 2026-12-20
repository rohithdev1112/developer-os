# PBR Materials, Lighting, IBL & GLSL Shader Discipline

> **Scope:** Physically calibrated PBR authoring, color-space correctness, HDR image-based lighting (IBL), shadow optimization, and GPU-safe custom GLSL shaders.  
> **Companion:** [gltf-asset-pipeline.md](./gltf-asset-pipeline.md) · [postprocessing.md](./postprocessing.md) · [performance.md](./performance.md)

---

## 1. Color Management & Texture Color Spaces (`MUST`)

Incorrect color space encoding is the #1 cause of washed-out plastics and crushed shadows in Three.js:

| Map / Output | Required Color Space |
|---|---|
| `map` (albedo / base color), `emissiveMap`, `sheenColorMap`, UI `<CanvasTexture>` colors | **`THREE.SRGBColorSpace`** |
| `normalMap`, `roughnessMap`, `metalnessMap`, `aoMap`, `bumpMap`, `displacementMap`, `alphaMap`, `transmissionMap` | **`THREE.NoColorSpace` (Linear)** |
| Renderer output | `gl.outputColorSpace = THREE.SRGBColorSpace` (Three.js r152+ default) |
| Tone mapping | `THREE.ACESFilmicToneMapping` (cinematic roll-off) or `THREE.AgXToneMapping` (modern highlight preservation) — **disable on raw UI/brand colors needing exact hex match, or compensate exposure** |

- Enable `THREE.ColorManagement.enabled = true` (default in modern Three.js / R3F).

---

## 2. Physically Based Material Calibration

Avoid shiny "default plastic" look by respecting real physical ranges:
- **`metalness`:** Usually binary — `0.0` for dielectrics (wood, fabric, paint, plastic, glass, stone) or `1.0` for raw bare metals (aluminum, brass, chrome, gold). Use intermediate values (`0.3–0.7`) only for oxidized/dusty transition zones in textures.
- **`roughness`:** Never use `roughness = 0.0` (mirror sharp artifacts) or uniform `0.5` everywhere — break uniformity with a subtle roughness map (`0.15–0.35` brushed metal, `0.45–0.75` matte paint/ceramic, `0.85–0.98` fabric/concrete).
- **Prefer `MeshStandardMaterial`** as the production workhorse. Upgrade selectively to **`MeshPhysicalMaterial`** *only* on hero materials requiring `clearcoat`, `sheen` (fabric), `iridescence`, or `transmission` (glass — **expensive:** triggers an extra opaque scene render pass!).
- **Avoid double-sided (`THREE.DoubleSide`)** on closed solid meshes — halves culling efficiency and causes normal artifacts; fix wound normals in Blender instead.
- **Avoid `transparent: true` unless genuinely translucent.** Transparent meshes skip early-Z rejection, cause sorting flicker, and incur heavy overdraw. For foliage/grilles/fences, prefer `alphaTest: 0.5` (cutout) over alpha blending.

---

## 3. Lighting & Image-Based Lighting (IBL)

Realism comes **70% from IBL reflections** and **30% from direct light contrast**.

### Recommended Studio Rig (Zero Bloat)
1. **Environment map (IBL):** Self-hosted compressed `.hdr` / `.exr` (`<= 512px–1024px` equirectangular, `<= 400KB`, converted via PMREM once at load) **OR** procedural drei `<Environment>` with `<Lightformer>` panels (0KB external HDR download, crisp studio softbox reflections on metallic/glossy products!).
2. **Do NOT load runtime HDRs from external CDNs** (third-party presets break offline, fail CSP, and stall LCP).
3. **Direct lights:** Keep active lights strictly minimal:
   - `1` Key `directionalLight` (warm or neutral, crisp angle `30–50°` off camera)
   - Optional `1` Rim `directionalLight` (`intensity: 0.4–0.8`, no shadows) for silhouette separation
   - Low `hemisphereLight` or subtle `ambientLight` (`<= 0.25` — high ambient destroys form & contrast!)

### Shadow Performance & Quality Hygiene
- **Prefer baked AO + static lightmaps** for static architecture/products, or drei `<ContactShadows frames={1} />` (bakes ground shadow **once** into a texture for 0 ongoing frame cost!).
- When real-time shadows are required:
  - Allow **max 1** shadow-casting directional light.
  - Tightly fit `shadow-camera` frustum (`left`, `right`, `top`, `bottom`, `near`, `far`) to the actual hero subject — never leave default large bounds producing pixelated blur.
  - Use `shadow-mapSize={[1024, 1024]}` (desktop `2048` max for hero configurator), calibrate `shadow-bias={-0.0005}` + `shadow-normalBias={0.02}` to eliminate shadow acne & peter-panning.
  - Disable `shadowMap.autoUpdate` on static scenes (`shadowMap.needsUpdate = true` only when geometry moves).

---

## 4. Custom GLSL Shader Engineering Rules (`MUST`)

- **Precision discipline:** Declare `precision highp float;` carefully on vertex shaders and `mediump` where safe on mobile fragment shaders (keep `highp` for world positions, raymarching, and UV math exceeding `1024` to avoid banding on iOS/Mali GPUs).
- **Zero dynamic branching/loops over huge counts** inside fragment shaders executed per pixel. Precompute constants, trig, or matrix transforms on the **CPU or vertex shader** (`varying`) instead of repeating identical math per fragment.
- **Avoid `discard` abuse** on mobile Tile-Based Deferred Rendering (TBDR) GPUs — breaks hidden surface removal.
- **Avoid `pow(negative, fractional)` and `normalize(vec3(0.0))`** — produces `NaN` black pixels on Metal/ANGLE/iOS GPUs that bloom smears across the entire viewport! Always clamp inputs:
  ```glsl
  float ndotl = clamp(dot(normal, lightDir), 0.0, 1.0);
  float fresnel = pow(clamp(1.0 - max(dot(normal, viewDir), 0.0), 0.0, 1.0), 3.0);
  ```
- **Guard `uTime` precision:** Wrap elapsed time (`uTime = elapsed % 1000.0`) or pass phase offsets so `sin(uTime)` doesn't lose float precision after hours in an open dashboard tab.
- **Include `#include <tonemapping_fragment>` and `#include <colorspace_fragment>`** at the end of custom `ShaderMaterial` fragment shaders so they match PBR output tone mapping seamlessly.
- **Compile shaders ahead of reveal:** Call `gl.compile(scene, camera)` or keep hero meshes visible/warm inside `<Suspense>` to avoid first-frame shader hitching.

---

## 5. Verification Checklist

- [ ] Albedo/emissive textures set to `SRGBColorSpace`; normal/roughness/metalness/AO set to linear `NoColorSpace`.
- [ ] Self-hosted HDR or `<Lightformer>` environment — zero external runtime HDR CDN fetches.
- [ ] Max 1 real-time shadow-casting light (or baked `<ContactShadows frames={1} />`); shadow frustum tightly fitted.
- [ ] Custom GLSL audited for `NaN`-safe `pow`/`normalize`, zero unnecessary per-fragment CPU-invariant work, wrapped `uTime`.
- [ ] Tested visually on iOS Safari / Android Chrome GPU (TBDR/mediump differences caught early).
