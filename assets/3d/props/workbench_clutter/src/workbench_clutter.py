"""Generate workbench tool cup and magnifying glass clutter in Blender."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, box, cylinder, material


def build_workbench_clutter(root):
    brass = material("CupBrass", "A68344", 0.42, 0.55)
    dark = material("ToolSteel", "3A3C38", 0.48, 0.55)
    chrome = material("ChromeShaft", "B8BBB3", 0.28, 0.80)
    glass = material("MagnifierLens", "CDE5EC", 0.12, 0.05)
    wood = material("HandleWood", "7A5233", 0.72)
    red = material("DriverRed", "B83F31", 0.55)
    yellow = material("PencilYellow", "DFAA3A", 0.65)
    teal = material("DriverTeal", "4A7E86", 0.55)

    # Tool cup on right (+0.07)
    cx, cy = 0.07, -0.02
    cylinder("CupBody", (cx, cy, 0.048), 0.036, 0.096, brass, root, sides=14, upper=0.040)
    cylinder("CupInterior", (cx, cy, 0.092), 0.033, 0.010, dark, root, sides=14)

    # Pencils & screwdrivers sticking out of cup
    tools = [
        ((cx - 0.010, cy + 0.008, 0.095), (0.18, -0.10, 0.0), 0.004, 0.12, yellow),
        ((cx + 0.012, cy + 0.004, 0.092), (-0.15, 0.14, 0.0), 0.004, 0.115, yellow),
        ((cx - 0.004, cy - 0.012, 0.098), (-0.22, -0.08, 0.0), 0.006, 0.13, red),
        ((cx + 0.008, cy - 0.006, 0.095), (0.14, 0.20, 0.0), 0.006, 0.125, teal),
    ]
    for idx, (pos, rot, r, h, mat) in enumerate(tools):
        t = cylinder(f"Tool{idx:02d}", pos, r, h, mat, root, sides=8)
        t.rotation_euler = rot

    # Retro magnifying glass resting flat on left (-0.06, +0.02)
    mx, my = -0.06, 0.02
    cylinder("MagRim", (mx, my, 0.008), 0.044, 0.012, dark, root, sides=18)
    cylinder("MagGlass", (mx, my, 0.008), 0.037, 0.006, glass, root, sides=16)
    h = cylinder("MagHandle", (mx - 0.055, my + 0.055, 0.008), 0.009, 0.088, wood, root, sides=10, axis="Y")
    h.rotation_euler.z = math.radians(-45.0)
    f = cylinder("MagFerrule", (mx - 0.032, my + 0.032, 0.008), 0.011, 0.020, brass, root, sides=10, axis="Y")
    f.rotation_euler.z = math.radians(-45.0)


build_asset(source, build_workbench_clutter)
