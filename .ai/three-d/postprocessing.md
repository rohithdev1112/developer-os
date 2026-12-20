# Post-Processing & Visual Effects Budgets

> **Scope:** Selective `@react-three/postprocessing` usage, `EffectComposer` pass merging, HDR bloom calibration, tone-mapping ownership, multisampling trade-offs, and mobile tiering.  
> **Companion:** [materials-lighting-shaders.md](./materials-lighting-shaders.md) · [performance.md](./performance.md) · [r3f-architecture.md](./r3f-architecture.md)

---

## 1. Default Rule: Earn Every Full-Screen Pass (`MUST`)

Post-processing runs fragment shaders across **every pixel on screen, every frame** — multiplying fill-rate cost massively on retina/mobile screens.
- **Ask first:** Can crisp IBL reflections, proper PBR roughness, `<ContactShadows>`, and ACES/AgX tone mapping achieve the look with **0 post-processing passes**? Usually yes.
- **Budget:**
  - **Marketing hero / mobile:** `0–1` merged composer pass (`Bloom` selective only, **or none**).
  - **Desktop configurator / showcase:** Max `1` merged `EffectComposer` with `2–3` lightweight effects (`Bloom`, subtle `Vignette`, `ToneMapping`).
  - **Forbidden on mobile floor:** Screen-space ambient occlusion (`N8AO`/`SSAO`), depth-of-field (`DOF`), volumetric fog raymarching, and heavy multi-pass motion blur.

---

## 2. Proper `@react-three/postprocessing` Configuration

Always prefer `@react-three/postprocessing` (built on `pmndrs/postprocessing` uber-shader **pass merging**), which fuses multiple effects into a single GPU pass instead of chaining Three.js `EffectComposer` passes separately:

```tsx
import { EffectComposer, Bloom, ToneMapping, Vignette } from '@react-three/postprocessing';
import { ToneMappingMode } from 'postprocessing';

export function PostFX({ enableFX }: { enableFX: boolean }) {
  if (!enableFX) return null; // Disable completely on low/mobile quality tier

  return (
    <EffectComposer
      multisampling={0}   // Keep 0 on mobile/alpha scenes; max 4 only on dedicated desktop GPUs
      frameBufferType={THREE.HalfFloatType}
    >
      <Bloom
        mipmapBlur
        luminanceThreshold={1.05} // Selective: ONLY HDR emissive pixels > 1.0 glow!
        intensity={0.35}
        radius={0.6}
      />
      <Vignette offset={0.35} darkness={0.28} />
      <ToneMapping mode={ToneMappingMode.ACES_FILMIC} />
    </EffectComposer>
  );
}
```

### Critical Gotchas (`MUST NOT`)
1. **Double tone mapping:** When `EffectComposer` is mounted, R3F / postprocessing expects **`<ToneMapping />` as the LAST effect** — never leave renderer tone mapping double-applied over a tonemapped pass (causes washed-out gray/muddy colors). Set `toneMapped={false}` **only** on HDR emissive materials intended to exceed `1.0` and trigger selective bloom.
2. **Global bloom wash (`luminanceThreshold < 1.0`):** Low threshold blooms white cards, bright reflections, and specular glints into blurry soup. Drive selective bloom strictly by setting `luminanceThreshold={1.0+}` and boosting only target emissive material colors (`emissiveIntensity={1.5–2.5}`, `toneMapped={false}`).
3. **`mipmapBlur` over legacy Kawase/Gaussian:** Produces cleaner, wider, smoother HDR glow at a fraction of the GPU cost.
4. **Heavy MSAA (`multisampling={8}`):** Crashes or crawls on mobile/Safari WebGL. Keep `multisampling={0}` (or `4` strictly gated on high-tier desktop GPUs without transparency conflicts).
5. **Incompatible with `frameloop="demand"` edge case:** Ensure `invalidate()` fires once after composer/textures finish compiling so the first visible frame renders post-processed cleanly.

---

## 3. Effect Cost & Tiering Matrix

| Effect | GPU Cost | Desktop High | Desktop Mid | Mobile Low/Mid |
|---|---|---|---|---|
| `ToneMapping` (ACES / AgX) | Negligible (free in renderer; cheap in composer) | Yes | Yes | Renderer native (no composer!) |
| `Bloom` (`mipmapBlur`, selective) | Low–Medium | Yes (subtle `0.2–0.45`) | Yes | **Off** (or baked glow sprite) |
| `Vignette` / `ColorGrading` / `LUT` | Very Low (merged free) | Optional subtle | Optional | **Off** (CSS radial overlay free!) |
| `SMAA` (instead of MSAA) | Low–Medium | Only if `multisampling={0}` shows aliasing | Optional | **Off** |
| `N8AO` / `SSAO` | **High** | Rare hero showcase only | **Off** (bake AO in Blender!) | **Never** |
| `DepthOfField` | **High** | Marketing screenshot / cutscene only | **Off** | **Never** |
| `ChromaticAberration` / `Noise` | Low (visual fatigue risk!) | Restrained (`< 0.001` / `0.02`) or **avoid** | **Off** | **Off** |

> **Free CSS Tip:** Need a subtle vignette framing the canvas? Use a CSS `radial-gradient` overlay (`pointer-events: none`) instead of spinning up an entire WebGL `EffectComposer` framebuffer!

---

## 4. Verification Checklist

- [ ] No double tone mapping; colors match calibrated un-composed baseline.
- [ ] Selective bloom (`luminanceThreshold >= 1.0`, `mipmapBlur`) glows only intentional emissives — zero milky white haze.
- [ ] `EffectComposer` unmounted entirely on low-tier/mobile fallback (native renderer tone mapping active).
- [ ] Zero `NaN` black bloom squares caused by unbounded shader outputs on iOS/ANGLE GPUs.
- [ ] GPU frame time measured **with and without** composer; confirm budget headroom (`<= 16.6ms` total).
