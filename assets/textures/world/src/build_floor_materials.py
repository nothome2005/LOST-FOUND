"""Author the hangar floor Material Maker graphs and export their PBR maps.

Run: python build_floor_materials.py  (writes *.ptex next to this script)
Then export with the Material Maker CLI:
  material_maker.exe --export-material --target Godot -o <out_dir> <ptex files>

The graphs target Godot 4 ORM packing (R=AO, G=roughness, B=metallic) at 2048 px.
Textures are sampled triplanar in world space by hangar_surface.gdshader.
"""

import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
SIZE = 11  # 2048 px

# Math node operators.
OP_ADD = 0
OP_SUB = 1
OP_MUL = 2

# Blend node modes: 0 normal, 2 multiply, 3 screen.
BLEND_NORMAL = 0
BLEND_MULTIPLY = 2
BLEND_SCREEN = 3


class Graph:
    def __init__(self, name):
        self.name = name
        self.nodes = []
        self.connections = []
        self._x = 0

    def node(self, name, type_, params=None, seed=None):
        n = {
            "name": name,
            "node_position": {"x": self._x * 180, "y": (len(self.nodes) % 9) * 140},
            "parameters": params or {},
            "type": type_,
        }
        if seed is not None:
            n["seed_int"] = seed
        self.nodes.append(n)
        self._x += 1
        return name

    def link(self, src, sport, dst, dport):
        self.connections.append(
            {"from": src, "from_port": sport, "to": dst, "to_port": dport}
        )

    def material(self):
        self.node(
            "Material",
            "material",
            {
                "albedo_color": {"a": 1, "b": 1, "g": 1, "r": 1, "type": "Color"},
                "ao": 1,
                "depth_scale": 0,
                "emission_energy": 1,
                "flags_transparent": False,
                "metallic": 1,
                "normal": 1,
                "roughness": 1,
                "size": SIZE,
                "sss": 0,
            },
        )

    def save(self):
        data = {
            "connections": self.connections,
            "label": "Graph",
            "name": self.name,
            "node_position": {"x": 0, "y": 0},
            "parameters": {},
            "type": "graph",
            "nodes": self.nodes,
        }
        path = os.path.join(HERE, self.name + ".ptex")
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=1)
        print("wrote", path)


def color(hex_value):
    value = hex_value.lstrip("#")
    return {
        "a": 1,
        "r": int(value[0:2], 16) / 255,
        "g": int(value[2:4], 16) / 255,
        "b": int(value[4:6], 16) / 255,
        "type": "Color",
    }


def colorize(g, name, stops):
    """Map a grayscale field through a multi-stop hex gradient."""
    points = []
    for pos, hex_value in stops:
        c = color(hex_value)
        points.append({"pos": pos, "a": 1, "r": c["r"], "g": c["g"], "b": c["b"]})
    return g.node(
        name,
        "colorize",
        {"gradient": {"interpolation": 1, "points": points, "type": "Gradient"}},
    )


def math(g, name, op, a=None, b=None, default_a=0.0, default_b=0.0):
    node = g.node(
        name, "math",
        {"clamp": True, "default_in1": default_a, "default_in2": default_b, "op": op},
    )
    if a is not None:
        g.link(a, 0, node, 0)
    if b is not None:
        g.link(b, 0, node, 1)
    return node


def remap(g, name, field, in_lo, in_hi, out_lo=0.0, out_hi=1.0):
    """Threshold-style remap: values <= in_lo become out_lo, >= in_hi out_hi."""
    t = math(g, name + "_shift", OP_SUB, field, default_b=in_lo)
    t = math(g, name + "_norm", OP_MUL, t, default_b=1.0 / (in_hi - in_lo))
    t = math(g, name + "_scale", OP_MUL, t, default_b=out_hi - out_lo)
    return math(g, name, OP_ADD, t, default_b=out_lo)


def blend(g, name, mode, background, foreground, mask=None):
    # The blend shader lerps s2 (background) -> s1 (foreground) by the mask.
    node = g.node(name, "blend", {"amount": 1.0, "blend_type": mode})
    g.link(foreground, 0, node, 0)
    g.link(background, 0, node, 1)
    if mask is not None:
        g.link(mask, 0, node, 2)
    return node


def uniform(g, name, hex_value):
    return g.node(name, "uniform", {"color": color(hex_value)})


def normal_map(g, name, height, strength):
    node = g.node(
        name, "normal_map2", {"buffer": 1, "param2": 0, "size": SIZE, "strength": strength}
    )
    g.link(height, 0, node, 0)
    return node


def fbm(g, name, seed, scale_x, scale_y, iterations=4, persistence=0.55, folds=0):
    return g.node(
        name, "fbm4",
        {
            "folds": folds,
            "iterations": iterations,
            "lacunarity": 2,
            "noise": 2,  # Simplex
            "offset": 0,
            "persistence": persistence,
            "scale_x": scale_x,
            "scale_y": scale_y,
        },
        seed=seed,
    )


def perlin(g, name, seed, scale_x, scale_y, iterations=4, persistence=0.55):
    return g.node(
        name, "perlin",
        {
            "iterations": iterations,
            "persistence": persistence,
            "scale_x": scale_x,
            "scale_y": scale_y,
        },
        seed=seed,
    )


def scratches(g, name, seed):
    return g.node(
        name, "scratches2",
        {
            "angle": -1,
            "layers": 4,
            "length": 0.4,
            "randomness": 0.9,
            "waviness": 0.6,
            "width": 0.03,
        },
        seed=seed,
    )


def build_concrete():
    g = Graph("hangar_concrete")

    # Surface fields.
    tone = perlin(g, "tone", 11, 3, 3, iterations=4, persistence=0.6)
    patch = fbm(g, "patch", 12, 7, 7, iterations=5, persistence=0.55)
    grain = fbm(g, "grain", 13, 85, 85, iterations=4)
    micro = fbm(g, "micro", 14, 240, 240, iterations=2, persistence=0.5)
    aggregate_src = fbm(g, "aggregate_src", 15, 330, 330, iterations=2, persistence=0.6)
    aggregate = remap(g, "aggregate", aggregate_src, 0.62, 0.74, 0.0, 0.45)

    crack_cells = g.node(
        "crack_cells", "voronoi2",
        {"intensity": 0.7, "randomness": 0.9, "scale_x": 4, "scale_y": 5,
         "stretch_x": 1, "stretch_y": 1},
        seed=16,
    )
    crack_inv = math(g, "crack_inv", OP_SUB, None, crack_cells, default_a=1.0)
    # The voronoi borders output is black on gray cells; take the thin bright rim.
    crack_line = remap(g, "crack_line", crack_inv, 0.94, 0.99)
    crack_break = remap(g, "crack_break", fbm(g, "crack_noise", 17, 9, 8, iterations=3),
                        0.42, 0.58)
    crack = math(g, "crack", OP_MUL, crack_line, crack_break, default_b=0.5)

    pores_src = fbm(g, "pores_src", 18, 420, 420, iterations=2, persistence=0.55)
    pores = remap(g, "pores", pores_src, 0.67, 0.77, 0.0, 0.3)

    scuff_src = scratches(g, "scuff_src", 19)
    scuffs = remap(g, "scuffs", scuff_src, 0.04, 0.13, 0.0, 0.3)

    drag_src = fbm(g, "drag_src", 20, 40, 3, iterations=4, persistence=0.55)
    drag = remap(g, "drag", drag_src, 0.66, 0.74, 0.0, 0.3)

    stain_src = fbm(g, "stain_src", 21, 4.5, 4.5, iterations=5, persistence=0.6)
    stain = remap(g, "stain", stain_src, 0.60, 0.70, 0.0, 0.45)

    oil_src = perlin(g, "oil_src", 22, 2.2, 2.2, iterations=4, persistence=0.6)
    oil = remap(g, "oil", oil_src, 0.475, 0.55, 0.0, 0.55)

    # Shared tonal field drives albedo and the roughness base.
    tone_w = math(g, "tone_w", OP_MUL, tone, default_b=0.45)
    patch_w = math(g, "patch_w", OP_MUL, patch, default_b=0.35)
    grain_w = math(g, "grain_w", OP_MUL, grain, default_b=0.2)
    tone_sum = math(g, "tone_sum", OP_ADD, tone_w, patch_w)
    tone_sum = math(g, "tone_sum2", OP_ADD, tone_sum, grain_w)
    tone_norm = remap(g, "tone_norm", tone_sum, 0.35, 0.58)

    # Albedo layers.
    albedo = colorize(g, "albedo_base", [
        (0.0, "#4c463e"),
        (0.5, "#6a6358"),
        (1.0, "#918878"),
    ])
    g.link(tone_norm, 0, albedo, 0)

    specks = uniform(g, "specks", "#938b7c")
    albedo = blend(g, "albedo_specks", BLEND_SCREEN, albedo, specks, aggregate)

    drag_col = colorize(g, "drag_col", [(0.0, "#8a8275"), (1.0, "#6f6960")])
    g.link(drag, 0, drag_col, 0)
    albedo = blend(g, "albedo_drag", BLEND_MULTIPLY, albedo, drag_col, drag)

    stain_col = colorize(g, "stain_col", [(0.0, "#5a5247"), (1.0, "#39332b")])
    g.link(stain, 0, stain_col, 0)
    albedo = blend(g, "albedo_stain", BLEND_NORMAL, albedo, stain_col, stain)

    oil_col = colorize(g, "oil_col", [(0.0, "#4a443c"), (1.0, "#2e2a25")])
    g.link(oil, 0, oil_col, 0)
    albedo = blend(g, "albedo_oil", BLEND_NORMAL, albedo, oil_col, oil)

    crack_col = colorize(g, "crack_col", [(0.0, "#3b362f"), (1.0, "#262220")])
    g.link(crack, 0, crack_col, 0)
    albedo = blend(g, "albedo_crack", BLEND_NORMAL, albedo, crack_col, crack)

    pore_col = colorize(g, "pore_col", [(0.0, "#4a443c"), (1.0, "#37322c")])
    g.link(pores, 0, pore_col, 0)
    albedo = blend(g, "albedo_pores", BLEND_NORMAL, albedo, pore_col, pores)

    scuff_col = uniform(g, "scuff_col", "#a49b8c")
    albedo = blend(g, "albedo_scuffs", BLEND_SCREEN, albedo, scuff_col, scuffs)

    # Roughness: damp oil patches and dragged paths polish the concrete.
    roughness = remap(g, "rough_base", tone_norm, 0.0, 1.0, 0.74, 0.86)
    rough_oil = math(g, "rough_oil", OP_MUL, oil, default_b=0.14)
    roughness = math(g, "rough_1", OP_SUB, roughness, rough_oil)
    rough_drag = math(g, "rough_drag", OP_MUL, drag, default_b=0.04)
    roughness = math(g, "rough_2", OP_SUB, roughness, rough_drag)
    rough_pores = math(g, "rough_pores", OP_MUL, pores, default_b=0.05)
    roughness = math(g, "rough_3", OP_ADD, roughness, rough_pores)
    rough_scuffs = math(g, "rough_scuffs", OP_MUL, scuffs, default_b=0.03)
    roughness = math(g, "rough_4", OP_ADD, roughness, rough_scuffs)

    # Height.
    height = math(g, "h_base", OP_MUL, grain, default_b=0.05)
    h_patch = math(g, "h_patch", OP_MUL, patch, default_b=0.05)
    height = math(g, "h_1", OP_ADD, height, h_patch)
    h_micro = math(g, "h_micro", OP_MUL, micro, default_b=0.015)
    height = math(g, "h_2", OP_ADD, height, h_micro)
    h_aggregate = math(g, "h_aggregate", OP_MUL, aggregate, default_b=0.02)
    height = math(g, "h_3", OP_ADD, height, h_aggregate)
    height = math(g, "h_4", OP_ADD, height, default_b=0.35)
    h_crack = math(g, "h_crack", OP_MUL, crack, default_b=0.4)
    height = math(g, "h_5", OP_SUB, height, h_crack)
    h_pores = math(g, "h_pores", OP_MUL, pores, default_b=0.08)
    height = math(g, "h_6", OP_SUB, height, h_pores)

    normal = normal_map(g, "normal", height, 1.0)

    ao_crack = math(g, "ao_crack", OP_MUL, crack, default_b=0.18)
    ao_pores = math(g, "ao_pores", OP_MUL, pores, default_b=0.05)
    ao_stain = math(g, "ao_stain", OP_MUL, stain, default_b=0.06)
    occlusion = math(g, "occlusion", OP_ADD, ao_crack, ao_pores)
    occlusion = math(g, "occlusion_2", OP_ADD, occlusion, ao_stain)
    occlusion = math(g, "occlusion_inv", OP_SUB, None, occlusion, default_a=1.0)

    metallic = uniform(g, "metallic", "#000000")

    g.material()
    g.link(albedo, 0, "Material", 0)
    g.link(metallic, 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(occlusion, 0, "Material", 5)
    g.link(height, 0, "Material", 6)
    g.save()


def build_lane_paint():
    g = Graph("hangar_lane_paint")

    wear = fbm(g, "wear", 31, 10, 10, iterations=4, persistence=0.6)
    wear_norm = remap(g, "wear_norm", wear, 0.28, 0.72)

    chalk_src = fbm(g, "chalk_src", 32, 55, 55, iterations=3)
    chalk = remap(g, "chalk", chalk_src, 0.55, 0.72, 0.0, 0.4)

    chips_src = fbm(g, "chips_src", 33, 26, 26, iterations=5, persistence=0.55)
    chips = remap(g, "chips", chips_src, 0.60, 0.69, 0.0, 0.9)
    worn_zones = remap(g, "worn_zones", fbm(g, "worn_zones_src", 37, 4, 4,
                                            iterations=4, persistence=0.6),
                       0.50, 0.62, 0.15, 1.0)
    chips = math(g, "chips_masked", OP_MUL, chips, worn_zones, default_b=1.0)

    scuff_src = scratches(g, "scuff_src", 34)
    scuffs = remap(g, "scuffs", scuff_src, 0.03, 0.12, 0.0, 0.35)

    dirt_src = fbm(g, "dirt_src", 35, 6, 6, iterations=4, persistence=0.6)
    dirt = remap(g, "dirt", dirt_src, 0.585, 0.73, 0.0, 0.35)

    smear_src = fbm(g, "smear_src", 36, 120, 8, iterations=4, persistence=0.55)
    smear = remap(g, "smear", smear_src, 0.60, 0.72, 0.0, 0.35)

    paint = colorize(g, "paint", [
        (0.0, "#b08519"),
        (0.5, "#d9aa2f"),
        (1.0, "#f0cd58"),
    ])
    g.link(wear_norm, 0, paint, 0)

    chalk_col = uniform(g, "chalk_col", "#efe0a0")
    paint = blend(g, "paint_chalk", BLEND_SCREEN, paint, chalk_col, chalk)

    chip_concrete = colorize(g, "chip_concrete", [(0.0, "#665f55"), (1.0, "#8d8475")])
    g.link(chips_src, 0, chip_concrete, 0)
    paint = blend(g, "paint_chips", BLEND_NORMAL, paint, chip_concrete, chips)

    dirt_col = colorize(g, "dirt_col", [(0.0, "#8a7336"), (1.0, "#5f512c")])
    g.link(dirt, 0, dirt_col, 0)
    paint = blend(g, "paint_dirt", BLEND_MULTIPLY, paint, dirt_col, dirt)

    smear_col = colorize(g, "smear_col", [(0.0, "#9a8646"), (1.0, "#6d5f33")])
    g.link(smear, 0, smear_col, 0)
    paint = blend(g, "paint_smear", BLEND_MULTIPLY, paint, smear_col, smear)

    scuff_col = uniform(g, "scuff_col", "#d8c9a2")
    paint = blend(g, "paint_scuffs", BLEND_SCREEN, paint, scuff_col, scuffs)

    roughness = remap(g, "rough_base", wear_norm, 0.0, 1.0, 0.62, 0.74)
    rough_chips = math(g, "rough_chips", OP_MUL, chips, default_b=0.2)
    roughness = math(g, "rough_1", OP_ADD, roughness, rough_chips)
    rough_dirt = math(g, "rough_dirt", OP_MUL, dirt, default_b=0.1)
    roughness = math(g, "rough_2", OP_ADD, roughness, rough_dirt)
    rough_scuffs = math(g, "rough_scuffs", OP_MUL, scuffs, default_b=0.05)
    roughness = math(g, "rough_3", OP_ADD, roughness, rough_scuffs)

    height = math(g, "h_paint", OP_MUL, wear, default_b=0.02)
    height = math(g, "h_base", OP_ADD, height, default_b=0.32)
    h_chips = math(g, "h_chips", OP_MUL, chips, default_b=0.5)
    height = math(g, "h_1", OP_SUB, height, h_chips)
    h_scuffs = math(g, "h_scuffs", OP_MUL, scuffs, default_b=0.03)
    height = math(g, "h_2", OP_SUB, height, h_scuffs)
    normal = normal_map(g, "normal", height, 0.9)

    ao_chips = math(g, "ao_chips", OP_MUL, chips, default_b=0.2)
    occlusion = math(g, "occlusion", OP_SUB, None, ao_chips, default_a=1.0)

    metallic = uniform(g, "metallic", "#000000")

    g.material()
    g.link(paint, 0, "Material", 0)
    g.link(metallic, 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(occlusion, 0, "Material", 5)
    g.link(height, 0, "Material", 6)
    g.save()


if __name__ == "__main__":
    build_concrete()
    build_lane_paint()
