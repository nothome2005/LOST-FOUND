<div align="center">
  <img src=".github/assets/github_banner.png" width="100%" alt="LOST&amp;FOUND — Developer Workspace Banner">
  <h1>Developer Workspace (<code>dev</code>)</h1>
  <p>
    <strong>Architecture, Godot-first guidelines, asset pipelines, and CI branch synchronization for LOST&amp;FOUND.</strong>
  </p>
  <p>
    <strong>English</strong> | <a href="README.uk.md">Українська</a>
  </p>
  <p>
    <img src="https://img.shields.io/badge/Version-0.9.0-D99B26" alt="Version 0.9.0">
    <img src="https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.8">
    <img src="https://img.shields.io/badge/Renderer-Forward%2B-orange" alt="Forward Plus">
    <img src="https://img.shields.io/badge/Physics-Jolt%20Physics-blue" alt="Jolt Physics">
    <img src="https://img.shields.io/badge/Branch-dev-yellow" alt="Branch dev">
  </p>
</div>

> **Branch notice:** You are viewing **`dev`** — the full development workspace containing Godot scenes, `_DevTest/` sandboxes, Blender/Material Maker/audio source pipelines, design docs, and GitHub Actions.  
> For the clean runtime-only Godot project and player showcase, switch to **[`main`](../../tree/main)**.

---

## 1. Tech Stack & Engine Configuration

| Component | Configuration / Tooling |
| :--- | :--- |
| **Engine** | Godot `4.8` (`application/config/version = "0.9.0"` in `project.godot`) |
| **Entry Scene** | `res://scenes/ui/dossier_menu.tscn` (interactive kraft-dossier & 3D vortex menu) |
| **Renderer** | `Forward Plus` (`AgX`, contact shadows, `8192` directional shadow, `screen_space_aa=2`, occlusion culling) |
| **Visual Style** | `warehouse_style.tres` post-process (`1 px` warm-brown comic-ink outline + 6-step soft toon PBR) + switchable `visual_style_catalog.tres` |
| **Physics** | `Jolt Physics` on separate thread; 5 named 3D layers (`World`, `Luggage`, `Player`, `BaggageHardware`, `PileDecor`) |
| **Autoload Singletons** | `Settings` (`scripts/settings/game_settings.gd`), `Directives` (`scripts/economy/directives_manager.gd`) |
| **Global Shader Uniforms** | `uv_beam_pos`, `uv_beam_dir`, `uv_beam_params`, `uv_beam_energy` (UV flashlight reveal) |
| **3D / Texture / Audio** | Blender `.py` → `.blend` → `.glb`; Material Maker (`.ptex`) / Python; `lostwave` + `ffmpeg` / `numpy` |

---

## 2. Repository Structure

```text
res://
├── project.godot                  # Single source of truth for version, InputMap, physics layers, shaders
├── export_presets.cfg             # Release export config (excludes *_DevTest/*)
├── AGENTS.md                      # Mandatory architectural & workflow rules for AI agents and devs
├── README.md / README.uk.md       # Developer documentation (this branch only)
├── AUTOMATION_AND_SHOP_GDD.md     # Core loop, lock puzzles, modular automation & economy spec
├── CREDITS.md                     # Third-party audio attributions
├── lost_and_found_lf.svg / .png   # Game emblem & boot splash
├── icon.ico                       # Windows executable icon
│
├── .github/
│   ├── README.main.md / .uk.md    # Player-facing READMEs swapped into main on sync
│   ├── assets/                    # GitHub banner & showcase screenshots (stripped from main)
│   └── workflows/
│       └── sync-dev-to-main.yml   # Automated dev -> main strip & sync pipeline
│
├── _DevTest/                      # Dev-only test scripts, sandboxes & screenshots (stripped from main)
│   └── screenshots/               # Contains .gdignore (never imported by Godot)
│
├── assets/
│   ├── 3d/<category>/<asset>/
│   │   ├── <asset>.glb            # Runtime glTF binary used by Godot scenes
│   │   └── src/                   # .gdignore + Blender <asset>.py & <asset>.blend (stripped from main)
│   │   # Categories: aircraft/, archive/, automation/, baggage/, environment/, equipment/, finds/, locks/, props/, ui/
│   ├── textures/                  # UI, cursors, bestiary, tutorial posters, decals, world PBR (src/ ignored)
│   ├── audio/                     # 48kHz WAV / OGG SFX & cassette loops (src/ & minenoedit/ stripped from main)
│   ├── fonts/                     # Display & typewriter fonts
│   └── video/tutorial/            # .ogv tutorial clips paired with .webp posters
│
├── docs/                          # Design, style & asset pipeline docs (stripped from main)
│   ├── STYLE.md                   # Canonical visual style, palette & lighting reference
│   ├── GDD_CONTRABAND_LOOP.md     # Directives, ClaimsBoard & pneumatic sorting tubes spec
│   ├── TUTORIAL_PIPELINE.md       # Tutorial notebook budget, clip mapping & capture pipeline
│   ├── assets/                    # 3D_MODELS.md, TEXTURES_AND_MATERIALS.md, AUDIO.md
│   └── website/                   # Standalone site & itch-io/ store assets (itch_cover_icon.png, itch_header_banner.png)
│
├── resources/                     # .tres configs, materials, style presets, themes, item/equipment catalogs
│   ├── audio/                     # AudioStreamRandomizer & cue resources
│   ├── baggage/                   # Baggage palettes & content distributions
│   ├── economy/                   # Equipment catalog (23 items), directives, achievements
│   ├── finds/                     # FindItemRegistry (26 standard + 9 secret items)
│   ├── materials/                 # warehouse_style.tres, shaders, PBR materials
│   ├── style_presets/             # Runtime visual shader preset catalog
│   ├── ui/                        # hud_theme.tres, main_menu_theme.tres, pause_folder_theme.tres, tech_tree_theme.tres
│   └── world/                     # hangar_environment.tres
│
├── scenes/                        # Domain-organized .tscn scenes
│   ├── automation/                # baggage_turtle, sorting_conveyor, conveyor_analyzer, ground_vacuum, bench_opener, etc.
│   ├── baggage/                   # spinner_suitcase, leather_trunk, metal_case, duck_bag, travel_duffel
│   ├── effects/                   # Dust, air puffs & impact VFX
│   ├── items/                     # Pickable world baggage & sorting_tube (Green/Red)
│   ├── player/                    # player.tscn (First-Person CharacterBody3D + component nodes)
│   ├── ui/                        # dossier_menu.tscn, main_menu.tscn, hud.tscn, tech_tree_overlay.tscn, tutorial_layer.tscn
│   └── world/                     # main.tscn, hangar.tscn, hangar_yard.tscn, an225_mriya.tscn, terminal_pc.tscn
│
└── scripts/                       # Reusable GDScript modules & Resource definitions
    ├── automation/                # Autonomous machines & conveyor routing logic
    ├── baggage/                   # Locks, dials, latches, zippers & suitcase assembly
    ├── economy/                   # DirectivesManager, progression & shop logic
    ├── import/                    # Asset import helpers
    ├── items/                     # Interactable props, tubes & find behaviors
    ├── resources/                 # Custom Resource classes (FindItemData, EquipmentProduct, TutorialPageData, etc.)
    ├── settings/                  # GameSettings persistence & graphics/audio bindings
    ├── ui/                        # Thin UI controllers bound via signals
    └── world/                     # Hangar arrival sequence, ClaimsBoard, aircraft staging
```

> **Note on local editor tooling:** An optional Godot editor plugin (`addons/lost_found_studio/`) is listed in `.gitignore` and distributed separately rather than tracked inside the repository.

---

## 3. Branching Workflow & Automated Sync (`dev` → `main`)

- **`dev` is the sole development branch.** All commits, experiments, asset authoring, and pull requests target `dev` (or feature branches merged into `dev`).
- **Never commit or push directly to `main`**, and never run `git checkout main` in the working tree to manually clean files.
- On every push to `dev`, [`.github/workflows/sync-dev-to-main.yml`](.github/workflows/sync-dev-to-main.yml) builds a clean Godot project for `main`:
  1. Strips `_DevTest/`, `.github/`, `docs/`, `AGENTS.md`, `*.docx`, and stray `*.py` / `*.blend*` files.
  2. Removes all `assets/**/src/` source directories.
  3. Replaces `README.md` and `README.uk.md` with [`.github/README.main.md`](.github/README.main.md) and [`.github/README.main.uk.md`](.github/README.main.uk.md).
  4. Force-syncs the resulting clean runtime tree to `main`.

### Versioning (`project.godot`)

- `application/config/version` in [`project.godot`](project.godot) is the single source of truth (`MAJOR.MINOR.PATCH`, no `v` prefix).
- UI reads this dynamically via `ProjectSettings.get_setting("application/config/version")` — never hardcode version numbers in scripts, scenes, or translations.

---

## 4. Development Rules & Architecture

Read [`AGENTS.md`](AGENTS.md) and [`docs/STYLE.md`](docs/STYLE.md) before modifying code, scenes, or assets.

1. **Godot-first (Minimal `.gd`):**
   - Prefer `.tscn` scene composition, Inspector properties, `.tres` `Resource` data classes, `InputMap`, `Timer`, `Tween`, and `AnimationPlayer` / `AnimationTree` over imperative code.
   - Never procedurally construct scene hierarchies or UI layouts via `.new()` in `_ready()`.
   - Keep scripts focused (~150–250 lines) with strict static typing, `@export` groups/ranges, `##` docstrings, and `%SceneUniqueName` references.
2. **Call Down, Signal Up:**
   - Parent nodes may call child component methods; child components only emit signals upward and never couple to parent logic via `get_parent()`.
   - Avoid tight `preload()` cross-dependencies between gameplay entities; use groups or method checks (`has_method`).
3. **UI Standards:**
   - Style visually via `Theme` resources (`resources/ui/*.tres`) and container layout (`MarginContainer`, `VBoxContainer`, `GridContainer`). Never position UI with hardcoded pixel coordinates in scripts.
4. **Strict `_DevTest/` Isolation:**
   - Never create original game models, textures, or duplicate gameplay scenes inside `_DevTest/`. Every test scene must reference real `res://scenes/...`, `res://assets/...`, and `res://resources/...` paths directly.
   - Production scenes and scripts must **never** reference anything under `res://_DevTest/`.

---

## 5. Asset Pipelines & Verification

| Domain | Pipeline & Standards | Reference Guide |
| :--- | :--- | :--- |
| **3D Models** | Blender `.py` generator → `.blend` in `assets/3d/.../src/` (`.gdignore`) → `.glb` (`1 unit = 1 m`, `-Z` forward, `+Y` up) | [`docs/assets/3D_MODELS.md`](docs/assets/3D_MODELS.md) |
| **Textures & PBR** | Material Maker `.ptex` or Python `build_*.py` in `src/` → `.png`/`.webp`/`.svg` + `.tres` | [`docs/assets/TEXTURES_AND_MATERIALS.md`](docs/assets/TEXTURES_AND_MATERIALS.md) |
| **Audio & Music** | `lostwave` synthesis (`48 kHz`, `-18..-24 LUFS`) or `ffmpeg`/`numpy` processing in `assets/audio/**/src/` | [`docs/assets/AUDIO.md`](docs/assets/AUDIO.md) |
| **Tutorials** | Capture `.ogv` video clips + `.webp` posters + `TutorialPageData` text budgets | [`docs/TUTORIAL_PIPELINE.md`](docs/TUTORIAL_PIPELINE.md) |
| **Visual Style** | Semi-stylized Industrial / Comic-Ink PBR (`preset_00_original`, bright interactive luggage vs muted hangar) | [`docs/STYLE.md`](docs/STYLE.md) |

### Running Tests & Visual Checks

Automated verification scripts and test scenes live in `_DevTest/` (e.g., `test_*.gd`, `verify_*.gd`) and output visual screenshots to `_DevTest/screenshots/` (ignored by Godot via `.gdignore`):

```powershell
# Run headless verification or scene test in Godot 4.8
E:\Godot\Godot_v4.8-stable_win64_console.exe --path . --headless -s res://_DevTest/verify_dossier_menu.gd
```

### Pre-Commit Checklist (`dev`)

- [ ] No original game assets inside `_DevTest/`; no production references to `res://_DevTest/`.
- [ ] All 3D models exported as `.glb`; `.py` and `.blend` sources stored inside `src/` with `.gdignore`.
- [ ] Parameters and node hierarchies configured in `.tscn` / `.tres` (no unnecessary procedural `.gd` setup).
- [ ] Static typing, `##` docstrings, `%UniqueName`, and signals verified on all new/edited scripts.
- [ ] Commit and push exclusively to **`dev`** (never to `main`).
