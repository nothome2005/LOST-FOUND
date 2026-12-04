"""Generate wheeled leather workshop stool in Blender."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, box, cylinder, material, sphere, tube


def build_workshop_stool(root):
    steel = material("StoolSteel", "434643", 0.50, 0.45)
    chrome = material("StoolChrome", "A5A8A2", 0.32, 0.72)
    rubber = material("CasterRubber", "262624", 0.85)
    leather = material("StoolLeather", "8F4A33", 0.62)
    leather_trim = material("StoolTrim", "743925", 0.68)

    # 5-star caster base
    cylinder("CenterHub", (0, 0, 0.085), 0.038, 0.055, steel, root, sides=14)
    for i in range(5):
        ang = i * math.tau / 5.0
        ca, sa = math.cos(ang), math.sin(ang)
        leg_end = (ca * 0.21, sa * 0.21, 0.055)
        tube(f"StarLeg{i:02d}", [(ca * 0.025, sa * 0.025, 0.088), leg_end], 0.013, steel, root, sides=6)
        cylinder(f"CasterStem{i:02d}", (ca * 0.21, sa * 0.21, 0.040), 0.010, 0.022, steel, root, sides=8)
        w = cylinder(f"CasterWheel{i:02d}", (ca * 0.21, sa * 0.21, 0.021), 0.021, 0.018, rubber, root, sides=12, axis="X")
        w.rotation_euler.z = ang

    # Central telescopic column + footrest ring
    cylinder("LowerColumn", (0, 0, 0.20), 0.024, 0.22, steel, root, sides=14)
    cylinder("ChromeShaft", (0, 0, 0.36), 0.017, 0.16, chrome, root, sides=14)
    ring_pts = [(math.cos(i * math.tau / 18.0) * 0.155, math.sin(i * math.tau / 18.0) * 0.155, 0.21) for i in range(18)]
    tube("FootrestRing", ring_pts, 0.009, chrome, root, sides=6, closed=True)
    for i in range(3):
        ang = i * math.tau / 3.0
        tube(f"RingSpoke{i:02d}", [(0, 0, 0.21), (math.cos(ang) * 0.155, math.sin(ang) * 0.155, 0.21)], 0.007, steel, root, sides=5)

    # Seat plate + plump leather cushion
    cylinder("SeatPan", (0, 0, 0.445), 0.155, 0.016, steel, root, sides=20)
    cylinder("CushionWall", (0, 0, 0.488), 0.175, 0.072, leather_trim, root, sides=24, upper=0.172)
    sphere("CushionCrown", (0, 0, 0.515), (0.345, 0.345, 0.056), leather, root, segments=20, belts=6)
    box("HeightLever", (0.09, 0.0, 0.432), (0.09, 0.016, 0.010), steel, root, bevel=0.002)


build_asset(source, build_workshop_stool)
