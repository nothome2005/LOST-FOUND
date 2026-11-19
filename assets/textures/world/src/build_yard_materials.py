"""Author the apron, asphalt and grass Material Maker graphs for the yard.

Run: python build_yard_materials.py  (writes *.ptex next to this script)
Then export with the Material Maker CLI:
  material_maker.exe --export-material --target Godot -o <out_dir> <ptex files>

Godot 4 ORM packing (R=AO, G=roughness, B=metallic) at 1024 px. The surfaces
are sampled triplanar in world space by hangar_surface.gdshader.
"""

import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
SIZE = 10  # 1024 px

OP_ADD = 0
OP_SUB = 1
OP_MUL = 2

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

    def material(self, transparent=False):
        self.node(
            "Material",
            "material",
            {
                "albedo_color": {"a": 1, "b": 1, "g": 1, "r": 1, "type": "Color"},
                "ao": 1,
                "depth_scale": 0,
                "emission_energy": 1,
                "flags_transparent": transparent,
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
    points = []
    for pos, hex_value in stops:
        c = color(hex_value)
        points.append({"pos": pos, "a": 1, "r": c["r"], "g": c["g"], "b": c["b"]})
    return g.node(
        name,
        "colorize",
        {"gradient": {"interpolation": 1, "points": points, "type": "Gradient"}},
    )


def math(g, name, op, a=None, b=None, default_a=0.0, default_b=0.0, a_port=0, b_port=0):
    node = g.node(
        name, "math",
        {"clamp": True, "default_in1": default_a, "default_in2": default_b, "op": op},
    )
    if a is not None:
        g.link(a, a_port, node, 0)
    if b is not None:
        g.link(b, b_port, node, 1)
    return node


def remap(g, name, field, in_lo, in_hi, out_lo=0.0, out_hi=1.0):
    t = math(g, name + "_shift", OP_SUB, field, default_b=in_lo)
    t = math(g, name + "_norm", OP_MUL, t, default_b=1.0 / (in_hi - in_lo))
    t = math(g, name + "_scale", OP_MUL, t, default_b=out_hi - out_lo)
    return math(g, name, OP_ADD, t, default_b=out_lo)


def blend(g, name, mode, background, foreground, mask=None):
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


def fbm(g, name, seed, scale_x, scale_y, iterations=4, persistence=0.55):
    return g.node(
        name, "fbm4",
        {
            "folds": 0,
            "iterations": iterations,
            "lacunarity": 2,
            "noise": 2,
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


def voronoi(g, name, seed, scale_x, scale_y):
    return g.node(
        name, "voronoi",
        {"intensity": 0.7, "randomness": 0.9, "scale_x": scale_x, "scale_y": scale_y,
         "stretch_x": 1, "stretch_y": 1},
        seed=seed,
    )


def scratches(g, name, seed, length=0.4, width=0.03):
    return g.node(
        name, "scratches2",
        {
            "angle": -1,
            "layers": 4,
            "length": length,
            "randomness": 0.9,
            "waviness": 0.6,
            "width": width,
        },
        seed=seed,
    )


def crack_field(g, name, seed, scale_x, scale_y, width, coverage):
    # voronoi2 alpha holds the distance to the nearest cell border, so invert it to get lines.
    cells = voronoi(g, name + "_cells", seed, scale_x, scale_y)
    edge = math(g, name + "_edge", OP_SUB, cells, default_a=1.0, a_port=1)
    line = remap(g, name + "_line", edge, 1.0 - width, 1.0)
    breakup = remap(g, name + "_break", fbm(g, name + "_noise", seed + 1, 9, 8, iterations=3),
                    0.28, 0.46)
    return math(g, name, OP_MUL, line, breakup, default_b=coverage)


def radial_gradient(g, name, stops, repeat=1.0):
    points = []
    for pos, hex_value in stops:
        c = color(hex_value)
        points.append({"pos": pos, "a": 1, "r": c["r"], "g": c["g"], "b": c["b"]})
    return g.node(
        name, "radial_gradient",
        {"gradient": {"interpolation": 1, "points": points, "type": "Gradient"},
         "mirror": False, "repeat": repeat},
    )


def warp(g, name, src, height, amount):
    node = g.node(name, "warp", {"amount": amount, "eps": 0.1, "mode": 0})
    g.link(src, 0, node, 0)
    g.link(height, 0, node, 1)
    return node


def blob_mask(g, name, seed, inner=0.45, outer=0.92, rough=0.28, lo=0.34, hi=0.6):
    rad = radial_gradient(g, name + "_rad",
                          [(0.0, "#ffffff"), (inner, "#ffffff"), (outer, "#000000")])
    noise = fbm(g, name + "_warp", seed, 5, 5, iterations=4, persistence=0.6)
    warped = warp(g, name + "_warped", rad, noise, rough)
    return remap(g, name, warped, lo, hi)


def build_apron():
    g = Graph("hangar_apron")

    tone = perlin(g, "tone", 101, 3.5, 3.5, iterations=4, persistence=0.6)
    patch = fbm(g, "patch", 102, 6, 6, iterations=5, persistence=0.55)
    grain = fbm(g, "grain", 103, 90, 90, iterations=4)
    micro = fbm(g, "micro", 104, 260, 260, iterations=2, persistence=0.5)
    aggregate = remap(g, "aggregate", fbm(g, "aggregate_src", 105, 360, 360, iterations=2),
                      0.66, 0.78, 0.0, 0.22)

    wide_cracks = crack_field(g, "wide_cracks", 106, 3, 3.5, 0.028, 1.0)
    fine_cracks = crack_field(g, "fine_cracks", 107, 7, 8, 0.016, 0.65)
    crack = math(g, "cracks", OP_ADD, wide_cracks, fine_cracks)

    spall_src = fbm(g, "spall_src", 108, 26, 26, iterations=4, persistence=0.55)
    spall = remap(g, "spall", spall_src, 0.70, 0.77, 0.0, 0.18)
    spall = math(g, "spall_masked", OP_MUL, spall,
                 remap(g, "spall_zone", wide_cracks, 0.0, 0.4, 0.25, 1.0), default_b=1.0)

    drag_src = scratches(g, "drag_src", 109, length=0.5, width=0.035)
    drags = remap(g, "drags", drag_src, 0.03, 0.12, 0.0, 0.26)

    stain_src = fbm(g, "stain_src", 110, 3.2, 3.2, iterations=5, persistence=0.6)
    stain = remap(g, "stain", stain_src, 0.66, 0.76, 0.0, 0.14)

    oil_src = perlin(g, "oil_src", 111, 1.8, 1.8, iterations=4, persistence=0.6)
    oil = remap(g, "oil", oil_src, 0.52, 0.60, 0.0, 0.2)

    pores_src = fbm(g, "pores_src", 112, 420, 420, iterations=2, persistence=0.55)
    pores = remap(g, "pores", pores_src, 0.74, 0.82, 0.0, 0.06)

    tone_w = math(g, "tone_w", OP_MUL, tone, default_b=0.3)
    patch_w = math(g, "patch_w", OP_MUL, patch, default_b=0.2)
    grain_w = math(g, "grain_w", OP_MUL, grain, default_b=0.12)
    tone_sum = math(g, "tone_sum", OP_ADD, tone_w, patch_w)
    tone_sum = math(g, "tone_sum2", OP_ADD, tone_sum, grain_w)
    tone_norm = remap(g, "tone_norm", tone_sum, 0.33, 0.56)

    albedo = colorize(g, "albedo_base", [
        (0.0, "#70716d"),
        (0.45, "#8b8c87"),
        (1.0, "#a9aaa4"),
    ])
    g.link(tone_norm, 0, albedo, 0)

    specks = uniform(g, "specks", "#c5bfb2")
    albedo = blend(g, "albedo_specks", BLEND_SCREEN, albedo, specks, aggregate)

    spall_col = colorize(g, "spall_col", [(0.0, "#736a5d"), (1.0, "#8e8474")])
    g.link(spall_src, 0, spall_col, 0)
    albedo = blend(g, "albedo_spall", BLEND_NORMAL, albedo, spall_col, spall)

    stain_col = colorize(g, "stain_col", [(0.0, "#6f6f67"), (1.0, "#585952")])
    g.link(stain, 0, stain_col, 0)
    albedo = blend(g, "albedo_stain", BLEND_NORMAL, albedo, stain_col, stain)

    oil_col = colorize(g, "oil_col", [(0.0, "#64645d"), (1.0, "#4b4c46")])
    g.link(oil, 0, oil_col, 0)
    albedo = blend(g, "albedo_oil", BLEND_NORMAL, albedo, oil_col, oil)

    crack_col = colorize(g, "crack_col", [(0.0, "#44443c"), (1.0, "#292923")])
    g.link(crack, 0, crack_col, 0)
    albedo = blend(g, "albedo_crack", BLEND_NORMAL, albedo, crack_col, crack)

    drag_col = colorize(g, "drag_col", [(0.0, "#9a9183"), (1.0, "#7c7467")])
    g.link(drags, 0, drag_col, 0)
    albedo = blend(g, "albedo_drags", BLEND_MULTIPLY, albedo, drag_col, drags)

    pore_col = colorize(g, "pore_col", [(0.0, "#756e62"), (1.0, "#5f584d")])
    g.link(pores, 0, pore_col, 0)
    albedo = blend(g, "albedo_pores", BLEND_NORMAL, albedo, pore_col, pores)

    scuff_col = uniform(g, "scuff_col", "#bcb2a0")
    albedo = blend(g, "albedo_scuffs", BLEND_SCREEN, albedo, scuff_col, drags)

    roughness = remap(g, "rough_base", tone_norm, 0.0, 1.0, 0.7, 0.86)
    roughness = math(g, "rough_1", OP_SUB, roughness, math(g, "rough_oil", OP_MUL, oil, default_b=0.14))
    roughness = math(g, "rough_2", OP_SUB, roughness, math(g, "rough_drag", OP_MUL, drags, default_b=0.05))
    roughness = math(g, "rough_3", OP_ADD, roughness, math(g, "rough_crack", OP_MUL, crack, default_b=0.05))
    roughness = math(g, "rough_4", OP_ADD, roughness, math(g, "rough_pores", OP_MUL, pores, default_b=0.04))

    height = math(g, "h_base", OP_MUL, grain, default_b=0.05)
    height = math(g, "h_1", OP_ADD, height, math(g, "h_patch", OP_MUL, patch, default_b=0.05))
    height = math(g, "h_2", OP_ADD, height, math(g, "h_micro", OP_MUL, micro, default_b=0.015))
    height = math(g, "h_3", OP_ADD, height, math(g, "h_aggregate", OP_MUL, aggregate, default_b=0.02))
    height = math(g, "h_4", OP_ADD, height, default_b=0.35)
    height = math(g, "h_5", OP_SUB, height, math(g, "h_crack", OP_MUL, crack, default_b=0.42))
    height = math(g, "h_6", OP_SUB, height, math(g, "h_spall", OP_MUL, spall, default_b=0.1))
    height = math(g, "h_7", OP_SUB, height, math(g, "h_pores", OP_MUL, pores, default_b=0.06))
    normal = normal_map(g, "normal", height, 1.1)

    occlusion = math(g, "ao_crack", OP_MUL, crack, default_b=0.3)
    occlusion = math(g, "ao_all", OP_ADD, occlusion, math(g, "ao_pores", OP_MUL, pores, default_b=0.05))
    occlusion = math(g, "ao_all2", OP_ADD, occlusion, math(g, "ao_stain", OP_MUL, stain, default_b=0.05))
    occlusion = math(g, "occlusion", OP_SUB, None, occlusion, default_a=1.0)

    g.material()
    g.link(albedo, 0, "Material", 0)
    g.link(uniform(g, "metallic", "#000000"), 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(occlusion, 0, "Material", 5)
    g.link(height, 0, "Material", 6)
    g.save()


def build_asphalt():
    g = Graph("airfield_asphalt")

    tone = perlin(g, "tone", 201, 3, 3, iterations=4, persistence=0.6)
    patch = fbm(g, "patch", 202, 5, 5, iterations=5, persistence=0.55)
    aggregate = remap(g, "aggregate", fbm(g, "aggregate_src", 203, 520, 520, iterations=2),
                      0.60, 0.74, 0.0, 0.5)
    chips = remap(g, "chips", fbm(g, "chips_src", 204, 180, 180, iterations=3),
                  0.66, 0.75, 0.0, 0.3)

    crack = crack_field(g, "cracks", 205, 5, 6, 0.022, 0.5)
    patch_seam = remap(g, "patch_seam", fbm(g, "patch_seam_src", 206, 4, 12, iterations=4),
                       0.62, 0.72, 0.0, 0.25)

    drag_src = scratches(g, "drag_src", 207, length=0.55, width=0.05)
    drags = remap(g, "drags", drag_src, 0.035, 0.14, 0.0, 0.22)

    stain = remap(g, "stain", fbm(g, "stain_src", 208, 2.8, 2.8, iterations=5, persistence=0.6),
                  0.57, 0.70, 0.0, 0.3)

    tone_w = math(g, "tone_w", OP_MUL, tone, default_b=0.4)
    patch_w = math(g, "patch_w", OP_MUL, patch, default_b=0.3)
    tone_sum = math(g, "tone_sum", OP_ADD, tone_w, patch_w)
    tone_norm = remap(g, "tone_norm", tone_sum, 0.32, 0.55)

    albedo = colorize(g, "albedo_base", [
        (0.0, "#3f3e3a"),
        (0.5, "#4f4d47"),
        (1.0, "#63615a"),
    ])
    g.link(tone_norm, 0, albedo, 0)

    aggregate_col = colorize(g, "aggregate_col", [(0.0, "#6a675e"), (1.0, "#87837a")])
    g.link(aggregate, 0, aggregate_col, 0)
    albedo = blend(g, "albedo_aggregate", BLEND_SCREEN, albedo, aggregate_col, aggregate)

    repair_col = colorize(g, "repair_col", [(0.0, "#35342f"), (1.0, "#45443e")])
    g.link(patch_seam, 0, repair_col, 0)
    albedo = blend(g, "albedo_repair", BLEND_MULTIPLY, albedo, repair_col, patch_seam)

    stain_col = colorize(g, "stain_col", [(0.0, "#3a3934"), (1.0, "#2b2a26")])
    g.link(stain, 0, stain_col, 0)
    albedo = blend(g, "albedo_stain", BLEND_NORMAL, albedo, stain_col, stain)

    crack_col = colorize(g, "crack_col", [(0.0, "#2f2e2a"), (1.0, "#232220")])
    g.link(crack, 0, crack_col, 0)
    albedo = blend(g, "albedo_crack", BLEND_NORMAL, albedo, crack_col, crack)

    scuff_col = uniform(g, "scuff_col", "#6d6a61")
    albedo = blend(g, "albedo_scuffs", BLEND_SCREEN, albedo, scuff_col, drags)

    roughness = remap(g, "rough_base", tone_norm, 0.0, 1.0, 0.82, 0.95)
    roughness = math(g, "rough_1", OP_SUB, roughness, math(g, "rough_drags", OP_MUL, drags, default_b=0.06))
    roughness = math(g, "rough_2", OP_ADD, roughness, math(g, "rough_chips", OP_MUL, chips, default_b=0.04))

    height = math(g, "h_base", OP_MUL, aggregate, default_b=0.035)
    height = math(g, "h_1", OP_ADD, height, math(g, "h_tone", OP_MUL, tone, default_b=0.02))
    height = math(g, "h_2", OP_ADD, height, default_b=0.4)
    height = math(g, "h_3", OP_SUB, height, math(g, "h_crack", OP_MUL, crack, default_b=0.25))
    height = math(g, "h_4", OP_SUB, height, math(g, "h_chips", OP_MUL, chips, default_b=0.05))
    normal = normal_map(g, "normal", height, 0.8)

    occlusion = math(g, "occlusion", OP_SUB, None, math(g, "ao_crack", OP_MUL, crack, default_b=0.16), default_a=1.0)

    g.material()
    g.link(albedo, 0, "Material", 0)
    g.link(uniform(g, "metallic", "#000000"), 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(occlusion, 0, "Material", 5)
    g.link(height, 0, "Material", 6)
    g.save()


def build_grass():
    g = Graph("airfield_grass")

    patch = fbm(g, "patch", 301, 4, 4, iterations=5, persistence=0.55)
    tone = fbm(g, "tone", 302, 16, 16, iterations=4, persistence=0.55)
    blades = fbm(g, "blades", 303, 260, 70, iterations=3, persistence=0.5)
    dry = remap(g, "dry", fbm(g, "dry_src", 304, 2.4, 2.4, iterations=4, persistence=0.6),
                0.46, 0.62, 0.0, 0.5)
    dirt = remap(g, "dirt", fbm(g, "dirt_src", 305, 3.4, 3.4, iterations=4, persistence=0.6),
                 0.62, 0.72, 0.0, 0.35)
    lush = remap(g, "lush", fbm(g, "lush_src", 306, 3.0, 3.0, iterations=5, persistence=0.6),
                 0.52, 0.66, 0.0, 0.55)

    tone_w = math(g, "tone_w", OP_MUL, tone, default_b=0.35)
    patch_w = math(g, "patch_w", OP_MUL, patch, default_b=0.4)
    tone_sum = math(g, "tone_sum", OP_ADD, tone_w, patch_w)
    tone_norm = remap(g, "tone_norm", tone_sum, 0.3, 0.55)

    albedo = colorize(g, "albedo_base", [
        (0.0, "#4d6130"),
        (0.5, "#6b7a3a"),
        (1.0, "#8c944e"),
    ])
    g.link(tone_norm, 0, albedo, 0)

    lush_col = colorize(g, "lush_col", [(0.0, "#4f6a35"), (1.0, "#5d7a3c")])
    g.link(lush, 0, lush_col, 0)
    albedo = blend(g, "albedo_lush", BLEND_NORMAL, albedo, lush_col, lush)

    dry_col = colorize(g, "dry_col", [(0.0, "#9f9555"), (1.0, "#b3a765")])
    g.link(dry, 0, dry_col, 0)
    albedo = blend(g, "albedo_dry", BLEND_NORMAL, albedo, dry_col, dry)

    dirt_col = colorize(g, "dirt_col", [(0.0, "#7c6c49"), (1.0, "#65583c")])
    g.link(dirt, 0, dirt_col, 0)
    albedo = blend(g, "albedo_dirt", BLEND_NORMAL, albedo, dirt_col, dirt)

    blade_col = uniform(g, "blade_col", "#93a055")
    albedo = blend(g, "albedo_blades", BLEND_SCREEN, albedo, blade_col,
                   math(g, "blade_mask", OP_MUL, blades, default_b=0.22))

    roughness = remap(g, "rough_base", tone_norm, 0.0, 1.0, 0.9, 0.98)
    roughness = math(g, "rough_dirt", OP_SUB, roughness, math(g, "rough_dirt_w", OP_MUL, dirt, default_b=0.05))

    height = math(g, "h_base", OP_MUL, blades, default_b=0.03)
    height = math(g, "h_1", OP_ADD, height, math(g, "h_patch", OP_MUL, patch, default_b=0.02))
    height = math(g, "h_2", OP_ADD, height, default_b=0.4)
    height = math(g, "h_3", OP_SUB, height, math(g, "h_dirt", OP_MUL, dirt, default_b=0.03))
    normal = normal_map(g, "normal", height, 0.7)

    occlusion = math(g, "occlusion", OP_SUB, None, math(g, "ao_dirt", OP_MUL, dirt, default_b=0.1), default_a=1.0)

    g.material()
    g.link(albedo, 0, "Material", 0)
    g.link(uniform(g, "metallic", "#000000"), 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(occlusion, 0, "Material", 5)
    g.link(height, 0, "Material", 6)
    g.save()


def build_gravel():
    g = Graph("yard_gravel")

    stones = voronoi(g, "stones", 401, 34, 34)
    stone_tone = remap(g, "stone_tone", stones, 0.0, 0.7, 0.0, 1.0)
    grain = fbm(g, "grain", 402, 160, 160, iterations=3)
    dirt = fbm(g, "dirt", 403, 5, 5, iterations=5, persistence=0.6)
    fines = remap(g, "fines", fbm(g, "fines_src", 404, 70, 70, iterations=3),
                  0.55, 0.72, 0.0, 0.5)

    tone = math(g, "tone", OP_ADD, math(g, "stone_w", OP_MUL, stone_tone, default_b=0.6),
                math(g, "dirt_w", OP_MUL, dirt, default_b=0.4))
    tone_norm = remap(g, "tone_norm", tone, 0.25, 0.7)

    albedo = colorize(g, "albedo_base", [
        (0.0, "#6a6152"),
        (0.5, "#837a67"),
        (1.0, "#9d9480"),
    ])
    g.link(tone_norm, 0, albedo, 0)

    dirt_col = colorize(g, "dirt_col", [(0.0, "#6f6047"), (1.0, "#5c5039")])
    g.link(dirt, 0, dirt_col, 0)
    albedo = blend(g, "albedo_dirt", BLEND_NORMAL, albedo, dirt_col,
                   math(g, "dirt_mask", OP_MUL, dirt, default_b=0.4))

    fine_col = uniform(g, "fine_col", "#746a58")
    albedo = blend(g, "albedo_fines", BLEND_NORMAL, albedo, fine_col, fines)

    speck_col = uniform(g, "speck_col", "#b0a892")
    albedo = blend(g, "albedo_specks", BLEND_SCREEN, albedo, speck_col,
                   remap(g, "specks", grain, 0.72, 0.82, 0.0, 0.3))

    roughness = remap(g, "rough_base", tone_norm, 0.0, 1.0, 0.86, 0.97)

    height = math(g, "h_stones", OP_MUL, stone_tone, default_b=0.3)
    height = math(g, "h_1", OP_ADD, height, math(g, "h_grain", OP_MUL, grain, default_b=0.06))
    height = math(g, "h_2", OP_ADD, height, default_b=0.25)
    height = math(g, "h_3", OP_SUB, height, math(g, "h_fines", OP_MUL, fines, default_b=0.08))
    normal = normal_map(g, "normal", height, 1.2)

    occlusion = math(g, "occlusion", OP_SUB, None,
                     math(g, "ao_fines", OP_MUL, fines, default_b=0.2), default_a=1.0)

    g.material()
    g.link(albedo, 0, "Material", 0)
    g.link(uniform(g, "metallic", "#000000"), 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(occlusion, 0, "Material", 5)
    g.link(height, 0, "Material", 6)
    g.save()


def build_stain():
    g = Graph("yard_stain")

    mask = blob_mask(g, "mask", 501, inner=0.38, outer=0.9, rough=0.3, lo=0.32, hi=0.58)
    spatter = remap(g, "spatter", fbm(g, "spatter_src", 502, 22, 22, iterations=4),
                    0.42, 0.62, 0.55, 1.0)
    alpha = math(g, "alpha", OP_MUL, mask, spatter)

    tone = fbm(g, "tone", 503, 7, 7, iterations=4, persistence=0.6)
    albedo = colorize(g, "albedo", [(0.0, "#14120d"), (0.5, "#211d15"), (1.0, "#322c20")])
    g.link(tone, 0, albedo, 0)

    sheen = remap(g, "sheen", tone, 0.3, 0.7, 0.22, 0.42)
    roughness = math(g, "rough_edge", OP_ADD, sheen,
                     math(g, "rough_edge_w", OP_MUL, math(g, "inv_mask", OP_SUB, None, mask, default_a=1.0),
                          default_b=0.4))

    g.material(transparent=True)
    g.link(albedo, 0, "Material", 0)
    g.link(uniform(g, "metallic", "#000000"), 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(uniform(g, "ao", "#ffffff"), 0, "Material", 5)
    g.link(alpha, 0, "Material", 7)
    g.save()


def build_dirt():
    g = Graph("yard_dirt")

    mask = blob_mask(g, "mask", 601, inner=0.5, outer=0.96, rough=0.36, lo=0.3, hi=0.56)
    edge = remap(g, "edge", fbm(g, "edge_src", 602, 16, 16, iterations=4),
                 0.4, 0.62, 0.6, 1.0)
    alpha = math(g, "alpha", OP_MUL, mask, edge)

    tone = fbm(g, "tone", 603, 6, 6, iterations=5, persistence=0.6)
    grain = fbm(g, "grain", 604, 120, 120, iterations=3)
    albedo = colorize(g, "albedo", [(0.0, "#5f533c"), (0.5, "#776a4e"), (1.0, "#8d8062")])
    g.link(tone, 0, albedo, 0)
    speck_col = uniform(g, "speck_col", "#a3967a")
    albedo = blend(g, "albedo_specks", BLEND_SCREEN, albedo, speck_col,
                   remap(g, "specks", grain, 0.7, 0.82, 0.0, 0.35))

    roughness = remap(g, "rough", tone, 0.0, 1.0, 0.9, 0.98)
    height = math(g, "h", OP_ADD, math(g, "h_grain", OP_MUL, grain, default_b=0.1), default_b=0.4)
    normal = normal_map(g, "normal", height, 0.7)

    g.material(transparent=True)
    g.link(albedo, 0, "Material", 0)
    g.link(uniform(g, "metallic", "#000000"), 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(uniform(g, "ao", "#ffffff"), 0, "Material", 5)
    g.link(alpha, 0, "Material", 7)
    g.save()


if __name__ == "__main__":
    build_apron()
    build_asphalt()
    build_grass()
    build_gravel()
    build_stain()
    build_dirt()
