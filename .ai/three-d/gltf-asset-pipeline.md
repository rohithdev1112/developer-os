# GLTF / GLB Asset Pipeline & Compression Budgets

> **Scope:** Production asset authoring, GLB optimization (`gltf-transform`), Meshopt vs Draco geometry compression, KTX2/Basis Universal GPU texture transcoding, and CI size/topology gates.  
> **Companion:** [performance.md](./performance.md) · [materials-lighting-shaders.md](./materials-lighting-shaders.md) · [scene-graph-lifecycle.md](./scene-graph-lifecycle.md)

---

## 1. Format & Delivery Standard (`MUST`)

- Ship **binary `.glb` (glTF 2.0)** exclusively for runtime 3D assets.
- **Forbidden in `public/` or runtime bundles:** `.obj`, `.fbx`, `.dae`, `.blend`, `.usd` (authoring/source formats only — store in external design storage or Git LFS outside build output), uncompressed multi-MB PNG/TGA texture folders.
- Version assets with content hashes or versioned filenames when served with `Cache-Control: public, max-age=31536000, immutable`.

---

## 2. Geometry & Texture Budgets Per Asset Class

| Asset Tier | File Size (GLB) | Triangles | Materials | Max Texture Resolution |
|---|---|---|---|---|
| **Hero Product / Feature Object** | `<= 1.5 MB` (hard cap `2.5 MB`) | `30k–100k` | `1–6` | `1024px–2048px` (KTX2) |
| **Secondary Prop / Environment Piece** | `<= 400 KB` | `2k–15k` | `1–2` | `512px–1024px` (KTX2) |
| **Instanced Foliage / Debris / Tile** | `<= 100 KB` | `100–2k` | `1` | `256px–512px` (atlas) |
| **Complex CAD / Industrial Configurator** | `<= 5 MB` initial + streamed LODs | `<= 300k` visible | Merged/atlased | `1024px–2048px` (KTX2) |

---

## 3. Automated Optimization Pipeline (`gltf-transform`)

Run every raw export from Blender/Maya/CAD through a deterministic optimization step before committing or uploading to CDN:

```bash
# Inspect topology, draw calls, textures, and memory footprint first
npx @gltf-transform/cli inspect input.glb

# Production optimization: weld, simplify (if needed), compress geometry (Meshopt) + GPU textures (KTX2)
npx @gltf-transform/cli optimize input.glb output.glb \
  --compress meshopt \
  --texture-compress ktx2 \
  --texture-size 1024 \
  --simplify-error 0.001
```

### Meshopt vs Draco Decision Matrix

| Factor | **Meshopt (`EXT_meshopt_compression`)** | **Draco (`KHR_draco_mesh_compression`)** |
|---|---|---|
| **Decode speed** | **Ultra-fast** (small WASM, ~2–5x faster decode, tiny mobile stall) | Slower CPU decode; heavier WASM decoder (~180KB+) |
| **Compression ratio** | Very strong (pairs excellently with Brotli/Gzip HTTP compression!) | Slightly smaller raw file for huge smooth static meshes |
| **Vertex attribute / animation support** | Native support for morph targets, skinning, instancing, normals | Static geometry focus; quantizes attributes aggressively |
| **Recommendation** | **Default choice for web apps & mobile** | Use only for giant static CAD/architectural scans where raw bytes dominate |

### Why KTX2 / Basis Universal Textures Are Mandatory for Heavy Scenes
Raw PNG/JPEG downloads small over HTTP, **but decompresses to massive uncompressed RGBA VRAM on the GPU** (`1` x `4096×4096` PNG = **~85 MB VRAM** with mipmaps!).
- **KTX2 (`UASTC` for normal/hero detail, `ETC1S` for diffuse/roughness/AO)** stays compressed **inside GPU VRAM** (`~4–6x` smaller VRAM footprint!), uploads faster, and avoids mobile tab crashes.
- **Channel packing (ORM):** Pack **O**cclusion (`R`), **R**oughness (`G`), and **M**etalness (`B`) into a single texture instead of 3 separate downloads/samplers.
- **Self-host decoder WASM files** (`draco/`, `basis/` in `public/decoders/` or bundled) — never rely on unpkg/gstatic CDN URLs that break offline or trigger CSP violations!

---

## 4. Blender / Authoring Pre-Export Checklist

Clean geometry beats aggressive post-compression:
- Apply all transforms (`Scale = (1,1,1)`, `Rotation = (0,0,0)`), place logical pivot at bottom-center or rotation origin.
- Delete hidden interior/backface geometry invisible to the user.
- Keep unit scale in **meters** (`1 unit = 1m`) with `+Y` up (standard glTF).
- Merge meshes sharing identical material into single objects to slash draw calls (keep separately named nodes only for animated/clickable parts).
- Bake procedural Blender shader nodes (Noise, Voronoi, AO) into flat PBR image maps — procedural Blender graphs do **not** export to glTF!
- Name interactive nodes explicitly (`Door_Left`, `Wheel_FL`, `Screen_Display`) so R3F code references semantic names rather than `Object_47`.
- Use `gltfjsx --types --keepnames --transform` to generate strictly typed TSX bindings matching node names cleanly.

---

## 5. CI / Pre-Release Asset Gate

Enforce automated checks in CI on `assets/**/*.glb`:
- Fail build if any single `.glb` exceeds budget (`> 2.5 MB` hero / `> 5 MB` configurator).
- Fail build if `inspect` reports textures `> 2048px` (unless explicitly allowlisted) or uncompressed PNG/JPG inside hero packs.
- Verify decoder paths (`setDecoderPath('/decoders/draco/')` / `setTranscoderPath('/decoders/basis/')`) resolve `200 OK` with proper `application/wasm` MIME header.
