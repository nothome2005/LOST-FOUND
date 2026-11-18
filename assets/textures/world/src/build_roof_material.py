"""Author the weathered roof steel Material Maker graph.

Run: python build_roof_material.py  (writes hangar_roof_rust.ptex)
Then export with the Material Maker CLI:
  material_maker.exe --export-material --target Godot -o <out_dir> hangar_roof_rust.ptex
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from build_yard_materials import (
    BLEND_MULTIPLY,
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


def build_roof():
    g = Graph("hangar_roof_rust")

    tone = perlin(g, "tone", 401, 3.2, 3.2, iterations=4, persistence=0.6)
    patch = fbm(g, "patch", 402, 6.5, 6.5, iterations=5, persistence=0.55)
    grain = fbm(g, "grain", 403, 130, 45, iterations=4, persistence=0.5)
    pits_src = fbm(g, "pits_src", 404, 260, 260, iterations=2)
    pits = remap(g, "pits", pits_src, 0.68, 0.78, 0.0, 0.3)

    rust_src = fbm(g, "rust_src", 405, 5.0, 4.0, iterations=5, persistence=0.56)
    rust = remap(g, "rust", rust_src, 0.46, 0.64, 0.0, 0.85)
    streak_src = fbm(g, "streak_src", 406, 3.5, 22, iterations=4, persistence=0.55)
    streak = remap(g, "streak", streak_src, 0.44, 0.66, 0.15, 1.0)
    rust = math(g, "rust_masked", OP_MUL, rust, streak)

    scuff_src = scratches(g, "scuff_src", 407, length=0.45, width=0.025)
    scuffs = remap(g, "scuffs", scuff_src, 0.03, 0.13, 0.0, 0.3)

    tone_w = math(g, "tone_w", OP_MUL, tone, default_b=0.4)
    patch_w = math(g, "patch_w", OP_MUL, patch, default_b=0.35)
    grain_w = math(g, "grain_w", OP_MUL, grain, default_b=0.22)
    tone_sum = math(g, "tone_sum", OP_ADD, tone_w, patch_w)
    tone_sum = math(g, "tone_sum2", OP_ADD, tone_sum, grain_w)
    tone_norm = remap(g, "tone_norm", tone_sum, 0.34, 0.60)

    albedo = colorize(g, "albedo_base", [
        (0.0, "#55534d"),
        (0.5, "#736f66"),
        (1.0, "#8e887d"),
    ])
    g.link(tone_norm, 0, albedo, 0)

    chalk_col = colorize(g, "chalk_col", [(0.0, "#9d998f"), (1.0, "#b7b1a4")])
    g.link(patch, 0, chalk_col, 0)
    albedo = blend(g, "albedo_chalk", BLEND_SCREEN, albedo, chalk_col,
                   math(g, "chalk_mask", OP_MUL, patch, default_b=0.22))

    rust_col = colorize(g, "rust_col", [(0.0, "#7f4a2e"), (0.5, "#96562f"), (1.0, "#5f3a26")])
    g.link(rust_src, 0, rust_col, 0)
    albedo = blend(g, "albedo_rust", BLEND_NORMAL, albedo, rust_col, rust)

    scuff_col = colorize(g, "scuff_col", [(0.0, "#b3aa9a"), (1.0, "#8c867a")])
    g.link(scuffs, 0, scuff_col, 0)
    albedo = blend(g, "albedo_scuffs", BLEND_SCREEN, albedo, scuff_col, scuffs)

    pit_col = colorize(g, "pit_col", [(0.0, "#4a463f"), (1.0, "#3a3732")])
    g.link(pits, 0, pit_col, 0)
    albedo = blend(g, "albedo_pits", BLEND_NORMAL, albedo, pit_col, pits)

    roughness = remap(g, "rough_base", tone_norm, 0.0, 1.0, 0.55, 0.75)
    roughness = math(g, "rough_rust", OP_ADD, roughness,
                     math(g, "rough_rust_w", OP_MUL, rust, default_b=0.18))
    roughness = math(g, "rough_pits", OP_ADD, roughness,
                     math(g, "rough_pits_w", OP_MUL, pits, default_b=0.05))
    roughness = math(g, "rough_scuff", OP_SUB, roughness,
                     math(g, "rough_scuff_w", OP_MUL, scuffs, default_b=0.04))

    height = math(g, "h_base", OP_MUL, grain, default_b=0.04)
    height = math(g, "h_1", OP_ADD, height, math(g, "h_patch", OP_MUL, patch, default_b=0.04))
    height = math(g, "h_2", OP_ADD, height, math(g, "h_pits", OP_MUL, pits, default_b=0.06))
    height = math(g, "h_3", OP_ADD, height, math(g, "h_rust", OP_MUL, rust, default_b=0.05))
    height = math(g, "h_4", OP_ADD, height, default_b=0.35)
    normal = normal_map(g, "normal", height, 0.9)

    occlusion = math(g, "ao_rust", OP_MUL, rust, default_b=0.18)
    occlusion = math(g, "ao_pits", OP_ADD, occlusion, math(g, "ao_pits_w", OP_MUL, pits, default_b=0.08))
    occlusion = math(g, "ao_scuffs", OP_ADD, occlusion, math(g, "ao_scuffs_w", OP_MUL, scuffs, default_b=0.04))
    occlusion = math(g, "occlusion", OP_SUB, None, occlusion, default_a=1.0)

    g.material()
    g.link(albedo, 0, "Material", 0)
    g.link(uniform(g, "metallic", "#575757"), 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(occlusion, 0, "Material", 5)
    g.link(height, 0, "Material", 6)
    g.save()


if __name__ == "__main__":
    build_roof()
