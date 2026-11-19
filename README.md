# LOST&FOUND — Developer Workspace (`optimized` snapshot)

**English** | [Українська](README.uk.md)

> **Branch notice:** You are viewing the **`optimized`** snapshot branch, created from `dev` at commit `3cbbe05` on 2026-11-19.
> It contains the complete current working tree (including in-progress gameplay, asset and tooling changes that were uncommitted on `dev` at snapshot time) plus the performance investigation notes below.
> The `dev` and `main` branches were not modified.

## Tech Stack
- **Engine:** Godot `4.8`
- **Renderer:** `Forward Plus` (Vulkan by default; the forced D3D12 driver was removed)
- **Physics:** `Jolt Physics`
- **3D Authoring:** Blender Python (`.py`) → `.blend` → `.glb` / `.gltf`

## Performance Optimization Notes (`optimized` branch)

This section records the performance investigation done for this snapshot. Measurements were taken on the project's target laptop (NVIDIA GeForce RTX 3050 Ti Laptop, Godot 4.8 beta4, Forward+, Vulkan) with the game window at 1920x1080 and the 3D viewport at 1422x800 (`canvas_items` stretch from the 1280x800 base size). Absolute numbers drift with GPU clocks and background load, so always compare A/B runs taken back-to-back.

### Optimizations already applied in this snapshot

- **Volumetric fog froxels:** the project-level overrides `rendering/environment/volumetric_fog/volume_size=256` and `volume_depth=128` were removed, so the engine defaults (64/64) are used. With the old overrides the fog block alone cost about 5.4 ms at 1080p (`Render Fog` 3.83 ms + `Filter Fog` 1.07 ms + `Integrate Fog` 0.47 ms) and the whole frame was about 12.4 ms; with the defaults the fog block is about 0.25 ms and the frame about 7-8 ms.
- **SSIL disabled** in both `resources/world/hangar_environment.tres` and `resources/world/airfield_environment.tres` (`ssil_enabled` removed).
- **Screen-space AA disabled:** `anti_aliasing/quality/screen_space_aa=2` was removed from `project.godot`.
- **Forced D3D12 driver removed:** `rendering_device/driver.windows="d3d12"` was removed from `project.godot`; the project runs on the default Vulkan driver (D3D12 measured roughly equal on this machine, so it is not the root cause of any slowdown, but Vulkan is now the default).
- **`resources/materials/world/hangar_surface.gdshader` reduced from 12 to 6 texture fetches per fragment.** Albedo keeps the full triplanar blend (3 fetches); the macro, ORM and normal detail swatches now sample only the dominant projection axis (1 fetch each). The normal is remapped from the dominant axis back to world space. Measured A/B gain at 1080p was about 0.7 ms (~7%). Trade-off: on curved surfaces there may be visible seams where the dominant axis flips.

### Current GPU profile (stable run)

| Stage | Cost |
| :--- | :--- |
| Render Opaque Pass | 4.7-5.1 ms |
| Render Depth Pre-Pass | 0.5-0.6 ms |
| Render Directional/SpotLight Shadows | 0.3-0.6 ms |
| Process SSCS (contact shadows) | 0.5-0.6 ms |
| Process SSAO | ~0.25 ms |
| Fog (Render + Filter + Integrate) | ~0.25 ms |
| Glow | ~0.35 ms |
| Tonemap | ~0.25 ms |
| **Full frame (GPU)** | **~7-8 ms** |

The in-game profiler can show about 6 ms for the opaque pass in other views/resolutions, which is the same order of magnitude.

### Opaque pass: where the time actually goes

Stable A/B measurements in the hangar view (delta against the 4.66 ms baseline):

| Change | Opaque Pass | Delta |
| :--- | :--- | :--- |
| Baseline | 4.66 ms | - |
| Hide all 5 interior SpotLights | 3.47 ms | -1.19 ms |
| Disable shadows on the 3 shadowed SpotLights | 4.03 ms | -0.63 ms |
| Hide all 4 OmniLight3D fills | 4.12 ms | -0.53 ms |
| Disable the Sun shadow | 4.52 ms | -0.14 ms |
| Replace every material with a plain PBR material | ~4.7 ms | 0 |

Conclusions:

- The opaque pass is dominated by **per-pixel realtime lighting**, not by texture fetch count. Replacing the triplanar materials with a simple PBR material gave no measurable gain, so do not simplify `hangar_surface.gdshader` further for performance.
- The interior lamps are `light_bake_mode=Dynamic` and are **not** baked into the LightmapGI; hiding them visibly darkens the interior.
- The Sun shadow is cheap in this view; do not disable it.

### Recommended next steps (ranked by benefit/risk)

1. **Disable `shadow_enabled` on the two front ceiling SpotLights** (`MiddleFrontLeft`, `MiddleFrontRight` in `scenes/world/hangar.tscn`), optionally keeping the `WorkbenchTaskLight` shadow. Saves ~0.4-0.6 ms; side-by-side screenshots showed no visible difference in the hangar wide shot.
2. **Remove or merge the 4 OmniLight3D fills** (`RearLeftFill`, `RearRightFill`, `FrontLeftFill`, `FrontRightFill`, energy 0.3-0.36). Saves ~0.5 ms; the interior becomes slightly darker near the walls.
3. **Bake the interior lamps into the LightmapGI**: set their bake mode to Static, rebake in the editor, then disable most of them at runtime and keep only 1-2 dynamic lights for the baggage and the player. Potentially saves ~1.2-1.7 ms. Dynamic props will lose the lamp lighting, so this needs a visual check and a rebake workflow.
4. **If more headroom is needed**, consider disabling global contact shadows (`lights_and_shadows/contact_shadow/enabled` in `project.godot`, ~0.5 ms), glow (~0.35 ms) or SSAO (~0.25 ms). These are outside the opaque pass but count toward the frame.

### Investigated and rejected

- **Depth Pre-Pass is not the bottleneck.** It costs about 0.4-0.6 ms in the current build, not the tens of milliseconds suspected earlier. Setting `rendering/driver/depth_prepass/enable=false` (both the namespaced and section-relative spellings were tested) does not remove the stage in Godot 4.8 beta4; it appears to be unconditional in Forward+.
- **`WarehouseStyle` screen-reading post-process is not the prepass trigger.** Removing the `hint_normal_roughness_texture` sampler and the crease effect gives no performance gain (912 vs 911 draw calls) and only degrades the look.
- **SSAO, SSIL, volumetric fog and contact shadows are not prepass triggers** either; disabling each of them did not change the draw call count.
- **D3D12 vs Vulkan is not the cause.** D3D12 measured about the same or slightly faster; the 27 ms figures were not reproducible with either driver on the current build.
- **Do not profile with `--max-fps`.** Capping the frame rate makes the laptop GPU downclock and inflates all stage times; use `--fixed-fps` and interleave A/B runs.

### Where to look

- `project.godot` -> `[rendering]`: contact shadows, directional shadow atlas size (8192), multi-bounce occlusion, tighter shadow caster culling (currently `false`).
- `resources/world/hangar_environment.tres`, `resources/world/airfield_environment.tres`: SSAO/SSIL/glow/tonemap/fog settings.
- `resources/materials/world/hangar_surface.gdshader` and the materials that use it (hangar shells, apron, grass, asphalt, AN-225 paints): world-space triplanar PBR.
- `scenes/world/hangar.tscn` -> `Lighting`: Sun (angular distance, split blending, 140 m shadow distance), 4 OmniLight3D fills, 4 ceiling SpotLights (2 with shadows), WorkbenchTaskLight, LightmapGI, ReflectionProbe.
- `scenes/world/main.tscn`: the full-screen `WarehouseStyle` quad (`extra_cull_margin` 16384, ignored by occlusion culling).
- `resources/materials/world/warehouse_style.gdshader` / `.tres`: outline, toon, grade and vignette post-process.

### How to profile

```bash
# GPU stage timings of the full world (Forward+)
Godot_v4.8-beta4_win64_console.exe --path . --fixed-fps 30 --quit-after 300 --gpu-profile _DevTest/debug_sandbox.tscn

# Capture reference frames (Movie Maker writes a PNG sequence)
Godot_v4.8-beta4_win64_console.exe --path . --write-movie /tmp/shots/frame.png --fixed-fps 30 --quit-after 12 _DevTest/debug_sandbox.tscn
```

The temporary probe scenes used for these measurements were removed after the investigation; recreate them in `_DevTest/` (never in `scenes/` or `scripts/`) if new A/B tests are needed.

## Repository & Branching Workflow
- **`dev`** — active development branch containing the entire project: Godot scenes/scripts, `_DevTest/` sandbox, Blender source files (`.py`, `.blend`), `AGENTS.md`, and CI workflows. All commits and PRs go here.
- **`main`** — clean runtime-only Godot branch automatically built from `dev` by [`.github/workflows/sync-dev-to-main.yml`](.github/workflows/sync-dev-to-main.yml). Direct commits to `main` are forbidden.
  - On every push to `dev`, GitHub Actions strips `_DevTest/`, `.github/`, `docs/`, `AGENTS.md`, `assets/**/src/`, and all `*.blend*` / `*.py` files, and replaces `README.md` and `README.uk.md` with [`.github/README.main.md`](.github/README.main.md) and [`.github/README.main.uk.md`](.github/README.main.uk.md).

## Project Structure
```text
res://
├── project.godot              # Godot 4.8 project configuration
├── AGENTS.md                  # Mandatory rules for AI agents & contributors
├── _DevTest/                  # Dev-only test scenes & screenshots (excluded from main)
│   └── screenshots/           # Contains .gdignore
├── assets/
│   ├── 3d/<category>/<name>/
│   │   ├── <name>.glb         # Runtime 3D model used by Godot
│   │   └── src/               # .gdignore + <name>.py + <name>.blend (excluded from main)
│   ├── textures/
│   ├── audio/
│   └── fonts/
├── resources/                 # .tres resources (materials, item/entity data, themes)
├── scenes/                    # Game scenes (.tscn) organized by domain
└── scripts/                   # Shared .gd scripts and custom Resource classes
```

## Key Development Rules
1. **Read [`AGENTS.md`](AGENTS.md) before making changes.**
2. **Godot-first (minimal `.gd`):** prefer built-in nodes, `.tscn` composition, `.tres` `Resource` configs, `InputMap`, signals, and `AnimationPlayer` / `AnimationTree` over writing GDScript. Never procedurally build half a scene in code if it can be authored in `.tscn`.
3. **Strict `_DevTest/` isolation:** never create original game assets or duplicate scenes inside `_DevTest/`. Test scenes must reference real `res://` assets and scenes directly.
4. **3D pipeline:** generate via Blender `.py` → save `.blend` in `assets/3d/.../src/` → export `.glb` for Godot.
5. **Separate READMEs:** keep developer docs in `README.md` / `README.uk.md`, and player-facing store/launch pages in `.github/README.main.md` / `.github/README.main.uk.md`.
