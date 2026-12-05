"""Generate a heavy forged M16 Navigation Bolt with machined threads and flowing red cloth ribbon (S.T.A.L.K.E.R.)."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import lathe, sweep_tube, torus
from modeling import build_asset, material


def build(root):
    steel = material("Bolt forged steel", "869096", 0.34, 0.84)
    dark_thread = material("Bolt oxidized thread", "545C60", 0.48, 0.72)
    red_cloth = material("Bolt red cloth", "CC2C2A", 0.84, 0.0)
    red_knot = material("Bolt red cloth deep", "A3201F", 0.88, 0.0)

    cz = 0.0175  # Resting flat along X

    # Chamfered 6-sided industrial hex head + integral flanged washer collar
    head_prof = [
        (0.0, -0.050), (0.0155, -0.050), (0.0185, -0.0475),
        (0.0185, -0.0345), (0.0155, -0.032), (0.0, -0.032),
    ]
    lathe("HexHead", head_prof, steel, root, pos=(0.0, 0.0, cz), segments=6, axis="X", split_angle=25.0)
    # Integral circular washer flange under hex head
    washer_prof = [(0.0, -0.033), (0.0165, -0.033), (0.0165, -0.0295), (0.0105, -0.0295)]
    lathe("WasherFlange", washer_prof, steel, root, pos=(0.0, 0.0, cz), segments=24, axis="X")

    # Smooth shank neck under washer + ribbed machined screw threads + beveled bolt tip
    shank_prof = [(0.0, -0.030), (0.0098, -0.030), (0.0098, -0.004)]
    # 13 crisp machined screw thread ridges along shank from x = -0.004 to +0.046
    for i in range(13):
        x0 = -0.004 + i * 0.0038
        shank_prof.append((0.0084, x0 + 0.0008))
        shank_prof.append((0.0102, x0 + 0.0019))
        shank_prof.append((0.0084, x0 + 0.0030))
    shank_prof.extend([(0.0086, 0.048), (0.0065, 0.052), (0.0, 0.052)])
    lathe("ThreadedShank", shank_prof, dark_thread, root, pos=(0.0, 0.0, cz), segments=22, axis="X", split_angle=35.0)

    # Tied red cloth strip wrapped snugly around the smooth neck with a thick fabric knot
    torus("ClothWrap", (-0.019, 0.0, cz), 0.0106, 0.0036, red_cloth, root, major_seg=22, minor_seg=10, axis="X")
    torus("ClothWrap2", (-0.014, 0.0, cz), 0.0104, 0.0032, red_knot, root, major_seg=22, minor_seg=10, axis="X")
    # Knot bulge on top-side
    lathe("ClothKnot", [(0.0, 0.0), (0.0055, 0.0), (0.0072, 0.004), (0.0062, 0.009), (0.0, 0.010)],
          red_knot, root, pos=(-0.017, 0.011, cz), segments=14, axis="Y")

    # Two organically flowing draped fluttering cloth ribbon tails (flattened swept curves!)
    tail_a = [
        (-0.018, 0.014, cz),
        (-0.022, 0.028, cz - 0.003),
        (-0.016, 0.044, cz - 0.009),
        (-0.024, 0.058, cz - 0.013),
        (-0.019, 0.068, cz - 0.014),
    ]
    sweep_tube("RibbonTailA", tail_a, [0.0055, 0.0068, 0.0072, 0.0066, 0.0052],
               red_cloth, root, sides=10, scale_y=0.22, twist=0.35)

    tail_b = [
        (-0.014, 0.013, cz - 0.002),
        (-0.004, 0.027, cz - 0.006),
        (0.006, 0.041, cz - 0.011),
        (0.014, 0.052, cz - 0.014),
    ]
    sweep_tube("RibbonTailB", tail_b, [0.0050, 0.0062, 0.0065, 0.0048],
               red_cloth, root, sides=10, scale_y=0.22, twist=-0.28)


build_asset(source, build)
