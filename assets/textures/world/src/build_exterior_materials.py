"""Author exterior concrete wall, timber bench, safety yellow, galvanized bin,
painted cylinder, aged brass, and traffic cone PBR maps via Material Maker 1.8.

Run:
  python build_exterior_materials.py
"""

from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))

from build_archive_materials import (
    GLOBAL_FUNCS,
    MaterialMakerGraph,
    export_textures,
)

SHADERS = {
    "hangar_exterior_wall": """
        // Warm painted concrete/stucco plaster with subtle aggregate, trowel patches and damp mottling.
        float macro = arch_fbm(uv * 2.5 + 1.7);
        float mid = arch_fbm(uv * 9.0 + 4.3);
        float grit = arch_noise(uv * 135.0);
        float fine_sand = arch_noise(uv * 320.0);
        float pores = smoothstep(0.72, 0.90, arch_noise(uv * 92.0 + 11.2));
        float hairline = smoothstep(0.78, 0.94, arch_fbm(vec2(uv.x * 16.0, uv.y * 5.0 + arch_noise(uv * 8.0))));

        vec3 base = mix(vec3(0.73, 0.71, 0.65), vec3(0.84, 0.82, 0.77), macro * 0.65 + mid * 0.35);
        base *= 0.96 + grit * 0.05 + (fine_sand - 0.5) * 0.03;
        base = mix(base, vec3(0.58, 0.56, 0.50), pores * 0.25);
        base = mix(base, vec3(0.62, 0.59, 0.52), hairline * 0.14);

        vec3 albedo = base;
        float metallic = 0.0;
        float roughness = clamp(0.82 + (1.0 - macro) * 0.08 + pores * 0.07 + grit * 0.04, 0.72, 0.96);
        float h = 0.5 + grit * 0.018 + fine_sand * 0.008 - pores * 0.032 - hairline * 0.015;
        float ao = clamp(1.0 - pores * 0.16 - hairline * 0.08, 0.7, 1.0);
    """,

    "bench_wood": """
        // Rich weathered industrial oak timber planks running along U (x) with grain, knots and fiber relief.
        float warp = arch_fbm(vec2(uv.x * 3.0, uv.y * 12.0)) * 0.12;
        float rings = sin((uv.y * 28.0 + warp * 18.0 + arch_fbm(uv * vec2(2.0, 18.0)) * 4.5) * 3.14159265);
        float grain = 0.5 + 0.5 * rings;
        float fibers = arch_noise(vec2(uv.x * 26.0, uv.y * 280.0));
        float weather = arch_fbm(vec2(uv.x * 2.5, uv.y * 8.0) + 5.1);
        float pore = smoothstep(0.70, 0.92, arch_noise(vec2(uv.x * 48.0, uv.y * 320.0)));
        float check_crack = smoothstep(0.84, 0.96, arch_noise(vec2(uv.x * 9.0, uv.y * 95.0)));

        vec3 oak_dark = vec3(0.37, 0.23, 0.13);
        vec3 oak_mid = vec3(0.56, 0.37, 0.22);
        vec3 oak_sun = vec3(0.68, 0.49, 0.31);

        vec3 albedo = mix(oak_dark, oak_mid, grain * 0.75 + fibers * 0.25);
        albedo = mix(albedo, oak_sun, smoothstep(0.45, 0.78, weather) * 0.45);
        albedo = mix(albedo, vec3(0.22, 0.14, 0.08), pore * 0.42 + check_crack * 0.55);

        float metallic = 0.0;
        float roughness = clamp(0.66 + (1.0 - grain) * 0.12 + weather * 0.12 + check_crack * 0.14, 0.50, 0.94);
        float h = 0.5 + grain * 0.018 + fibers * 0.012 - pore * 0.028 - check_crack * 0.045;
        float ao = clamp(1.0 - pore * 0.18 - check_crack * 0.35, 0.45, 1.0);
    """,

    "safety_yellow_steel": """
        // Muted weathered safety yellow industrial enamel with scuffs, dust and chipped steel flecks.
        float tone = arch_fbm(uv * 5.0 + 2.3);
        float grit = arch_noise(uv * 165.0);
        float scuff_n = smoothstep(0.64, 0.86, arch_noise(vec2(uv.x * 14.0 + uv.y * 6.0, uv.y * 64.0)));
        float chip_field = arch_fbm(uv * 18.0 + 7.9) * 0.7 + arch_fbm(uv * 56.0) * 0.3;
        float chips = smoothstep(0.68, 0.75, chip_field);
        float grime = smoothstep(0.45, 0.80, arch_fbm(uv * 7.0 + 13.1));

        vec3 yellow_base = mix(vec3(0.70, 0.51, 0.13), vec3(0.82, 0.62, 0.19), tone);
        vec3 dust_col = vec3(0.48, 0.42, 0.28);
        vec3 bare_steel = vec3(0.36, 0.38, 0.40);

        vec3 albedo = mix(yellow_base, dust_col, grime * 0.28);
        albedo = mix(albedo, vec3(0.86, 0.72, 0.36), scuff_n * 0.22);
        albedo = mix(albedo, bare_steel, chips);
        albedo *= 0.97 + grit * 0.05;

        float metallic = mix(0.05, 0.82, chips);
        float roughness = clamp(mix(0.50 + tone * 0.12 + grime * 0.14, 0.32, chips), 0.28, 0.86);
        float h = 0.5 + grit * 0.008 - chips * 0.032 - scuff_n * 0.006;
        float ao = clamp(1.0 - chips * 0.22 - grime * 0.10, 0.55, 1.0);
    """,

    "trash_bin_galvanized": """
        // Sage-green-grey painted/galvanized outdoor metal bin with zinc spangle, scratches and wear.
        float spangle = arch_noise(uv * 48.0) * 0.6 + arch_noise(uv * 96.0) * 0.4;
        float mottle = arch_fbm(uv * 6.0 + 3.4);
        float fine = arch_noise(uv * 180.0);
        float scratches = smoothstep(0.72, 0.91, arch_noise(vec2(uv.x * 84.0, uv.y * 12.0 + arch_fbm(uv * 10.0))));
        float rust_speck = smoothstep(0.72, 0.84, arch_fbm(uv * 22.0 + 8.7));

        vec3 sage_dark = vec3(0.34, 0.40, 0.34);
        vec3 sage_light = vec3(0.47, 0.54, 0.46);
        vec3 galv_shine = vec3(0.60, 0.65, 0.60);
        vec3 rust_col = vec3(0.36, 0.25, 0.16);

        vec3 albedo = mix(sage_dark, sage_light, mottle * 0.6 + spangle * 0.4);
        albedo = mix(albedo, galv_shine, scratches * 0.45);
        albedo = mix(albedo, rust_col, rust_speck * 0.55);
        albedo *= 0.96 + fine * 0.07;

        float metallic = clamp(0.40 + scratches * 0.35 - rust_speck * 0.28, 0.10, 0.85);
        float roughness = clamp(0.46 + (1.0 - spangle) * 0.16 + rust_speck * 0.28 - scratches * 0.14, 0.28, 0.86);
        float h = 0.5 + fine * 0.010 + rust_speck * 0.016 - scratches * 0.018;
        float ao = clamp(1.0 - rust_speck * 0.18 - scratches * 0.08, 0.6, 1.0);
    """,

    "gas_cylinder_paint": """
        // Neutral grayscale painted tank steel (tinted red or grey in ShaderMaterial) with powder-coat grain & scuffs.
        float coat = arch_fbm(uv * 5.0 + 1.2);
        float pebble = arch_noise(uv * 180.0);
        float scuffs = smoothstep(0.66, 0.86, arch_noise(vec2(uv.x * 16.0, uv.y * 74.0 + arch_fbm(uv * 12.0))));
        float chip = smoothstep(0.74, 0.84, arch_fbm(uv * 28.0 + 9.4));

        vec3 base = mix(vec3(0.76), vec3(0.95), coat);
        base *= 0.97 + pebble * 0.06;
        base = mix(base, vec3(0.98), scuffs * 0.22);
        base = mix(base, vec3(0.46), chip * 0.72);

        vec3 albedo = base;
        float metallic = mix(0.14, 0.82, chip);
        float roughness = clamp(mix(0.42 + coat * 0.12 - scuffs * 0.08, 0.30, chip), 0.25, 0.75);
        float h = 0.5 + pebble * 0.010 - chip * 0.025 - scuffs * 0.008;
        float ao = clamp(1.0 - chip * 0.20, 0.65, 1.0);
    """,

    "brass_aged": """
        // Machined brass with subtle tarnish, brushed lathe rings and darkened pockets.
        float brush = arch_noise(vec2(uv.x * 16.0, uv.y * 220.0));
        float tarnish = smoothstep(0.42, 0.76, arch_fbm(uv * 11.0 + 4.4));
        vec3 bright_brass = vec3(0.80, 0.63, 0.26);
        vec3 aged_brass = vec3(0.53, 0.40, 0.16);

        vec3 albedo = mix(bright_brass, aged_brass, tarnish * 0.65);
        albedo *= 0.96 + brush * 0.08;
        float metallic = 0.88 - tarnish * 0.18;
        float roughness = clamp(0.28 + brush * 0.10 + tarnish * 0.20, 0.22, 0.64);
        float h = 0.5 + brush * 0.009;
        float ao = clamp(1.0 - tarnish * 0.15, 0.65, 1.0);
    """,

    "traffic_cone_pvc": """
        // Sun-weathered safety orange PVC with scuff marks and dusty grain.
        float tone = arch_fbm(uv * 4.5 + 3.1);
        float grain = arch_noise(uv * 160.0);
        float scuff = smoothstep(0.65, 0.88, arch_noise(vec2(uv.x * 22.0, uv.y * 86.0)));
        vec3 orange_base = mix(vec3(0.75, 0.24, 0.10), vec3(0.88, 0.32, 0.14), tone);
        vec3 albedo = mix(orange_base, vec3(0.55, 0.38, 0.28), scuff * 0.35);
        albedo *= 0.96 + grain * 0.06;
        float metallic = 0.02;
        float roughness = clamp(0.58 + tone * 0.14 + scuff * 0.18, 0.45, 0.90);
        float h = 0.5 + grain * 0.009 - scuff * 0.012;
        float ao = clamp(1.0 - scuff * 0.12, 0.7, 1.0);
    """,
}


def main():
    graphs = []
    for name, shader in SHADERS.items():
        size = 9 if name in ("brass_aged", "traffic_cone_pvc") else 10
        graph = MaterialMakerGraph(name, size=size)
        graph.build_pbr_graph(shader, global_code=GLOBAL_FUNCS)
        graphs.append(graph.save())
    export_textures(graphs)
    print("Exterior Material Maker textures exported successfully.")


if __name__ == "__main__":
    main()
