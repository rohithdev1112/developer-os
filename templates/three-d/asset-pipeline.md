# 3D Asset Pipeline Specification (GLTF / GLB)

> **Format Standard:** glTF 2.0 binary (`.glb`) for runtime; source `.blend` / `.fbx` stored outside the web bundle.  
> **Goal:** Smallest deterministic asset payload with clean PBR shading and zero runtime leaks.

---

## 1. Directory & Naming Convention

```text
assets-3d/
├── source/              # Raw DCC files (.blend, high-poly bakes) — NOT served to users
└── dist/                # Optimized runtime assets copied to public/models/
    ├── <asset>.v1.glb   # Content-versioned immutable filenames (Cache-Control: immutable)
    └── <asset>-poster.avif  # Matching fallback & LCP poster image
```

- Lowercase kebab-case filenames only (`hero-device.v1.glb`).
- Mesh & node names semantic and stable if animated or targeted by code (`chassis_main`, `screen_glass`).

---

## 2. Optimization Pipeline (`gltf-transform`)

Run sequentially in CI or before committing runtime `.glb` files:

```bash
# 1. Inspect raw stats (triangles, materials, textures, draw calls)
npx @gltf-transform/cli inspect input.glb

# 2. Deduplicate, prune unused nodes, resize textures, compress geometry + textures
npx @gltf-transform/cli optimize input.glb output.v1.glb \
  --compress meshopt \
  --texture-compress ktx2 \
  --texture-size 1024

# 3. Validate final glTF 2.0 compliance
npx gltf-validator output.v1.glb
```

> **Note:** Configure the corresponding `MeshoptDecoder` / `KTX2Loader` (with self-hosted Basis transcoder WASM) in production — never load decoder scripts from unpinned third-party CDNs under strict CSP.

---

## 3. Authoring & Export Rules

- **Real-world scale:** `1 unit = 1 meter`, Y-up, origin centered at base (`y = 0`).
- **Apply transforms** (scale `1,1,1`, rotation `0,0,0`) before export.
- **Materials:** Share PBR materials aggressively; avoid unique material per identical mesh.
- **Color spaces:** Base color / emissive in `sRGB`; normal / roughness / metallic / AO in linear.
- **Compression:** Prefer `Meshopt` for fast decode + streaming over Draco when bundle latency matters; use `KTX2 (ETC1S)` for diffuse and `UASTC` for normal maps.

---

## 4. CI Budget Gate

Fail asset PRs if any single file exceeds:
- Hero asset: `<= 2.5 MB` compressed (`.glb`)
- Supporting prop: `<= 500 KB` compressed
- Max texture dimension: `2048px` (hero) / `1024px` (props)
- Validation errors from `gltf-validator`: `0`
