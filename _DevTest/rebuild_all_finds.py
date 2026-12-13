"""Build luggage finds and sync Godot bounds. Optionally pass -- item_id ... to Blender."""

import json
from pathlib import Path
import re
import runpy
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
FINDS_DIR = ROOT / "assets" / "3d" / "finds"
TRES_DIR = ROOT / "resources" / "finds"

# Aliases in resources/finds/*.tres that reuse another find's GLB
ALIASES = {
    "prototype_compass": "compass",
    "sealed_dispatch": "pocket_notebook",
}

UPRIGHT_HEIGHT_CAPS = {
    "moon_lamp": 0.096,
    "terminal_souvenir": 0.096,
    "companion_cube": 0.098,
    "ceramic_cat": 0.086,
    "toy_duck": 0.094,
    "toy_train": 0.094,
    "pocket_ball": 0.090,
    "pip_wrist": 0.084,
}


def compute_godot_bounds_and_tris():
    """Compute exact Godot-space (X, Z, -Y) AABB and triangle count of current Blender scene."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_v = [float("inf"), float("inf"), float("inf")]
    max_v = [float("-inf"), float("-inf"), float("-inf")]
    total_tris = 0

    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        eval_obj = obj.evaluated_get(depsgraph)
        me = eval_obj.to_mesh()
        me.calc_loop_triangles()
        total_tris += len(me.loop_triangles)
        mw = obj.matrix_world
        for v in me.vertices:
            w = mw @ v.co
            gx, gy, gz = w.x, w.z, -w.y
            if gx < min_v[0]: min_v[0] = gx
            if gy < min_v[1]: min_v[1] = gy
            if gz < min_v[2]: min_v[2] = gz
            if gx > max_v[0]: max_v[0] = gx
            if gy > max_v[1]: max_v[1] = gy
            if gz > max_v[2]: max_v[2] = gz
        eval_obj.to_mesh_clear()

    size = [round(max_v[i] - min_v[i], 4) for i in range(3)]
    center = [round((min_v[i] + max_v[i]) * 0.5, 4) for i in range(3)]
    return size, center, total_tris


def update_tres(tres_path, size, center):
    text = tres_path.read_text(encoding="utf-8")
    size_str = f"collision_size = Vector3({size[0]}, {size[1]}, {size[2]})"
    center_str = f"collision_center = Vector3({center[0]}, {center[1]}, {center[2]})"
    new_text, n1 = re.subn(r"collision_size\s*=\s*Vector3\([^)]+\)", size_str, text)
    new_text, n2 = re.subn(r"collision_center\s*=\s*Vector3\([^)]+\)", center_str, new_text)
    if n1 == 0 or n2 == 0:
        raise RuntimeError(f"Failed to update collision fields in {tres_path}")
    tres_path.write_text(new_text, encoding="utf-8")


def main():
    find_dirs = sorted(p for p in FINDS_DIR.iterdir() if p.is_dir())
    selected = set(sys.argv[sys.argv.index("--") + 1:]) if "--" in sys.argv else set()
    if selected:
        unknown = selected.difference(p.name for p in find_dirs)
        if unknown:
            raise ValueError(f"Unknown finds: {sorted(unknown)}")
        find_dirs = [p for p in find_dirs if p.name in selected]
    report = {}
    warnings = []

    for fdir in find_dirs:
        name = fdir.name
        src_dir = fdir / "src"
        py_script = src_dir / f"{name}.py"
        if not py_script.exists():
            raise FileNotFoundError(f"Missing build script: {py_script}")

        # Ensure .gdignore exists
        gdignore = src_dir / ".gdignore"
        if not gdignore.exists():
            gdignore.write_text("", encoding="utf-8")

        runpy.run_path(str(py_script), run_name="__main__")
        size, center, tris = compute_godot_bounds_and_tris()
        glb_path = fdir / f"{name}.glb"
        if not glb_path.exists():
            raise RuntimeError(f"Missing exported GLB: {glb_path}")

        report[name] = {
            "size": size,
            "center": center,
            "tris": tris,
            "glb_bytes": glb_path.stat().st_size,
        }
        print(f"[OK] {name:20s} | tris={tris:5d} | size=({size[0]:.4f}, {size[1]:.4f}, {size[2]:.4f}) | center=({center[0]:.4f}, {center[1]:.4f}, {center[2]:.4f})")

        if tris <= 0 or tris > 6500:
            warnings.append(f"{name}: triangle count {tris} outside (0, 6500]")
        cap = UPRIGHT_HEIGHT_CAPS.get(name)
        if cap is not None and size[1] > cap:
            warnings.append(f"{name}: upright height {size[1]:.4f}m exceeds cap {cap:.4f}m")

        tres_path = TRES_DIR / f"{name}.tres"
        if tres_path.exists():
            update_tres(tres_path, size, center)

    for alias_name, target_name in ALIASES.items():
        if target_name in report:
            tres_path = TRES_DIR / f"{alias_name}.tres"
            if tres_path.exists():
                update_tres(tres_path, report[target_name]["size"], report[target_name]["center"])
                print(f"[ALIAS] {alias_name:18s} -> {target_name}")

    filename = "finds_selected_report.json" if selected else "finds_build_report.json"
    out_json = ROOT / "_DevTest" / "screenshots" / filename
    out_json.parent.mkdir(parents=True, exist_ok=True)
    out_json.write_text(json.dumps(report, indent=2), encoding="utf-8")

    print(f"\nBuilt {len(report)} find models successfully.")
    if warnings:
        print("WARNINGS:")
        for w in warnings:
            print("  -", w)


if __name__ == "__main__":
    main()
