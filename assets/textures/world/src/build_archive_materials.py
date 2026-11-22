"""Author the archive lift system Material Maker graphs and export their PBR maps.

Materials generated:
  1. archive_hatch_steel: Dark rolled steel with scuffs and grime for the modeled tread plate.
  2. archive_hazard_stripes: 45-degree yellow/black hazard chevron stripes, chipped paint.
  3. archive_crane_paint: Heavy industrial safety yellow enamel, edge chipping, grease stains.
  4. archive_crane_cable: Braided steel wire rope, twisted strands, cable lubricant.
  5. red_button_housing: Dark gray cast metal / powder-coat housing, edge wear.
  6. red_button_cap: Red molded plastic with fine stipple and hand wear.
  7. red_button_lamp: Neutral prismatic indicator lens, lit by the game's status light.
  8. archive_machined_steel: Smooth bare steel for pins, rails and fasteners.
  9. archive_crane_enamel: Satin ochre coating for the crane structure.
  10. archive_crane_cast_iron: Fine graphite gray casting for the hoist housings.

Run:
  python build_archive_materials.py [material names]
"""

import argparse
import json
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

HERE = os.path.dirname(os.path.abspath(__file__))
TEXTURES_DIR = os.path.abspath(os.path.join(HERE, ".."))
RESOURCES_DIR = os.path.abspath(os.path.join(HERE, "..", "..", "..", "..", "resources", "materials", "world"))
MM_EXE = r"G:\_Programs\material_maker_1_8_windows\material_maker.exe"
SIZE = 10  # 1024x1024


class MaterialMakerGraph:
    def __init__(self, name, size=SIZE):
        self.name = name
        self.size = size
        self.nodes = []
        self.connections = []

    def build_pbr_graph(self, glsl_code, global_code="", has_emission=False):
        outputs = [
            {"rgb": "albedo", "type": "rgb"},
            {"f": "metallic", "type": "f"},
            {"f": "roughness", "type": "f"},
            {"f": "h", "type": "f"},
            {"f": "ao", "type": "f"},
        ]
        if has_emission:
            outputs.append({"rgb": "emission", "type": "rgb"})

        # Composite shader node
        comp_node = {
            "name": "comp",
            "node_position": {"x": 0.0, "y": 0.0},
            "parameters": {},
            "seed_int": 42,
            "shader_model": {
                "code": glsl_code,
                "global": global_code,
                "inputs": [],
                "instance": "",
                "name": self.name,
                "outputs": outputs,
                "parameters": [],
            },
            "type": "shader",
        }
        self.nodes.append(comp_node)

        # Normal map node
        norm_node = {
            "name": "norm",
            "node_position": {"x": 300.0, "y": 150.0},
            "parameters": {
                "buffer": 1,
                "param2": 0,
                "size": self.size,
                "strength": 1.0,
            },
            "seed_int": 0,
            "type": "normal_map2",
        }
        self.nodes.append(norm_node)

        # Material node
        mat_node = {
            "name": "Material",
            "node_position": {"x": 650.0, "y": 0.0},
            "parameters": {
                "albedo_color": {"a": 1.0, "r": 1.0, "g": 1.0, "b": 1.0, "type": "Color"},
                "ao": 1.0,
                "depth_scale": 0.5,
                "emission_energy": 2.0 if has_emission else 1.0,
                "flags_transparent": False,
                "metallic": 1.0,
                "normal": 1.0,
                "roughness": 1.0,
                "size": float(self.size),
                "sss": 1.0,
            },
            "seed_int": 0,
            "type": "material",
        }
        self.nodes.append(mat_node)

        # Connections
        # comp: albedo(0), metallic(1), roughness(2), h(3), ao(4), [emission(5)]
        self.connections.append({"from": "comp", "from_port": 0, "to": "Material", "to_port": 0})
        self.connections.append({"from": "comp", "from_port": 1, "to": "Material", "to_port": 1})
        self.connections.append({"from": "comp", "from_port": 2, "to": "Material", "to_port": 2})
        self.connections.append({"from": "comp", "from_port": 3, "to": "norm", "to_port": 0})
        self.connections.append({"from": "norm", "from_port": 0, "to": "Material", "to_port": 4})
        self.connections.append({"from": "comp", "from_port": 4, "to": "Material", "to_port": 5})
        self.connections.append({"from": "comp", "from_port": 3, "to": "Material", "to_port": 6})
        if has_emission:
            self.connections.append({"from": "comp", "from_port": 5, "to": "Material", "to_port": 3})

    def save(self):
        data = {
            "connections": self.connections,
            "label": "Graph",
            "name": self.name,
            "node_position": {"x": 0.0, "y": 0.0},
            "parameters": {},
            "type": "graph",
            "nodes": self.nodes,
        }
        path = os.path.join(HERE, self.name + ".ptex")
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=2)
        print("Wrote .ptex:", path)
        return path


# --- Shader Definitions ---

GLOBAL_FUNCS = """
float arch_hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}
float arch_noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = arch_hash(i);
    float b = arch_hash(i + vec2(1.0, 0.0));
    float c = arch_hash(i + vec2(0.0, 1.0));
    float d = arch_hash(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float arch_fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 4; i++) {
        v += a * arch_noise(p);
        p *= 2.0;
        a *= 0.5;
    }
    return v;
}
"""

SHADERS = {
    "archive_hatch_steel": """
        // The raised treads belong to the hatch mesh. Keep the steel finish flat.
        float grain = arch_noise(uv * 188.0);
        float scale = arch_fbm(uv * 11.0);
        float grit = smoothstep(0.43, 0.73, arch_fbm(uv * 6.0 + 3.14));
        vec2 streak_uv = vec2(uv.x + uv.y * 0.36, uv.y - uv.x * 0.36);
        float scuffs = smoothstep(0.62, 0.86, arch_noise(streak_uv * vec2(144.0, 9.0)));
        scuffs *= smoothstep(0.36, 0.68, arch_fbm(uv * 21.0));

        vec3 albedo = mix(vec3(0.26, 0.29, 0.30), vec3(0.38, 0.40, 0.40), scale);
        albedo = mix(albedo, vec3(0.25, 0.21, 0.17), grit * 0.55);
        albedo = mix(albedo, vec3(0.49, 0.50, 0.48), scuffs);
        float metallic = clamp(0.78 - grit * 0.34 + scuffs * 0.11, 0.0, 1.0);
        float roughness = clamp(0.49 + grit * 0.25 - scuffs * 0.19, 0.0, 1.0);
        float ao = 1.0 - grit * 0.14;
        float h = 0.5 + grain * 0.014 - scuffs * 0.021;
    """,

    "archive_machined_steel": """
        float brush = arch_noise(uv * vec2(190.0, 10.0));
        float tone = arch_fbm(uv * 9.0);
        float oxide = smoothstep(0.48, 0.77, arch_fbm(uv * 24.0 + 12.6));
        vec3 base = mix(vec3(0.37, 0.40, 0.41), vec3(0.52, 0.55, 0.56), tone);
        vec3 albedo = mix(base, vec3(0.29, 0.24, 0.19), oxide * 0.58);
        albedo *= 0.96 + brush * 0.08;
        float metallic = 0.88 - oxide * 0.37;
        float roughness = 0.29 + brush * 0.13 + oxide * 0.16;
        float ao = 1.0 - oxide * 0.11;
        float h = 0.5 + brush * 0.009;
    """,

    "archive_hazard_stripes": """
        // 1. 45-degree diagonal alternating stripes
        float stripe_coord = (uv.x + uv.y) * 12.0;
        float stripe_raw = sin(stripe_coord * 3.14159265);
        float stripe = smoothstep(-0.04, 0.04, stripe_raw);

        // 2. Chipped paint and scratches down to bare steel
        float chip_noise = arch_fbm(uv * 16.0);
        float chip_detail = arch_fbm(uv * 64.0);
        float chip_mask = smoothstep(0.68, 0.75, chip_noise * 0.7 + chip_detail * 0.3);

        float gouge = smoothstep(0.93, 0.99, arch_hash(floor(uv * 48.0) + vec2(uv.y * 2.0, 0.0)));
        chip_mask = clamp(chip_mask + gouge * 0.8, 0.0, 1.0);

        // 3. Dirt and wear
        float grime = arch_fbm(uv * 8.0);
        float dirt = smoothstep(0.4, 0.8, grime) * 0.4;

        // 4. Color composition
        vec3 yellow_enamel = vec3(0.92, 0.68, 0.08);
        vec3 black_enamel = vec3(0.08, 0.08, 0.09);
        vec3 steel_exposed = vec3(0.38, 0.40, 0.42);
        vec3 primer = vec3(0.25, 0.14, 0.10);

        vec3 stripe_color = mix(black_enamel, yellow_enamel, stripe);
        stripe_color *= (1.0 - dirt * 0.5);

        float primer_mask = smoothstep(0.64, 0.69, chip_noise * 0.7 + chip_detail * 0.3) * (1.0 - chip_mask);
        vec3 albedo = mix(stripe_color, primer, primer_mask * 0.9);
        albedo = mix(albedo, steel_exposed, chip_mask);

        // 5. PBR
        float metallic = mix(0.03, 0.92, chip_mask);
        float roughness = mix(0.42, 0.30, chip_mask);
        roughness = mix(roughness, 0.78, dirt + primer_mask * 0.5);

        float h = (1.0 - chip_mask) * 0.08 + (stripe * 0.015) - gouge * 0.06;
        float ao = clamp(1.0 - chip_mask * 0.2 - dirt * 0.15, 0.4, 1.0);
    """,

    "archive_crane_paint": """
        // 1. Safety yellow paint with tonal variation
        float tone = arch_fbm(uv * 3.0);
        float micro_bump = arch_noise(uv * 128.0);

        vec3 yellow_main = vec3(0.88, 0.62, 0.07);
        vec3 yellow_shadow = vec3(0.72, 0.48, 0.04);
        vec3 paint_col = mix(yellow_shadow, yellow_main, tone);

        // 2. Chipped paint revealing steel
        float edge_noise = arch_fbm(uv * 14.0);
        float chip_fine = arch_fbm(uv * 48.0);
        float chips = smoothstep(0.64, 0.72, edge_noise * 0.7 + chip_fine * 0.3);
        float primer_ring = smoothstep(0.59, 0.64, edge_noise * 0.7 + chip_fine * 0.3) * (1.0 - chips);

        // 3. Machinery grease streaks & oil drips
        float streak = smoothstep(0.65, 0.88, arch_noise(vec2(uv.x * 32.0, uv.y * 3.0)));
        float drip = smoothstep(0.7, 0.9, arch_fbm(uv * 10.0)) * streak;

        // 4. Color composition
        vec3 steel_metal = vec3(0.32, 0.34, 0.36);
        vec3 primer_col = vec3(0.22, 0.12, 0.08);
        vec3 grease_col = vec3(0.06, 0.05, 0.04);

        vec3 albedo = mix(paint_col, primer_col, primer_ring);
        albedo = mix(albedo, steel_metal, chips);
        albedo = mix(albedo, grease_col, drip * 0.75);

        // 5. PBR
        float metallic = mix(0.04, 0.90, chips);
        metallic = mix(metallic, 0.10, drip * 0.8);

        float roughness = mix(0.44, 0.28, chips);
        roughness = mix(roughness, 0.65, primer_ring);
        roughness = mix(roughness, 0.20, drip * 0.8);

        float h = (1.0 - chips) * 0.07 + micro_bump * 0.015 - drip * 0.02;
        float ao = clamp(1.0 - chips * 0.18 - drip * 0.25, 0.45, 1.0);
    """,

    "archive_crane_enamel": """
        float coat = arch_fbm(uv * 4.0);
        float grain = arch_noise(uv * 155.0);
        float fine_mark = smoothstep(0.78, 0.95, arch_noise(uv * vec2(178.0, 16.0)));
        fine_mark *= smoothstep(0.57, 0.78, arch_fbm(uv * 36.0));
        vec3 albedo = mix(vec3(0.79, 0.56, 0.15), vec3(0.86, 0.63, 0.20), coat);
        albedo *= 0.99 + grain * 0.02 - fine_mark * 0.07;
        float metallic = 0.04;
        float roughness = 0.49 + coat * 0.09 + fine_mark * 0.09;
        float h = 0.5 + grain * 0.004 - fine_mark * 0.002;
        float ao = 1.0;
    """,

    "archive_crane_cast_iron": """
        float grain = arch_noise(uv * 173.0);
        float pores = smoothstep(0.64, 0.86, arch_noise(uv * 127.0 + 5.7));
        float tone = arch_fbm(uv * 15.0);
        vec3 albedo = mix(vec3(0.22, 0.24, 0.26), vec3(0.29, 0.31, 0.33), tone);
        albedo *= 0.97 + grain * 0.06 - pores * 0.09;
        float metallic = 0.48;
        float roughness = 0.61 + tone * 0.12 + pores * 0.04;
        float h = 0.5 + grain * 0.009 - pores * 0.006;
        float ao = 1.0 - pores * 0.06;
    """,

    "archive_crane_cable": """
        // Integer repeats meet cleanly at the seam of the cylindrical unwrap.
        float strand_phase = uv.x * 6.0 + uv.y * 22.0;
        float strand = 0.5 + 0.5 * cos(strand_phase * 6.2831853);
        float groove = smoothstep(0.62, 0.98, strand);
        float fiber = 0.5 + 0.5 * cos((uv.x * 72.0 + uv.y * 176.0) * 6.2831853);
        vec3 albedo = mix(vec3(0.43, 0.45, 0.47), vec3(0.29, 0.31, 0.33), groove * 0.68);
        albedo *= 0.97 + fiber * 0.06;
        float metallic = 0.76;
        float roughness = 0.46 + groove * 0.17;
        float h = 0.5 - groove * 0.022 + fiber * 0.003;
        float ao = 1.0 - groove * 0.21;
    """,

    "red_button_housing": """
        // 1. Cast metal / powder-coat stipple
        float pebble = arch_noise(uv * 128.0) * 0.6 + arch_noise(uv * 256.0) * 0.4;
        float macro_var = arch_fbm(uv * 6.0);

        // Edge wear
        vec2 edge_dist = min(uv, 1.0 - uv);
        float min_edge = min(edge_dist.x, edge_dist.y);
        float edge_burnish = smoothstep(0.05, 0.01, min_edge) * (0.7 + 0.3 * arch_noise(uv * 64.0));

        // Color
        vec3 dark_housing = vec3(0.14, 0.15, 0.17);
        vec3 worn_edge = vec3(0.48, 0.50, 0.53);
        vec3 dust_dirt = vec3(0.18, 0.17, 0.15);

        vec3 albedo = mix(dark_housing, worn_edge, edge_burnish);
        albedo = mix(albedo, dust_dirt, macro_var * 0.15);

        // PBR
        float metallic = mix(0.20, 0.88, edge_burnish);
        float roughness = mix(0.65, 0.32, edge_burnish);
        roughness += (pebble - 0.5) * 0.1;

        float h = pebble * 0.04 + (1.0 - edge_burnish * 0.5) * 0.02;
        float ao = clamp(1.0 - edge_burnish * 0.15, 0.5, 1.0);
    """,

    "red_button_cap": """
        float grain = arch_noise(uv * 236.0);
        float polish = smoothstep(0.32, 0.73, arch_fbm(uv * 7.0));
        vec3 albedo = mix(vec3(0.76, 0.037, 0.026), vec3(0.93, 0.075, 0.047), polish);
        albedo *= 0.98 + grain * 0.04;
        float metallic = 0.0;
        float roughness = mix(0.43, 0.27, polish) + grain * 0.05;
        float h = 0.5 + grain * 0.012 * (1.0 - polish * 0.65);
        float ao = 1.0;
    """,

    "red_button_lamp": """
        vec2 facet_uv = vec2(uv.x + uv.y, uv.x - uv.y) * 26.0;
        vec2 cell = abs(fract(facet_uv) - 0.5) * 2.0;
        float prism = 1.0 - max(cell.x, cell.y);
        vec3 albedo = mix(vec3(0.50, 0.52, 0.50), vec3(0.78, 0.79, 0.75), prism);
        vec3 emission = vec3(0.085 + prism * 0.075);
        float metallic = 0.0;
        float roughness = 0.25 + (1.0 - prism) * 0.09;
        float h = 0.5 + prism * 0.015;
        float ao = 1.0;
    """,
}

DISPLAY_NAMES = {
    "archive_hatch_steel": "Archive Hatch Industrial Steel",
    "archive_machined_steel": "Archive Machined Steel",
    "archive_hazard_stripes": "Archive Hazard Warning Stripes",
    "archive_crane_paint": "Archive Crane Safety Yellow Paint",
    "archive_crane_enamel": "Crane Satin Ochre Enamel",
    "archive_crane_cast_iron": "Crane Graphite Cast Iron",
    "archive_crane_cable": "Archive Crane Wire Rope Cable",
    "red_button_housing": "Red Button Industrial Enclosure",
    "red_button_cap": "Red Push Button Cap",
    "red_button_lamp": "Red Button Indicator Lamp",
}


def build_graphs(names):
    ptex_files = []
    for name in names:
        has_emission = (name == "red_button_lamp")
        graph = MaterialMakerGraph(name, size=SIZE)
        graph.build_pbr_graph(SHADERS[name], global_code=GLOBAL_FUNCS, has_emission=has_emission)
        ptex_path = graph.save()
        ptex_files.append(ptex_path)
    return ptex_files


def export_textures(ptex_files):
    output = Path(TEXTURES_DIR)
    with TemporaryDirectory(prefix="archive_materials_") as temporary_dir:
        staging = Path(temporary_dir)
        for ptex in ptex_files:
            name = Path(ptex).stem
            print(f"Exporting {name} with Material Maker...", flush=True)
            command = [
                MM_EXE,
                "--log-file", str(staging / "material_maker.log"),
                "--export-material", "--target", "Godot",
                "-o", str(staging), ptex,
            ]
            subprocess.run(command, cwd=Path(MM_EXE).parent, check=True)
            maps = ["albedo", "orm", "normal"]
            if name == "red_button_lamp":
                maps.append("emission")
            for channel in maps:
                baked = staging / f"{name}_{channel}.png"
                if not baked.is_file() or baked.stat().st_size == 0:
                    raise RuntimeError(f"Material Maker did not create {baked.name}")
        for baked in staging.glob("*.png"):
            if not baked.name.endswith("_heightmap.png"):
                (output / baked.name).write_bytes(baked.read_bytes())


def create_godot_materials(names):
    os.makedirs(RESOURCES_DIR, exist_ok=True)
    print("\n--- Creating Godot 4 StandardMaterial3D (.tres) resources ---")
    created = []

    for name in names:
        disp_name = DISPLAY_NAMES.get(name, name)
        tres_path = os.path.join(RESOURCES_DIR, f"{name}.tres")
        has_emission = (name == "red_button_lamp")

        lines = [
            '[gd_resource type="StandardMaterial3D" format=3]',
            "",
            f'[ext_resource type="Texture2D" path="res://assets/textures/world/{name}_albedo.png" id="1_albedo"]',
            f'[ext_resource type="Texture2D" path="res://assets/textures/world/{name}_orm.png" id="2_orm"]',
            f'[ext_resource type="Texture2D" path="res://assets/textures/world/{name}_normal.png" id="3_normal"]',
        ]

        if has_emission:
            lines.append(f'[ext_resource type="Texture2D" path="res://assets/textures/world/{name}_emission.png" id="4_emission"]')

        lines.extend([
            "",
            "[resource]",
            f'resource_name = "{disp_name}"',
            'albedo_texture = ExtResource("1_albedo")',
            "metallic = 1.0",
            'metallic_texture = ExtResource("2_orm")',
            "metallic_texture_channel = 2",
            'roughness_texture = ExtResource("2_orm")',
            "roughness_texture_channel = 1",
            "normal_enabled = true",
            'normal_texture = ExtResource("3_normal")',
            "ao_enabled = true",
            "ao_light_affect = 0.5",
            'ao_texture = ExtResource("2_orm")',
        ])

        if has_emission:
            lines.extend([
                "emission_enabled = true",
                "emission = Color(0.0, 0.0, 0.0, 1.0)",
                "emission_energy_multiplier = 0.4",
                'emission_texture = ExtResource("4_emission")',
            ])

        lines.append("")

        with open(tres_path, "w", encoding="utf-8") as f:
            f.write("\n".join(lines))

        print("Created:", tres_path)
        created.append(tres_path)

    return created


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("materials", nargs="*", metavar="MATERIAL")
    names = parser.parse_args().materials or list(SHADERS)
    for name in names:
        if name not in SHADERS:
            parser.error(f"unknown material: {name}")
    ptex_files = build_graphs(names)
    export_textures(ptex_files)
    materials = create_godot_materials(names)
    print("\nAll done! Generated:")
    for m in materials:
        print(" -", m)


if __name__ == "__main__":
    main()
