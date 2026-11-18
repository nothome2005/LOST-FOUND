# Generates Material Maker .ptex graphs for baggage texture families.
# Run: python build_materials.py  (writes *.ptex next to this script)
# Then export with:
#   material_maker.exe --export-material --target Godot -o <out_dir> <ptex files>

import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
SIZE = 10  # 1024px


class Graph:
    def __init__(self, name):
        self.name = name
        self.nodes = []
        self.connections = []
        self._x = 0

    def node(self, name, type_, params=None, seed=None):
        n = {
            "name": name,
            "node_position": {"x": self._x * 180, "y": (len(self.nodes) % 7) * 140},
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
                "ao_light_affect": 1,
                "depth_scale": 1,
                "emission_energy": 1,
                "metallic": 1,
                "normal_scale": 1,
                "resolution": 1,
                "roughness": 1,
                "size": SIZE,
                "subsurf_scatter_strength": 0,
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


def grey(v):
    return {"a": 1, "b": v, "g": v, "r": v}


def ramp(g, name, lo, hi, _alias=None):
    """Colorize node mapping grayscale input through a grey ramp."""
    return g.node(
        name,
        "colorize",
        {
            "gradient": {
                "interpolation": 1,
                "points": [
                    {"a": 1, "b": lo, "g": lo, "pos": 0, "r": lo},
                    {"a": 1, "b": hi, "g": hi, "pos": 1, "r": hi},
                ],
                "type": "Gradient",
            }
        },
    )


def blend(g, name, mode, amount):
    # modes: 0 Normal, 2 Multiply, 3 Screen, 4 Overlay, 6 Soft Light
    return g.node(name, "blend2", {"amount": amount, "blend_type": mode})


def math(g, name, op, default_in2=None):
    # ops: 0 add, 1 subtract, 2 multiply, 14 max
    p = {"clamp": True, "default_in1": 0.0, "default_in2": 0.0, "op": op}
    if default_in2 is not None:
        p["default_in2"] = default_in2
    return g.node(name, "math", p)


def normal(g, name, strength):
    return g.node(
        name, "normal_map2", {"buffer": 1, "param2": 0, "size": SIZE, "strength": strength}
    )


def build_fabric():
    g = Graph("baggage_fabric")
    weave = g.node(
        "weave", "weave2",
        {"columns": 26, "rows": 26, "stitch": 1, "width_x": 0.88, "width_y": 0.88},
    )
    warp_noise = g.node(
        "warp_noise", "fbm4",
        {"folds": 0, "iterations": 3, "lacunarity": 2, "noise": 0,
         "persistence": 0.5, "scale_x": 7, "scale_y": 7}, seed=11,
    )
    warped = g.node("warped", "warp", {"amount": 0.012, "eps": 0.1, "epsilon": 0})
    g.link(weave, 0, warped, 0)
    g.link(warp_noise, 0, warped, 1)

    fiber = g.node(
        "fiber", "fbm4",
        {"folds": 0, "iterations": 3, "lacunarity": 2, "noise": 0,
         "persistence": 0.6, "scale_x": 96, "scale_y": 96}, seed=22,
    )
    tone = g.node(
        "tone", "perlin",
        {"iterations": 2, "persistence": 0.5, "scale_x": 13, "scale_y": 13}, seed=33,
    )
    dirt = g.node("dirt", "dirt", {"d_scale": 1.2, "param0": 0, "param1": 11}, seed=44)

    # height = weave * 0.75 + fiber * 0.25
    h1 = math(g, "h_weave", 2, 0.75)
    g.link(warped, 0, h1, 0)
    h2 = math(g, "h_fiber", 2, 0.25)
    g.link(fiber, 0, h2, 0)
    height = math(g, "height", 0)
    g.link(h1, 0, height, 0)
    g.link(h2, 0, height, 1)
    nm = normal(g, "normal", 1.15)
    g.link(height, 0, nm, 0)

    # albedo: threads lighter than gaps, per-thread tone variation, grime
    alb_base = ramp(g, "alb_base", 0.45, 0.95, "alb_base")
    g.link(warped, 0, alb_base, 0)
    tone_ramp = ramp(g, "tone_ramp", 0.88, 1.0, "tone_ramp")
    g.link(tone, 0, tone_ramp, 0)
    alb_toned = blend(g, "alb_toned", 2, 1.0)
    g.link(alb_base, 0, alb_toned, 0)
    g.link(tone_ramp, 0, alb_toned, 1)
    dirt_ramp = ramp(g, "dirt_ramp", 0.78, 1.0, "dirt_ramp")
    g.link(dirt, 0, dirt_ramp, 0)
    albedo = blend(g, "albedo", 2, 0.4)
    g.link(alb_toned, 0, albedo, 0)
    g.link(dirt_ramp, 0, albedo, 1)

    # roughness: gaps rougher than thread crowns, fiber breakup
    rough_base = ramp(g, "rough_base", 1.0, 0.86, "rough_base")
    g.link(warped, 0, rough_base, 0)
    fiber_ramp = ramp(g, "fiber_ramp", 0.9, 1.0, "fiber_ramp")
    g.link(fiber, 0, fiber_ramp, 0)
    roughness = blend(g, "roughness", 2, 0.35)
    g.link(rough_base, 0, roughness, 0)
    g.link(fiber_ramp, 0, roughness, 1)

    g.material()
    g.link(albedo, 0, "Material", 0)
    g.link(roughness, 0, "Material", 2)
    g.link(nm, 0, "Material", 4)
    g.save()


def build_leather():
    g = Graph("baggage_leather")
    vor = g.node(
        "grain_cells", "voronoi2",
        {"intensity": 0.7, "scale_x": 34, "scale_y": 34}, seed=101,
    )
    # Borders output is distance-to-crack (max ~0.5), scale it to full range
    borders_scaled = math(g, "borders_scaled", 2, 2.2)
    g.link(vor, 1, borders_scaled, 0)
    grain = ramp(g, "grain", 0.05, 1.0, "grain")
    g.link(borders_scaled, 0, grain, 0)

    wrinkles = g.node(
        "wrinkles", "fbm4",
        {"folds": 0.4, "iterations": 5, "lacunarity": 2, "noise": 0,
         "persistence": 0.55, "scale_x": 7, "scale_y": 7}, seed=102,
    )
    wrinkle_ramp = ramp(g, "wrinkle_ramp", 0.25, 0.75, "wrinkle_ramp")
    g.link(wrinkles, 0, wrinkle_ramp, 0)
    pores = g.node(
        "pores", "fbm4",
        {"folds": 0, "iterations": 2, "lacunarity": 2, "noise": 0,
         "persistence": 0.5, "scale_x": 130, "scale_y": 130}, seed=103,
    )
    scratches = g.node(
        "scratches", "scratches2",
        {"angle": -1, "layers": 3, "length": 0.18, "randomness": 0.5,
         "waviness": 0.4, "width": 0.25}, seed=104,
    )
    mottle = g.node(
        "mottle", "perlin",
        {"iterations": 4, "persistence": 0.6, "scale_x": 5, "scale_y": 5}, seed=105,
    )

    # height: pebbled grain + wrinkles + pores - scratches
    h_base = math(g, "h_base", 2, 0.75)
    g.link(grain, 0, h_base, 0)
    h_wrinkled = blend(g, "h_wrinkled", 4, 0.35)
    g.link(h_base, 0, h_wrinkled, 0)
    g.link(wrinkle_ramp, 0, h_wrinkled, 1)
    h_pores = math(g, "h_pores", 2, 0.08)
    g.link(pores, 0, h_pores, 0)
    h_pored = math(g, "h_pored", 0)
    g.link(h_wrinkled, 0, h_pored, 0)
    g.link(h_pores, 0, h_pored, 1)
    h_scr = math(g, "h_scr", 2, 0.18)
    g.link(scratches, 0, h_scr, 0)
    height = math(g, "height", 1)
    g.link(h_pored, 0, height, 0)
    g.link(h_scr, 0, height, 1)
    nm = normal(g, "normal", 1.0)
    g.link(height, 0, nm, 0)

    # albedo: grain shading + mottling, scuffed scratches lighter
    alb_base = ramp(g, "alb_base", 0.55, 0.95, "alb_base")
    g.link(height, 0, alb_base, 0)
    mottle_ramp = ramp(g, "mottle_ramp", 0.86, 1.0, "mottle_ramp")
    g.link(mottle, 0, mottle_ramp, 0)
    alb_mottled = blend(g, "alb_mottled", 2, 1.0)
    g.link(alb_base, 0, alb_mottled, 0)
    g.link(mottle_ramp, 0, alb_mottled, 1)
    scr_ramp = ramp(g, "scr_ramp", 0.0, 0.14, "scr_ramp")
    g.link(scratches, 0, scr_ramp, 0)
    albedo = blend(g, "albedo", 3, 0.7)
    g.link(alb_mottled, 0, albedo, 0)
    g.link(scr_ramp, 0, albedo, 1)

    # roughness: polished crowns, rough cracks and scratches
    rough_base = ramp(g, "rough_base", 1.0, 0.78, "rough_base")
    g.link(height, 0, rough_base, 0)
    scr_rough = math(g, "scr_rough", 2, 0.22)
    g.link(scratches, 0, scr_rough, 0)
    roughness = math(g, "roughness", 0)
    g.link(rough_base, 0, roughness, 0)
    g.link(scr_rough, 0, roughness, 1)

    g.material()
    g.link(albedo, 0, "Material", 0)
    g.link(roughness, 0, "Material", 2)
    g.link(nm, 0, "Material", 4)
    g.save()


def build_metal():
    g = Graph("baggage_metal")
    brushed = g.node(
        "brushed", "fbm4",
        {"folds": 0, "iterations": 4, "lacunarity": 2, "noise": 0,
         "persistence": 0.55, "scale_x": 3, "scale_y": 190}, seed=201,
    )
    fine = g.node(
        "fine", "fbm4",
        {"folds": 0, "iterations": 2, "lacunarity": 2, "noise": 0,
         "persistence": 0.5, "scale_x": 70, "scale_y": 70}, seed=202,
    )
    scratches = g.node(
        "scratches", "scratches2",
        {"angle": -1, "layers": 5, "length": 0.3, "randomness": 0.6,
         "waviness": 0.2, "width": 0.12}, seed=203,
    )
    smudges = g.node(
        "smudges", "perlin",
        {"iterations": 4, "persistence": 0.6, "scale_x": 3, "scale_y": 3}, seed=204,
    )

    # height: brushed streaks + fine grain - engraved scratches
    h_brush = math(g, "h_brush", 2, 0.5)
    g.link(brushed, 0, h_brush, 0)
    h_fine = math(g, "h_fine", 2, 0.1)
    g.link(fine, 0, h_fine, 0)
    h_base = math(g, "h_base", 0)
    g.link(h_brush, 0, h_base, 0)
    g.link(h_fine, 0, h_base, 1)
    h_scr = math(g, "h_scr", 2, 0.3)
    g.link(scratches, 0, h_scr, 0)
    height = math(g, "height", 1)
    g.link(h_base, 0, height, 0)
    g.link(h_scr, 0, height, 1)
    nm = normal(g, "normal", 0.6)
    g.link(height, 0, nm, 0)

    # albedo: subtle streak variation, scratches catch light
    alb_base = ramp(g, "alb_base", 0.82, 0.95, "alb_base")
    g.link(brushed, 0, alb_base, 0)
    scr_ramp = ramp(g, "scr_ramp", 0.0, 0.12, "scr_ramp")
    g.link(scratches, 0, scr_ramp, 0)
    albedo = blend(g, "albedo", 3, 0.8)
    g.link(alb_base, 0, albedo, 0)
    g.link(scr_ramp, 0, albedo, 1)

    # roughness: satin streaks + smudges + rough scratch grooves
    rough_base = ramp(g, "rough_base", 1.0, 0.72, "rough_base")
    g.link(brushed, 0, rough_base, 0)
    smudge_ramp = ramp(g, "smudge_ramp", 0.85, 1.0, "smudge_ramp")
    g.link(smudges, 0, smudge_ramp, 0)
    rough_smudged = blend(g, "rough_smudged", 2, 0.5)
    g.link(rough_base, 0, rough_smudged, 0)
    g.link(smudge_ramp, 0, rough_smudged, 1)
    scr_rough = math(g, "scr_rough", 2, 0.3)
    g.link(scratches, 0, scr_rough, 0)
    roughness = math(g, "roughness", 0)
    g.link(rough_smudged, 0, roughness, 0)
    g.link(scr_rough, 0, roughness, 1)

    g.material()
    g.link(albedo, 0, "Material", 0)
    g.link(roughness, 0, "Material", 2)
    g.link(nm, 0, "Material", 4)
    g.save()


def build_polymer():
    g = Graph("baggage_polymer")
    vor = g.node(
        "peel_cells", "voronoi2",
        {"intensity": 0.5, "scale_x": 72, "scale_y": 72}, seed=301,
    )
    peel = ramp(g, "peel", 0.45, 0.8, "peel")
    g.link(vor, 1, peel, 0)
    waviness = g.node(
        "waviness", "fbm4",
        {"folds": 0, "iterations": 3, "lacunarity": 2, "noise": 0,
         "persistence": 0.5, "scale_x": 30, "scale_y": 30}, seed=302,
    )
    wave_ramp = ramp(g, "wave_ramp", 0.35, 0.65, "wave_ramp")
    g.link(waviness, 0, wave_ramp, 0)
    micro = g.node(
        "micro", "fbm4",
        {"folds": 0, "iterations": 2, "lacunarity": 2, "noise": 0,
         "persistence": 0.5, "scale_x": 160, "scale_y": 160}, seed=303,
    )
    scratches = g.node(
        "scratches", "scratches2",
        {"angle": -1, "layers": 2, "length": 0.2, "randomness": 0.55,
         "waviness": 0.3, "width": 0.08}, seed=304,
    )

    # height: orange-peel bumps + micro texture - light scratches
    h_peel = blend(g, "h_peel", 4, 0.5)
    g.link(peel, 0, h_peel, 0)
    g.link(wave_ramp, 0, h_peel, 1)
    h_peeled = math(g, "h_peeled", 2, 0.7)
    g.link(h_peel, 0, h_peeled, 0)
    h_micro = math(g, "h_micro", 2, 0.12)
    g.link(micro, 0, h_micro, 0)
    h_base = math(g, "h_base", 0)
    g.link(h_peeled, 0, h_base, 0)
    g.link(h_micro, 0, h_base, 1)
    h_scr = math(g, "h_scr", 2, 0.2)
    g.link(scratches, 0, h_scr, 0)
    height = math(g, "height", 1)
    g.link(h_base, 0, height, 0)
    g.link(h_scr, 0, height, 1)
    nm = normal(g, "normal", 0.7)
    g.link(height, 0, nm, 0)

    # albedo: very subtle peel shading, faint scratch sheen
    alb_base = ramp(g, "alb_base", 0.78, 0.98, "alb_base")
    g.link(height, 0, alb_base, 0)
    scr_ramp = ramp(g, "scr_ramp", 0.0, 0.08, "scr_ramp")
    g.link(scratches, 0, scr_ramp, 0)
    albedo = blend(g, "albedo", 3, 0.7)
    g.link(alb_base, 0, albedo, 0)
    g.link(scr_ramp, 0, albedo, 1)

    # roughness: peel variation + scratch grooves
    rough_base = ramp(g, "rough_base", 1.0, 0.82, "rough_base")
    g.link(peel, 0, rough_base, 0)
    scr_rough = math(g, "scr_rough", 2, 0.2)
    g.link(scratches, 0, scr_rough, 0)
    roughness = math(g, "roughness", 0)
    g.link(rough_base, 0, roughness, 0)
    g.link(scr_rough, 0, roughness, 1)

    g.material()
    g.link(albedo, 0, "Material", 0)
    g.link(roughness, 0, "Material", 2)
    g.link(nm, 0, "Material", 4)
    g.save()


if __name__ == "__main__":
    build_fabric()
    build_leather()
    build_metal()
    build_polymer()