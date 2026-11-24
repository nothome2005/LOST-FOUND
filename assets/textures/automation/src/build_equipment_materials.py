"""Bake the sorting equipment's procedural surfaces in Material Maker 1.8."""

from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "world" / "src"))
from build_archive_materials import GLOBAL_FUNCS, MaterialMakerGraph

SURFACES = {
    "equipment_enamel": ((0.29, 0.38, 0.33), 0.20, 0.48, 90.0, 0.28),
    "equipment_ochre": ((0.71, 0.44, 0.13), 0.18, 0.43, 105.0, 0.24),
    "equipment_steel": ((0.41, 0.43, 0.42), 0.88, 0.32, 150.0, 0.10),
    "equipment_rubber": ((0.10, 0.12, 0.11), 0.01, 0.79, 115.0, 0.35),
    "equipment_bakelite": ((0.30, 0.19, 0.14), 0.03, 0.40, 132.0, 0.18),
    "equipment_ceramic": ((0.72, 0.69, 0.58), 0.01, 0.27, 105.0, 0.12),
}


def bake(executable):
    for name, (color, metal, rough, frequency, wear) in SURFACES.items():
        rgb = ", ".join(map(str, color))
        shader = f"""
float grain = arch_noise(fract($uv) * {frequency});
float stain = arch_fbm(fract($uv) * 8.0);
float line = arch_noise(fract($uv) * vec2(75.0, 4.0));
float scuff = smoothstep(0.69, 0.87, line * grain + stain * 0.30);
vec3 albedo = mix(vec3({rgb}) * (0.84 + 0.21 * stain + 0.08 * grain),
                   vec3(0.38, 0.36, 0.31), scuff * {wear});
float metallic = {metal};
float roughness = clamp({rough} + 0.17 * (grain - 0.5), 0.08, 0.95);
float h = grain * 0.19 + stain * 0.05 - scuff * 0.08;
float ao = 0.94 + 0.05 * grain;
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
