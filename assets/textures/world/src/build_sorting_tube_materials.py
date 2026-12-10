"""Bake industrial PBR materials and backlit nameplate textures for the pneumatic sorting tubes."""

import math
import os
from pathlib import Path
import random
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from build_archive_materials import (
    DISPLAY_NAMES, GLOBAL_FUNCS, MaterialMakerGraph,
    RESOURCES_DIR, TEXTURES_DIR, create_godot_materials, export_textures,
)

SHADERS = {
    "sorting_tube_housing": """
        // Heavy cast gunmetal enclosure with powder-coat stipple, brushed flats, and edge scuffs.
        float stipple = arch_noise(uv * 210.0) * 0.65 + arch_noise(uv * 420.0) * 0.35;
        float macro = arch_fbm(uv * 7.5);
        float brush = arch_noise(uv * vec2(18.0, 220.0));
        float grime = smoothstep(0.52, 0.82, arch_fbm(uv * 11.0 + 4.7));
        float scuff = smoothstep(0.68, 0.90, arch_noise(uv * vec2(95.0, 14.0)))
                    * smoothstep(0.45, 0.78, arch_fbm(uv * 16.0));

        vec3 base_metal = mix(vec3(0.18, 0.20, 0.21), vec3(0.26, 0.28, 0.29), macro * 0.7 + brush * 0.3);
        vec3 dust = vec3(0.15, 0.14, 0.12);
        vec3 bright_scuff = vec3(0.44, 0.46, 0.47);

        vec3 albedo = mix(base_metal, dust, grime * 0.32);
        albedo = mix(albedo, bright_scuff, scuff * 0.65);
        albedo *= 0.96 + stipple * 0.08;

        float metallic = clamp(0.32 + scuff * 0.48 - grime * 0.14, 0.0, 1.0);
        float roughness = clamp(0.54 + stipple * 0.08 + grime * 0.16 - scuff * 0.22, 0.18, 0.95);
        float h = 0.5 + stipple * 0.024 + brush * 0.008 - scuff * 0.015;
        float ao = clamp(1.0 - grime * 0.16, 0.5, 1.0);
    """,

    "sorting_tube_blades": """
        // Precision-machined parkerized/titanium steel iris diaphragm blades with fine directional grain.
        float grain = arch_noise(uv * vec2(260.0, 16.0));
        float cross_grain = arch_noise(uv * vec2(24.0, 190.0));
        float tone = arch_fbm(uv * 9.0 + 2.3);
        float wear_arc = smoothstep(0.54, 0.84, arch_fbm(uv * 15.0 + 7.1));

        vec3 steel_dark = vec3(0.24, 0.26, 0.28);
        vec3 steel_mid = vec3(0.36, 0.39, 0.41);
        vec3 polished = vec3(0.50, 0.53, 0.55);

        vec3 albedo = mix(steel_dark, steel_mid, tone * 0.7 + grain * 0.3);
        albedo = mix(albedo, polished, wear_arc * 0.48);
        albedo *= 0.97 + cross_grain * 0.05;

        float metallic = clamp(0.84 + wear_arc * 0.10, 0.0, 1.0);
        float roughness = clamp(0.38 + grain * 0.08 - wear_arc * 0.12, 0.18, 0.75);
        float h = 0.5 + grain * 0.012 + cross_grain * 0.005;
        float ao = 1.0 - (1.0 - tone) * 0.08;
    """,

    "sorting_tube_collar": """
        // Dark matte anodized aluminum / elastomer liner for bore walls and vent recesses.
        float grain = arch_noise(uv * 240.0);
        float rub = smoothstep(0.50, 0.82, arch_fbm(uv * 12.0));

        vec3 albedo = mix(vec3(0.09, 0.10, 0.11), vec3(0.15, 0.17, 0.18), rub * 0.65 + grain * 0.2);
        float metallic = 0.30 + rub * 0.18;
        float roughness = 0.64 - rub * 0.14 + grain * 0.06;
        float h = 0.5 + grain * 0.014;
        float ao = 0.95;
    """,

    "sorting_tube_enamel_green": """
        // Semi-gloss industrial safety green enamel for lower chute manifold collar.
        float grit = arch_noise(uv * 180.0);
        float wear = smoothstep(0.62, 0.88, arch_fbm(uv * 14.0 + 1.8));
        vec3 paint = mix(vec3(0.11, 0.42, 0.22), vec3(0.16, 0.54, 0.29), arch_fbm(uv * 6.0));
        vec3 albedo = mix(paint, vec3(0.32, 0.35, 0.34), wear * 0.55);
        albedo *= 0.96 + grit * 0.06;
        float metallic = mix(0.08, 0.65, wear);
        float roughness = mix(0.42, 0.58, grit) - wear * 0.10;
        float h = 0.5 + grit * 0.010 - wear * 0.015;
        float ao = 0.96;
    """,

    "sorting_tube_enamel_red": """
        // Semi-gloss industrial safety red enamel for lower chute manifold collar.
        float grit = arch_noise(uv * 180.0);
        float wear = smoothstep(0.62, 0.88, arch_fbm(uv * 14.0 + 5.2));
        vec3 paint = mix(vec3(0.52, 0.11, 0.09), vec3(0.66, 0.15, 0.12), arch_fbm(uv * 6.0));
        vec3 albedo = mix(paint, vec3(0.32, 0.35, 0.34), wear * 0.55);
        albedo *= 0.96 + grit * 0.06;
        float metallic = mix(0.08, 0.65, wear);
        float roughness = mix(0.42, 0.58, grit) - wear * 0.10;
        float h = 0.5 + grit * 0.010 - wear * 0.015;
        float ao = 0.96;
    """,
}


def _load_font(size: int) -> ImageFont.FreeTypeFont:
    candidates = [
        r"C:\Windows\Fonts\segoeuib.ttf",
        r"C:\Windows\Fonts\arialbd.ttf",
        r"C:\Windows\Fonts\ARIALNB.TTF",
    ]
    for path in candidates:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def _generate_nameplate(name: str, label_text: str, symbol_kind: str, fg_rgb: tuple[int, int, int]) -> None:
    """Generate crisp 1024x256 backlit engraved nameplate PBR maps + Godot .tres."""
    w, h = 1024, 256
    ss = 2  # 2x supersampling for crisp icons & typography
    sw, sh = w * ss, h * ss

    rng = random.Random(42 if symbol_kind == "check" else 99)

    # Base brushed dark slate plate
    albedo = Image.new("RGB", (w, h), (24, 27, 29))
    px = albedo.load()
    for y in range(h):
        row_var = rng.randint(-3, 3)
        for x in range(w):
            grain = rng.randint(-4, 4)
            # Subtle vignette toward inner bezel edge
            edge_x = min(x / 40.0, (w - 1 - x) / 40.0, 1.0)
            edge_y = min(y / 28.0, (h - 1 - y) / 28.0, 1.0)
            vig = 0.78 + 0.22 * min(edge_x, edge_y)
            r = max(10, min(255, int((25 + row_var + grain) * vig)))
            g = max(10, min(255, int((28 + row_var + grain) * vig)))
            b = max(10, min(255, int((30 + row_var + grain) * vig)))
            px[x, y] = (r, g, b)

    # Mask for glowing symbol + text at 2x resolution
    mask_hi = Image.new("L", (sw, sh), 0)
    mdraw = ImageDraw.Draw(mask_hi)

    # Thin engraved border frame
    pad = 14 * ss
    mdraw.rounded_rectangle([pad, pad, sw - pad, sh - pad], radius=14 * ss, outline=55, width=3 * ss)

    # Draw crisp geometric icon on the left
    cx = 195 * ss
    cy = sh // 2
    if symbol_kind == "check":
        pts = [
            (cx - 56 * ss, cy + 4 * ss),
            (cx - 18 * ss, cy + 42 * ss),
            (cx + 62 * ss, cy - 42 * ss),
        ]
        mdraw.line(pts, fill=255, width=22 * ss, joint="curve")
        # Round caps
        for p in pts:
            r_cap = 11 * ss
            mdraw.ellipse([p[0] - r_cap, p[1] - r_cap, p[0] + r_cap, p[1] + r_cap], fill=255)
    else:
        d = 42 * ss
        w_line = 20 * ss
        mdraw.line([(cx - d, cy - d), (cx + d, cy + d)], fill=255, width=w_line)
        mdraw.line([(cx - d, cy + d), (cx + d, cy - d)], fill=255, width=w_line)
        for sx in (-1, 1):
            for sy in (-1, 1):
                px_c, py_c = cx + sx * d, cy + sy * d
                r_cap = 10 * ss
                mdraw.ellipse([px_c - r_cap, py_c - r_cap, px_c + r_cap, py_c + r_cap], fill=255)

    # Draw crisp bold label text
    font = _load_font(124 * ss)
    bbox = mdraw.textbbox((0, 0), label_text, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    tx = 325 * ss
    ty = (sh - th) // 2 - bbox[1] - 4 * ss
    mdraw.text((tx, ty), label_text, fill=255, font=font)

    mask = mask_hi.resize((w, h), Image.Resampling.LANCZOS)
    glow_halo = mask.filter(ImageFilter.GaussianBlur(radius=6.0))

    # Composite symbol/text into albedo & emission
    emission = Image.new("RGB", (w, h), (0, 0, 0))
    normal = Image.new("RGB", (w, h), (128, 128, 255))
    orm = Image.new("RGB", (w, h), (235, 165, 50))  # R=AO(~0.92), G=Roughness(~0.65), B=Metallic(~0.20)

    apx = albedo.load()
    epx = emission.load()
    opx = orm.load()
    npx = normal.load()
    mpx = mask.load()
    gpx = glow_halo.load()

    fr, fg, fb = fg_rgb
    for y in range(h):
        for x in range(w):
            m = mpx[x, y] / 255.0
            g = (gpx[x, y] / 255.0) * 0.25
            ar, ag, ab = apx[x, y]
            # Blend bright foreground into albedo
            nr = int(ar * (1.0 - m) + fr * m)
            ng = int(ag * (1.0 - m) + fg * m)
            nb = int(ab * (1.0 - m) + fb * m)
            apx[x, y] = (nr, ng, nb)

            # Emission (sharp text + subtle backlit bleed)
            em_k = min(1.0, m * 0.92 + g)
            epx[x, y] = (int(fr * em_k), int(fg * em_k), int(fb * em_k))

            # Glowing diffuser regions are smoother and non-metallic
            rough = int(165 * (1.0 - m) + 75 * m)
            metal = int(55 * (1.0 - m))
            ao_val = 240 if m > 0.1 else 225
            opx[x, y] = (ao_val, rough, metal)

            # Subtle bevel normal on engraved frame edge
            if 11 <= x <= 17 or w - 18 <= x <= w - 12 or 11 <= y <= 17 or h - 18 <= y <= h - 12:
                nx = 148 if x < 20 else (108 if x > w - 20 else 128)
                ny = 148 if y < 20 else (108 if y > h - 20 else 128)
                npx[x, y] = (nx, ny, 248)

    out_dir = Path(TEXTURES_DIR)
    albedo.save(out_dir / f"{name}_albedo.png")
    emission.save(out_dir / f"{name}_emission.png")
    orm.save(out_dir / f"{name}_orm.png")
    normal.save(out_dir / f"{name}_normal.png")

    tres_path = Path(RESOURCES_DIR) / f"{name}.tres"
    tres_content = "\n".join([
        '[gd_resource type="StandardMaterial3D" format=3]',
        "",
        f'[ext_resource type="Texture2D" path="res://assets/textures/world/{name}_albedo.png" id="1_albedo"]',
        f'[ext_resource type="Texture2D" path="res://assets/textures/world/{name}_orm.png" id="2_orm"]',
        f'[ext_resource type="Texture2D" path="res://assets/textures/world/{name}_normal.png" id="3_normal"]',
        f'[ext_resource type="Texture2D" path="res://assets/textures/world/{name}_emission.png" id="4_emission"]',
        "",
        "[resource]",
        f'resource_name = "{name.replace("_", " ").title()}"',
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
        "emission_enabled = true",
        "emission = Color(0.0, 0.0, 0.0, 1.0)",
        "emission_energy_multiplier = 1.15",
        'emission_texture = ExtResource("4_emission")',
        "",
    ])
    tres_path.write_text(tres_content, encoding="utf-8")
    print("Generated nameplate:", tres_path)


def main() -> None:
    graphs = []
    for name, shader in SHADERS.items():
        graph = MaterialMakerGraph(name, size=9)
        graph.build_pbr_graph(shader, global_code=GLOBAL_FUNCS)
        graphs.append(graph.save())
        DISPLAY_NAMES[name] = name.replace("_", " ").title()
    export_textures(graphs)
    create_godot_materials(list(SHADERS.keys()))

    _generate_nameplate(
        "sorting_tube_label_accept",
        "ACCEPT",
        "check",
        (115, 245, 130),
    )
    _generate_nameplate(
        "sorting_tube_label_reject",
        "REJECT",
        "cross",
        (255, 105, 85),
    )


if __name__ == "__main__":
    main()
