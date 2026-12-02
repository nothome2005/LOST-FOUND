<div align="center">
  <img src="lost_and_found_lf.svg" width="112" alt="LOST&amp;FOUND icon">
  <h1>LOST&amp;FOUND — Developer Workspace (<code>dev</code>)</h1>
  <p>
    <strong>First-person tactile baggage inspection &amp; modular factory automation simulator</strong><br>
    Built with <strong>Godot 4.8</strong> · <strong>Forward Plus</strong> · <strong>Jolt Physics</strong>
  </p>
  <p>
    <strong>English</strong> | <a href="README.uk.md">Українська</a>
  </p>
  <p>
    <img src="https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.8">
    <img src="https://img.shields.io/badge/Renderer-Forward%2B-orange" alt="Forward Plus">
    <img src="https://img.shields.io/badge/Physics-Jolt-blue" alt="Jolt Physics">
    <img src="https://img.shields.io/badge/Branch-dev-yellow" alt="Branch dev">
  </p>
</div>

> **Branch notice:** You are viewing **`dev`** — the full development repository (Godot scenes, `_DevTest/` sandbox, Blender sources, and CI).  
> For the clean runtime-only Godot project, switch to **[`main`](../../tree/main)**.

---

## Overview

In **LOST&FOUND**, the player works at a retro-industrial airport baggage terminal receiving massive cargo deliveries from the **An-225 Mriya**:
- **Tactile Inspection:** Haul suitcases to the workbench, crack 3-digit combination locks (via baggage tags, scribbled math hints, or **UV lamp** invisible ink), pick padlocks with a **lockpick** reaction skill check, snip security zip-ties, and unzip compartments.
- **Security Directives:** Cross-check items against active Security Service circulars and route them into the proper pneumatic chute or archive lift.
- **Modular Automation:** Upgrade the hangar via the terminal shop with autonomous **Luggage Turtles**, a **Ground Vacuum Hopper**, **Sorting Conveyor** + **Scanner** + **Pneumatic Flipper**, and workbench auto-openers.
- **Collectibles & Secrets:** Discover rare lost items and hidden Easter eggs for the display shelf.

---

## Tech Stack

| Component | Technology |
| :--- | :--- |
| **Engine** | Godot `4.8` |
| **Renderer** | `Forward Plus` (`d3d12` on Windows) |
| **Physics** | `Jolt Physics` |
| **3D Pipeline** | Blender Python (`.py`) → `.blend` → `.glb` |
| **Materials** | Material Maker (`.ptex` → PBR textures / `.tres`) |

---

## Repository & Branching Workflow

- **`dev`** — primary development branch containing the entire project: Godot scenes/scripts, `_DevTest/` sandbox, Blender/Material Maker sources, `AGENTS.md`, and CI workflows. All commits and PRs target `dev`.
- **`main`** — clean, ready-to-run Godot branch automatically synced from `dev` by [`.github/workflows/sync-dev-to-main.yml`](.github/workflows/sync-dev-to-main.yml). Direct commits to `main` are forbidden.
  - On every push to `dev`, GitHub Actions strips `_DevTest/`, `.github/`, `docs/`, `AGENTS.md`, `assets/**/src/`, and `*.blend*` / `*.py` files, and swaps `README.md` / `README.uk.md` with [`.github/README.main.md`](.github/README.main.md) / [`.github/README.main.uk.md`](.github/README.main.uk.md).

---

## Project Structure

```text
res://
├── project.godot              # Godot 4.8 project configuration
├── lost_and_found_lf.svg      # Game icon (vector) & boot splash
├── icon.ico                   # Multi-size Windows executable icon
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

---

## Key Development Rules

1. **Read [`AGENTS.md`](AGENTS.md) before making changes.**
2. **Godot-first (minimal `.gd`):** prefer built-in nodes, `.tscn` composition, `.tres` `Resource` configs, `InputMap`, signals, and `AnimationPlayer` / `AnimationTree` over writing GDScript.
3. **Strict `_DevTest/` isolation:** never create original game assets or duplicate scenes inside `_DevTest/`. Test scenes must reference real `res://` assets and scenes directly.
4. **3D pipeline:** author via Blender `.py` → save `.blend` in `assets/3d/.../src/` → export `.glb` for Godot.
5. **Separate READMEs:** keep developer docs in `README.md` / `README.uk.md`, and player-facing store pages in [`.github/README.main.md`](.github/README.main.md) / [`.github/README.main.uk.md`](.github/README.main.uk.md).
