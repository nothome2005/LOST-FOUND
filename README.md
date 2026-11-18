# LOST&FOUND — Developer Workspace (`dev`)

**English** | [Українська](README.uk.md)

> **Branch notice:** You are viewing the **`dev`** branch (full development repository).  
> For the clean, ready-to-run Godot project without dev tools and source assets, switch to the **[`main`](../../tree/main)** branch.

## Tech Stack
- **Engine:** Godot `4.8`
- **Renderer:** `Forward Plus` (`d3d12` on Windows)
- **Physics:** `Jolt Physics`
- **3D Authoring:** Blender Python (`.py`) → `.blend` → `.glb` / `.gltf`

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
