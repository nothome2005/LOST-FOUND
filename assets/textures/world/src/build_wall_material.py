"""Author the grey hangar wall panel Material Maker graph.

Run: python build_wall_material.py  (writes hangar_wall_panels.ptex)
Then export with the Material Maker CLI:
  material_maker.exe --export-material --target Godot -o <out_dir> hangar_wall_panels.ptex
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from build_yard_materials import (
    BLEND_NORMAL,
    BLEND_SCREEN,
    Graph,
    colorize,
    fbm,
    math,
    normal_map,
    perlin,
    remap,
    uniform,
    OP_ADD,
    OP_MUL,
    OP_SUB,
    blend,
    scratches,
)


def build_wall():
    g = Graph("hangar_wall_panels")

    tone = perlin(g, "tone", 501, 3.0, 3.0, iterations=4, persistence=0.6)
    patch = fbm(g, "patch", 502, 6.0, 7.0, iterations=5, persistence=0.55)
    grain = fbm(g, "grain", 503, 120, 60, iterations=4, persistence=0.5)
    dents_src = fbm(g, "dents_src", 504, 34, 34, iterations=3, persistence=0.55)
    dents = remap(g, "dents", dents_src, 0.66, 0.75, 0.0, 0.12)

    streak_src = fbm(g, "streak_src", 505, 5.0, 30, iterations=4, persistence=0.55)
    streaks = remap(g, "streaks", streak_src, 0.56, 0.74, 0.0, 0.42)
    rust_src = fbm(g, "rust_src", 506, 4.0, 14, iterations=4, persistence=0.55)
    rust = remap(g, "rust", rust_src, 0.65, 0.80, 0.0, 0.45)
    rust = math(g, "rust_masked", OP_MUL, rust, streaks)

    scuff_src = scratches(g, "scuff_src", 507, length=0.5, width=0.022)
    scuffs = remap(g, "scuffs", scuff_src, 0.03, 0.12, 0.0, 0.24)

    tone_w = math(g, "tone_w", OP_MUL, tone, default_b=0.18)
    patch_w = math(g, "patch_w", OP_MUL, patch, default_b=0.12)
    grain_w = math(g, "grain_w", OP_MUL, grain, default_b=0.12)
    tone_sum = math(g, "tone_sum", OP_ADD, tone_w, patch_w)
    tone_sum = math(g, "tone_sum2", OP_ADD, tone_sum, grain_w)
    tone_norm = remap(g, "tone_norm", tone_sum, 0.36, 0.55)

    albedo = colorize(g, "albedo_base", [
        (0.0, "#82857f"),
        (0.5, "#93968f"),
        (1.0, "#a6a9a2"),
    ])
    g.link(tone_norm, 0, albedo, 0)

    chalk_col = colorize(g, "chalk_col", [(0.0, "#7d8280"), (1.0, "#989c98")])
    g.link(patch, 0, chalk_col, 0)
    albedo = blend(g, "albedo_chalk", BLEND_SCREEN, albedo, chalk_col,
                   math(g, "chalk_mask", OP_MUL, patch, default_b=0.12))

    streak_col = colorize(g, "streak_col", [(0.0, "#6f6453"), (1.0, "#5d5546")])
    g.link(streaks, 0, streak_col, 0)
    albedo = blend(g, "albedo_streaks", BLEND_NORMAL, albedo, streak_col,
                   math(g, "streak_mask", OP_MUL, streaks, default_b=0.18))

    rust_col = colorize(g, "rust_col", [(0.0, "#7a5638"), (1.0, "#5f432c")])
    g.link(rust, 0, rust_col, 0)
    albedo = blend(g, "albedo_rust", BLEND_NORMAL, albedo, rust_col, rust)

    scuff_col = colorize(g, "scuff_col", [(0.0, "#9a9d98"), (1.0, "#7e827d")])
    g.link(scuffs, 0, scuff_col, 0)
    albedo = blend(g, "albedo_scuffs", BLEND_SCREEN, albedo, scuff_col, scuffs)

    dent_col = colorize(g, "dent_col", [(0.0, "#5d6160"), (1.0, "#717673")])
    g.link(dents, 0, dent_col, 0)
    albedo = blend(g, "albedo_dents", BLEND_NORMAL, albedo, dent_col, dents)

    roughness = remap(g, "rough_base", tone_norm, 0.0, 1.0, 0.56, 0.74)
    roughness = math(g, "rough_rust", OP_ADD, roughness,
                     math(g, "rough_rust_w", OP_MUL, rust, default_b=0.2))
    roughness = math(g, "rough_streaks", OP_ADD, roughness,
                     math(g, "rough_streaks_w", OP_MUL, streaks, default_b=0.06))
    roughness = math(g, "rough_scuff", OP_SUB, roughness,
                     math(g, "rough_scuff_w", OP_MUL, scuffs, default_b=0.05))

    height = math(g, "h_base", OP_MUL, grain, default_b=0.035)
    height = math(g, "h_dents", OP_ADD, height, math(g, "h_dents_w", OP_MUL, dents, default_b=0.05))
    height = math(g, "h_rust", OP_ADD, height, math(g, "h_rust_w", OP_MUL, rust, default_b=0.03))
    height = math(g, "h_floor", OP_ADD, height, default_b=0.4)
    normal = normal_map(g, "normal", height, 0.7)

    occlusion = math(g, "ao_rust", OP_MUL, rust, default_b=0.12)
    occlusion = math(g, "ao_dents", OP_ADD, occlusion,
                     math(g, "ao_dents_w", OP_MUL, dents, default_b=0.08))
    occlusion = math(g, "occlusion", OP_SUB, None, occlusion, default_a=1.0)

    g.material()
    g.link(albedo, 0, "Material", 0)
    g.link(uniform(g, "metallic", "#4a4a4a"), 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(occlusion, 0, "Material", 5)
    g.link(height, 0, "Material", 6)
    g.save()


if __name__ == "__main__":
    build_wall()
