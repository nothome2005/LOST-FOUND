"""Author the AN-225 Material Maker graphs and export their PBR maps.

Run: python build_aircraft_materials.py  (writes *.ptex next to this script)
Then export with the Material Maker CLI:
  material_maker.exe --export-material --target Godot -o assets/textures/aircraft *.ptex

The maps are sampled triplanar in world/object space by hangar_surface.gdshader,
so the generated meshes do not need UV maps.
"""

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "world", "src"))

from build_yard_materials import (
    BLEND_MULTIPLY,
    BLEND_NORMAL,
    BLEND_SCREEN,
    OP_ADD,
    OP_MUL,
    OP_SUB,
    blend,
    colorize,
    fbm,
    math,
    normal_map,
    perlin,
    remap,
    scratches,
    uniform,
)

SIZE_PAINT = 11
SIZE_SMALL = 10


class AircraftGraph:
    """Minimal Material Maker graph writer that saves next to this script."""

    def __init__(self, name, size):
        self.name = name
        self.size = size
        self.nodes = []
        self.connections = []
        self._x = 0

    def node(self, name, type_, params=None, seed=None):
        item = {
            "name": name,
            "node_position": {"x": self._x * 180, "y": (len(self.nodes) % 9) * 140},
            "parameters": params or {},
            "type": type_,
        }
        if seed is not None:
            item["seed_int"] = seed
        self.nodes.append(item)
        self._x += 1
        return name

    def link(self, src, sport, dst, dport):
        self.connections.append(
            {"from": src, "from_port": sport, "to": dst, "to_port": dport}
        )

    def material(self):
        return self.node(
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
                "size": self.size,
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


def rivets(g, name, seed, density=380.0):
    """Small speckled pits suggesting flush rivet rows."""
    src = fbm(g, name + "_src", seed, density, density, iterations=2, persistence=0.6)
    return remap(g, name, src, 0.71, 0.79, 0.0, 0.55)


def build_paint():
    g = AircraftGraph("aircraft_paint", SIZE_PAINT)

    tone = perlin(g, "tone", 601, 3.0, 3.0, iterations=4, persistence=0.6)
    micro = fbm(g, "micro", 603, 260, 260, iterations=2, persistence=0.5)
    rivet = rivets(g, "rivets", 604)
    streak_src = fbm(g, "streak_src", 605, 3.5, 24.0, iterations=4, persistence=0.55)
    streaks = remap(g, "streaks", streak_src, 0.62, 0.80, 0.0, 0.22)
    dirt_src = fbm(g, "dirt_src", 606, 5.0, 5.0, iterations=4, persistence=0.6)
    dirt = remap(g, "dirt", dirt_src, 0.62, 0.78, 0.0, 0.20)
    scuff_src = scratches(g, "scuff_src", 607, length=0.55, width=0.010)
    scuffs = remap(g, "scuffs", scuff_src, 0.03, 0.11, 0.0, 0.30)

    tone_norm = remap(g, "tone_norm", tone, 0.20, 0.80)

    paint = colorize(g, "paint", [
        (0.0, "#dfe2dd"),
        (0.5, "#eef0eb"),
        (1.0, "#fbfcf7"),
    ])
    g.link(tone_norm, 0, paint, 0)

    roughness = remap(g, "rough_base", tone_norm, 0.0, 1.0, 0.36, 0.46)
    roughness = math(g, "rough_dirt", OP_ADD, roughness,
                     math(g, "rough_dirt_w", OP_MUL, dirt, default_b=0.12))
    roughness = math(g, "rough_streaks", OP_ADD, roughness,
                     math(g, "rough_streaks_w", OP_MUL, streaks, default_b=0.08))
    roughness = math(g, "rough_scuffs", OP_SUB, roughness,
                     math(g, "rough_scuffs_w", OP_MUL, scuffs, default_b=0.10))

    height = math(g, "h_micro", OP_MUL, micro, default_b=0.010)
    height = math(g, "h_base", OP_ADD, height, default_b=0.45)
    h_rivet = math(g, "h_rivet", OP_MUL, rivet, default_b=0.05)
    height = math(g, "h_1", OP_SUB, height, h_rivet)
    h_scuff = math(g, "h_scuff", OP_MUL, scuffs, default_b=0.04)
    height = math(g, "h_2", OP_SUB, height, h_scuff)
    normal = normal_map(g, "normal", height, 0.5)

    ao_rivet = math(g, "ao_rivet", OP_MUL, rivet, default_b=0.10)
    ao_dirt = math(g, "ao_dirt", OP_MUL, dirt, default_b=0.08)
    occlusion = math(g, "occlusion", OP_ADD, ao_rivet, ao_dirt)
    occlusion = math(g, "occlusion_inv", OP_SUB, None, occlusion, default_a=1.0)

    g.material()
    g.link(paint, 0, "Material", 0)
    g.link(uniform(g, "metallic", "#141414"), 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(occlusion, 0, "Material", 5)
    g.link(height, 0, "Material", 6)
    g.save()


def build_metal():
    g = AircraftGraph("aircraft_metal", SIZE_SMALL)

    tone = perlin(g, "tone", 701, 4.0, 4.0, iterations=4, persistence=0.55)
    brushed_src = fbm(g, "brushed_src", 702, 140.0, 3.0, iterations=3, persistence=0.5)
    brushed = remap(g, "brushed", brushed_src, 0.30, 0.70)
    scuff_src = scratches(g, "scuff_src", 703, length=0.65, width=0.012)
    scuffs = remap(g, "scuffs", scuff_src, 0.03, 0.11, 0.0, 0.30)
    dirt_src = fbm(g, "dirt_src", 704, 6.0, 6.0, iterations=4, persistence=0.6)
    dirt = remap(g, "dirt", dirt_src, 0.63, 0.76, 0.0, 0.25)

    tone_mix = math(g, "tone_mix", OP_MUL, tone, default_b=0.35)
    tone_mix = math(g, "tone_mix2", OP_ADD, tone_mix,
                    math(g, "brushed_w", OP_MUL, brushed, default_b=0.25))
    tone_norm = remap(g, "tone_norm", tone_mix, 0.15, 0.55)

    metal = colorize(g, "metal", [
        (0.0, "#9ca2a6"),
        (0.5, "#b6bcc0"),
        (1.0, "#d5dadd"),
    ])
    g.link(tone_norm, 0, metal, 0)

    roughness = remap(g, "rough_base", tone_norm, 0.0, 1.0, 0.28, 0.42)
    roughness = math(g, "rough_dirt", OP_ADD, roughness,
                     math(g, "rough_dirt_w", OP_MUL, dirt, default_b=0.16))
    roughness = math(g, "rough_scuffs", OP_ADD, roughness,
                     math(g, "rough_scuffs_w", OP_MUL, scuffs, default_b=0.06))

    height = math(g, "h_brushed", OP_MUL, brushed, default_b=0.02)
    height = math(g, "h_base", OP_ADD, height, default_b=0.45)
    h_scuff = math(g, "h_scuff", OP_MUL, scuffs, default_b=0.05)
    height = math(g, "h_1", OP_SUB, height, h_scuff)
    normal = normal_map(g, "normal", height, 0.5)

    ao_dirt = math(g, "ao_dirt", OP_MUL, dirt, default_b=0.06)
    occlusion = math(g, "occlusion", OP_SUB, None, ao_dirt, default_a=1.0)

    g.material()
    g.link(metal, 0, "Material", 0)
    g.link(uniform(g, "metallic", "#c8c8c8"), 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(occlusion, 0, "Material", 5)
    g.link(height, 0, "Material", 6)
    g.save()


def build_interior():
    g = AircraftGraph("aircraft_interior", SIZE_SMALL)

    tone = perlin(g, "tone", 801, 4.0, 4.0, iterations=4, persistence=0.6)
    grain = fbm(g, "grain", 802, 150, 150, iterations=3, persistence=0.5)
    dirt_src = fbm(g, "dirt_src", 803, 6.0, 6.0, iterations=5, persistence=0.6)
    dirt = remap(g, "dirt", dirt_src, 0.58, 0.75, 0.0, 0.45)
    scuff_src = scratches(g, "scuff_src", 804, length=0.5, width=0.02)
    scuffs = remap(g, "scuffs", scuff_src, 0.02, 0.10, 0.0, 0.32)
    stain_src = fbm(g, "stain_src", 805, 8.0, 4.0, iterations=4, persistence=0.6)
    stains = remap(g, "stains", stain_src, 0.62, 0.76, 0.0, 0.25)

    tone_w = math(g, "tone_w", OP_MUL, tone, default_b=0.3)
    grain_w = math(g, "grain_w", OP_MUL, grain, default_b=0.12)
    tone_mix = math(g, "tone_mix", OP_ADD, tone_w, grain_w)
    tone_norm = remap(g, "tone_norm", tone_mix, 0.15, 0.48)

    lining = colorize(g, "lining", [
        (0.0, "#777d73"),
        (0.5, "#888e83"),
        (1.0, "#9ba196"),
    ])
    g.link(tone_norm, 0, lining, 0)

    roughness = remap(g, "rough_base", tone_norm, 0.0, 1.0, 0.68, 0.84)
    roughness = math(g, "rough_dirt", OP_ADD, roughness,
                     math(g, "rough_dirt_w", OP_MUL, dirt, default_b=0.08))
    roughness = math(g, "rough_scuffs", OP_SUB, roughness,
                     math(g, "rough_scuffs_w", OP_MUL, scuffs, default_b=0.06))

    height = math(g, "h_grain", OP_MUL, grain, default_b=0.02)
    height = math(g, "h_base", OP_ADD, height, default_b=0.45)
    h_scuff = math(g, "h_scuff", OP_MUL, scuffs, default_b=0.04)
    height = math(g, "h_1", OP_SUB, height, h_scuff)
    normal = normal_map(g, "normal", height, 0.6)

    ao_dirt = math(g, "ao_dirt", OP_MUL, dirt, default_b=0.12)
    ao_stain = math(g, "ao_stain", OP_MUL, stains, default_b=0.08)
    occlusion = math(g, "occlusion", OP_ADD, ao_dirt, ao_stain)
    occlusion = math(g, "occlusion_inv", OP_SUB, None, occlusion, default_a=1.0)

    g.material()
    g.link(lining, 0, "Material", 0)
    g.link(uniform(g, "metallic", "#333333"), 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(occlusion, 0, "Material", 5)
    g.link(height, 0, "Material", 6)
    g.save()


if __name__ == "__main__":
    build_paint()
    build_metal()
    build_interior()
