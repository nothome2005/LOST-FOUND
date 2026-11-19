"""Author smooth, cinematic dark archival cardboard texture for the pause menu UI.

Generates Material Maker graph:
  - dark_cardboard.ptex  (smooth, heavy dark pressed binder board with broad fiber streaks)

Run:
  python assets/textures/ui/src/build_cardboard.py
Then export via Material Maker CLI:
  material_maker.exe --export-material --target Godot -o assets/textures/ui <ptex files>
"""

import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.abspath(os.path.join(HERE, ".."))
MATERIAL_MAKER = r"G:\_Programs\material_maker_1_8_windows\material_maker.exe"
SIZE = 10  # 1024 px

OP_ADD = 0
OP_SUB = 1
OP_MUL = 2

BLEND_NORMAL = 0
BLEND_MULTIPLY = 2
BLEND_SCREEN = 3
BLEND_OVERLAY = 4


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
        return path


def color(hex_value):
    value = hex_value.lstrip("#")
    return {
        "a": 1,
        "r": int(value[0:2], 16) / 255.0,
        "g": int(value[2:4], 16) / 255.0,
        "b": int(value[4:6], 16) / 255.0,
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
    t = math(g, name + "_shift", OP_SUB, field, default_b=in_lo)
    t = math(g, name + "_norm", OP_MUL, t, default_b=1.0 / (in_hi - in_lo))
    t = math(g, name + "_scale", OP_MUL, t, default_b=out_hi - out_lo)
    return math(g, name, OP_ADD, t, default_b=out_lo)


def uniform(g, name, hex_value):
    return g.node(name, "uniform", {"color": color(hex_value)})


def normal_map(g, name, height, strength):
    node = g.node(
        name, "normal_map2", {"buffer": 1, "param2": 0, "size": SIZE, "strength": strength}
    )
    g.link(height, 0, node, 0)
    return node


def fbm(g, name, seed, scale_x, scale_y, iterations=3, persistence=0.5):
    return g.node(
        name, "fbm4",
        {
            "folds": 0,
            "iterations": iterations,
            "lacunarity": 2,
            "noise": 2,  # Simplex
            "persistence": persistence,
            "scale_x": scale_x,
            "scale_y": scale_y,
        },
        seed=seed,
    )


def build_dark_cardboard():
    """Smooth, elegant dark archival pressboard.
    Uses macro density waves and gentle horizontal grain without harsh pixel noise.
    """
    g = Graph("dark_cardboard")

    # 1. Broad paper density mottling (macro waves)
    mottle = fbm(g, "mottle", 701, scale_x=2, scale_y=2, iterations=2, persistence=0.45)

    # 2. Smooth horizontal press grain
    grain_h = fbm(g, "grain_h", 702, scale_x=2, scale_y=18, iterations=3, persistence=0.5)

    # 3. Very subtle cross texture
    grain_v = fbm(g, "grain_v", 703, scale_x=14, scale_y=2, iterations=2, persistence=0.4)

    # Height: soft smooth composition
    h_mottle = math(g, "h_mottle", OP_MUL, mottle, default_b=0.45)
    h_gh = math(g, "h_gh", OP_MUL, grain_h, default_b=0.40)
    h_gv = math(g, "h_gv", OP_MUL, grain_v, default_b=0.15)

    h_step = math(g, "h_step", OP_ADD, h_mottle, h_gh)
    height = math(g, "height", OP_ADD, h_step, h_gv)

    # Gentle, soft normal map (no harsh bumpiness)
    normal = normal_map(g, "normal", height, strength=0.3)

    # Albedo: Deep dark warm kraft pressboard.
    # Elegant, atmospheric dark binder tone with subtle warm nuances
    albedo = colorize(
        g, "albedo",
        [
            (0.00, "#1A1714"),  # Deep shaded tone
            (0.35, "#221E19"),  # Main dark pressboard
            (0.70, "#2A241F"),  # Subtle fiber tone
            (1.00, "#332C25"),  # Soft warm highlight
        ],
    )
    g.link(height, 0, albedo, 0)

    roughness = remap(g, "roughness", height, 0.0, 1.0, 0.94, 0.88)
    occlusion = remap(g, "occlusion", height, 0.0, 1.0, 0.85, 1.0)
    metallic = uniform(g, "metallic", "#000000")

    g.material()
    g.link(albedo, 0, "Material", 0)
    g.link(metallic, 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(occlusion, 0, "Material", 5)
    g.link(height, 0, "Material", 6)
    return g.save()


if __name__ == "__main__":
    ptex = build_dark_cardboard()

    if os.path.exists(MATERIAL_MAKER):
        print("Exporting via Material Maker CLI...")
        cmd = [
            MATERIAL_MAKER,
            "--export-material",
            "--target", "Godot",
            "-o", OUT_DIR,
            ptex,
        ]
        ret = subprocess.call(cmd)
        print("Material Maker exited with code:", ret)
    else:
        print(f"Warning: Material Maker not found at {MATERIAL_MAKER}")
