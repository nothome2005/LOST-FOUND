"""Generate a miniature Portal Device (Portal Easter egg) for suitcase inspection."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material, sphere, tube


def build(root):
    white_shell = material("Portal shell white", "E8ECEF", 0.30, 0.10)
    dark_body = material("Portal dark frame", "1F2428", 0.50, 0.45)
    cyan_core = material("Portal cyan energy", "00E5FF", 0.18, 0.0, emission=1.8)

    # Rear curved shell & dark core chamber
    sphere("RearShell", (-0.035, 0, 0.040), (0.095, 0.072, 0.068), white_shell, root, segments=16, belts=8)
    cylinder("CoreChamber", (0.015, 0, 0.038), 0.026, 0.068, dark_body, root, sides=16, axis="X")
    cylinder("EnergyWindow", (0.015, 0, 0.044), 0.016, 0.044, cyan_core, root, sides=12, axis="X")

    # Front barrel & glowing emitter ring
    cylinder("FrontBarrel", (0.065, 0, 0.038), 0.022, 0.042, dark_body, root, sides=16, axis="X")
    cylinder("EmitterGlow", (0.088, 0, 0.038), 0.014, 0.008, cyan_core, root, sides=14, axis="X")

    # 3 characteristic emitter prongs around the front barrel
    for ang in (0.0, 2.094, 4.188):
        py = math.cos(ang) * 0.028
        pz = 0.038 + math.sin(ang) * 0.028
        tube("Prong", [(0.062, py * 0.8, 0.038 + (pz - 0.038) * 0.8), (0.092, py, pz), (0.106, py * 0.65, 0.038 + (pz - 0.038) * 0.65)], 0.0035, dark_body, root, sides=6)

    # Side grip handle
    box("GripHandle", (-0.010, 0.036, 0.036), (0.045, 0.012, 0.016), dark_body, root, bevel=0.003)


build_asset(source, build)
