"""Bake the inspection station finishes with Material Maker 1.8."""

from build_archive_materials import (
    DISPLAY_NAMES, GLOBAL_FUNCS, MaterialMakerGraph, create_godot_materials, export_textures,
)

FINISHES = {
    "workbench_laminate": """
        float grain = arch_fbm(uv * vec2(4.0, 85.0));
        float fibers = arch_noise(uv * vec2(21.0, 270.0));
        float scratch = smoothstep(0.73, 0.94, arch_noise(uv * vec2(13.0, 150.0)));
        vec3 albedo = mix(vec3(0.43, 0.30, 0.19), vec3(0.65, 0.49, 0.32), grain);
        albedo += scratch * vec3(0.091, 0.082, 0.061);
        float roughness = 0.52 + 0.22 * grain;
        float metallic = 0.0;
        float h = 0.5 + fibers * 0.012 - scratch * 0.012;
        float ao = 0.98;
    """,
    "workbench_coated_steel": """
        float grit = arch_noise(uv * 190.0);
        float scuff = smoothstep(0.60, 0.83, arch_fbm(uv * 21.0));
        vec3 albedo = mix(vec3(0.19, 0.23, 0.23), vec3(0.32, 0.36, 0.36), grit * 0.45);
        albedo = mix(albedo, vec3(0.42, 0.43, 0.41), scuff);
        float roughness = 0.63 - scuff * 0.16;
        float metallic = 0.12 + scuff * 0.40;
        float h = 0.5 + grit * 0.012;
        float ao = 0.98;
    """,
    "workbench_rubber": """
        vec2 cell = fract(uv * 94.0) - vec2(0.5);
        float stamp = 1.0 - smoothstep(0.23, 0.47, length(cell));
        float dust = arch_fbm(uv * 11.0);
        vec3 albedo = mix(vec3(0.15, 0.17, 0.16), vec3(0.27, 0.29, 0.26), dust);
        albedo += stamp * 0.02;
        float roughness = 0.79 + dust * 0.11;
        float metallic = 0.0;
        float h = 0.5 + stamp * 0.025;
        float ao = 0.94 + stamp * 0.06;
    """,
    "workbench_intake_polymer": """
        float grain = arch_noise(uv * 196.0);
        float rub = smoothstep(0.55, 0.83, arch_fbm(uv * 13.0));
        vec3 albedo = mix(vec3(0.24, 0.40, 0.43), vec3(0.38, 0.54, 0.55), rub + grain * 0.20);
        float roughness = 0.59 - rub * 0.09;
        float metallic = 0.0;
        float h = 0.5 + grain * 0.013 - rub * 0.02;
        float ao = 0.98;
    """,
}


def main():
    graphs = []
    for name, shader in FINISHES.items():
        graph = MaterialMakerGraph(name, size=9)
        graph.build_pbr_graph(shader, global_code=GLOBAL_FUNCS)
        graphs.append(graph.save())
        DISPLAY_NAMES[name] = name.replace("_", " ").title()
    export_textures(graphs)
    create_godot_materials(FINISHES)


if __name__ == "__main__":
    main()
