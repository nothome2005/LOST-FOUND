"""Build a three-metre galvanized roadside guardrail section."""
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material, mesh


def build_guardrail(root):
    steel = material("Oxidized galvanized rail", "8E9290", 0.57, 0.52)
    edge = material("Bright bolt heads", "B9BDB2", 0.47, 0.61)
    charcoal = material("Guardrail post", "616962", 0.68, 0.45)
    reflector = material("Reflective amber", "C8882C", 0.41, 0.15)

    profile = [(-0.148, 0.00), (-0.115, -0.029), (-0.061, -0.037), (0, -0.004),
               (0.061, -0.037), (0.115, -0.029), (0.148, 0.00)]
    vertices = [(x, y, 0.67 + z) for x in (-1.5, 1.5) for z, y in profile]
    faces = [(i, i + 7, i + 8, i + 1) for i in range(6)]
    rail = mesh("Corrugated profile", vertices, faces, steel, (0, 0, 0), root)
    thickness = rail.modifiers.new("Rolled steel thickness", "SOLIDIFY")
    thickness.thickness = 0.015
    for x in (-1.12, 1.12):
        box("Base foot", (x, 0.10, 0.06), (0.27, 0.27, 0.12), charcoal, root, bevel=0.012)
        box("Post", (x, 0.10, 0.42), (0.082, 0.106, 0.80), charcoal, root)
        box("Spacer", (x, 0.045, 0.67), (0.11, 0.12, 0.12), steel, root)
        for z in (0.615, 0.725):
            cylinder("Bolt", (x, -0.044, z), 0.015, 0.020, edge, root, sides=6, axis="Y")
    box("Reflector frame", (1.12, -0.041, 0.81), (0.13, 0.026, 0.075), charcoal, root)
    box("Reflector", (1.12, -0.058, 0.81), (0.105, 0.013, 0.046), reflector, root)


build_asset(source, build_guardrail)
