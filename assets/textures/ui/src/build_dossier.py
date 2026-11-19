"""Author the warm night-shift dossier textures for the pause menu UI.

Generates Material Maker graphs:
  - dark_cardboard.ptex  (warm kraft binder board with visible fiber streaks)
  - dark_paper.ptex      (aged dark manila paper, mottled with fine grain)

Run:
  python assets/textures/ui/src/build_dossier.py
Exports via Material Maker CLI:
  material_maker.exe --export-material --target Godot -o assets/textures/ui <ptex>
"""

import json
import os
import subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.abspath(os.path.join(HERE, ".."))
MATERIAL_MAKER = r"G:\_Programs\material_maker_1_8_windows\material_maker.exe"
SIZE = 10  # 1024 px

OP_ADD = 0
OP_SUB = 1
OP_MUL = 2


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
        name,
        "fbm4",
        {
            "folds": 0,
            "iterations": iterations,
            "lacunarity": 2,
            "noise": 2,
            "persistence": persistence,
            "scale_x": scale_x,
            "scale_y": scale_y,
        },
        seed=seed,
    )


def finish(g, albedo, height, rough_lo, rough_hi, ao_lo, normal_strength):
    normal = normal_map(g, "normal", height, strength=normal_strength)
    roughness = remap(g, "roughness", height, 0.0, 1.0, rough_lo, rough_hi)
    occlusion = remap(g, "occlusion", height, 0.0, 1.0, ao_lo, 1.0)
    metallic = uniform(g, "metallic", "#000000")
    g.material()
    g.link(albedo, 0, "Material", 0)
    g.link(metallic, 0, "Material", 1)
    g.link(roughness, 0, "Material", 2)
    g.link(normal, 0, "Material", 4)
    g.link(occlusion, 0, "Material", 5)
    g.link(height, 0, "Material", 6)
    return g.save()


def build_dark_cardboard():
    """Warm kraft binder board: broad density waves, pressed fiber streaks, speckle."""
    g = Graph("dark_cardboard")

    mottle = fbm(g, "mottle", 701, 2, 2, iterations=2, persistence=0.5)
    streak_h = fbm(g, "streak_h", 702, 3, 22, iterations=3, persistence=0.55)
    streak_v = fbm(g, "streak_v", 703, 20, 3, iterations=2, persistence=0.45)
    speckle = fbm(g, "speckle", 704, 48, 48, iterations=2, persistence=0.6)

    h_mottle = math(g, "h_mottle", OP_MUL, mottle, default_b=0.42)
    h_sh = math(g, "h_sh", OP_MUL, streak_h, default_b=0.34)
    h_sv = math(g, "h_sv", OP_MUL, streak_v, default_b=0.14)
    h_sp = math(g, "h_sp", OP_MUL, speckle, default_b=0.10)
    h_a = math(g, "h_a", OP_ADD, h_mottle, h_sh)
    h_b = math(g, "h_b", OP_ADD, h_sv, h_sp)
    height = math(g, "height", OP_ADD, h_a, h_b)

    albedo = colorize(
        g, "albedo",
        [
            (0.00, "#2c2013"),
            (0.35, "#3a2b1a"),
            (0.70, "#4a3822"),
            (1.00, "#5c462c"),
        ],
    )
    g.link(height, 0, albedo, 0)
    return finish(g, albedo, height, 0.95, 0.86, 0.82, 0.45)


def build_dark_paper():
    """Aged dark manila sheet: soft mottling, laid fibers, faint pulp speckle."""
    g = Graph("dark_paper")

    mottle = fbm(g, "paper_mottle", 601, 3, 3, iterations=3, persistence=0.5)
    fiber = fbm(g, "paper_fiber", 602, 40, 5, iterations=3, persistence=0.5)
    grain = fbm(g, "paper_grain", 603, 72, 72, iterations=2, persistence=0.55)
    stain = fbm(g, "paper_stain", 604, 2, 2, iterations=2, persistence=0.4)

    h_m = math(g, "h_mottle", OP_MUL, mottle, default_b=0.40)
    h_f = math(g, "h_fiber", OP_MUL, fiber, default_b=0.26)
    h_g = math(g, "h_grain", OP_MUL, grain, default_b=0.16)
    h_s = math(g, "h_stain", OP_MUL, stain, default_b=0.18)
    h_a = math(g, "h_step", OP_ADD, h_m, h_f)
    h_b = math(g, "h_step2", OP_ADD, h_g, h_s)
    height = math(g, "height", OP_ADD, h_a, h_b)

    albedo = colorize(
        g, "albedo",
        [
            (0.00, "#2e2318"),
            (0.40, "#3b2d1e"),
            (0.75, "#483823"),
            (1.00, "#57452c"),
        ],
    )
    g.link(height, 0, albedo, 0)
    return finish(g, albedo, height, 0.96, 0.90, 0.88, 0.25)


if __name__ == "__main__":
    paths = [build_dark_cardboard(), build_dark_paper()]
    if os.path.exists(MATERIAL_MAKER):
        print("Exporting via Material Maker CLI...")
        cmd = [
            MATERIAL_MAKER,
            "--export-material",
            "--target", "Godot",
            "-o", OUT_DIR,
        ] + paths
        ret = subprocess.call(cmd)
        print("Material Maker exited with code:", ret)
    else:
        print(f"Warning: Material Maker not found at {MATERIAL_MAKER}")