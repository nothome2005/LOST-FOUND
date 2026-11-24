"""Bake the sorting equipment's procedural surfaces in Material Maker 1.8."""

from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "world" / "src"))
from build_archive_materials import GLOBAL_FUNCS, MaterialMakerGraph

SURFACES = {
    "equipment_enamel": ((0.26, 0.34, 0.38), 0.03, 0.43, 148.0, 0.12),
    "equipment_ochre": ((0.86, 0.59, 0.12), 0.03, 0.41, 150.0, 0.10),
    "equipment_steel": ((0.54, 0.57, 0.59), 0.93, 0.38, 170.0, 0.07),
    "equipment_rubber": ((0.085, 0.093, 0.098), 0.01, 0.80, 142.0, 0.13),
    "equipment_bakelite": ((0.30, 0.19, 0.14), 0.03, 0.40, 132.0, 0.18),
    "equipment_ceramic": ((0.72, 0.69, 0.58), 0.01, 0.27, 105.0, 0.12),
}


def bake(executable):
    for name, (color, metal, rough, frequency, wear) in SURFACES.items():
        rgb = ", ".join(map(str, color))
        shader = f"""
float grain = arch_noise(fract($uv) * {frequency});
float stain = arch_fbm(fract($uv) * 8.0);
float brush = arch_noise(fract($uv) * vec2(210.0, 6.0));
float scuff = smoothstep(0.58, 0.77, brush * grain + stain * 0.30);
vec3 albedo = mix(vec3({rgb}) * (0.94 + 0.08 * stain + 0.025 * grain),
                   vec3(0.36, 0.37, 0.37), scuff * {wear});
float metallic = {metal};
float roughness = clamp({rough} + 0.05 * (grain - 0.5) + 0.06 * scuff, 0.08, 0.95);
float h = grain * 0.006 + brush * 0.002 - scuff * 0.002;
float ao = 0.985 + 0.015 * grain;
"""
        graph = MaterialMakerGraph(name, size=9)
        graph.build_pbr_graph(shader, global_code=GLOBAL_FUNCS)
        graph_path = graph.save()
        if Path(graph_path).parent != HERE:
            raise RuntimeError("Graph output directory was not configured")
        with TemporaryDirectory(prefix="lf_equipment_mm_") as temporary:
            staging = Path(temporary)
            subprocess.run([
                executable, "--log-file", str(staging / "material_maker.log"),
                "--export-material", "--target", "Godot", "--size", "512", "-o", str(staging), graph_path,
            ], cwd=Path(executable).parent, check=True)
            for channel in ("albedo", "normal", "orm"):
                image = staging / f"{name}_{channel}.png"
                (HERE.parent / image.name).write_bytes(image.read_bytes())


if __name__ == "__main__":
    import build_archive_materials

    build_archive_materials.HERE = str(HERE)
    bake(sys.argv[1] if len(sys.argv) > 1 else build_archive_materials.MM_EXE)
