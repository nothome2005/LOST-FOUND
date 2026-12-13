"""Generate a heavy forged M16 Navigation Bolt with machined threads and flowing red cloth ribbon (S.T.A.L.K.E.R.)."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import lathe, loft, torus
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

    # Two thin folded strips with closed hems and uneven, split selvage.
    for side in (-1, 1):
        sections = []
        for i in range(25):
            t = i / 24
            phase = 2 * math.pi * t
            x = -17 + (31 * t + 2 * math.sin(phase) if side > 0 else -6 * t - 3 * math.sin(1.4 * phase))
            y = 15 + (38 if side > 0 else 52) * t
            z = 2.0 + 15 * (1 - t) ** 2 + 2 * math.sin(phase) ** 2
            width = 3.2 + 3.5 * math.sin(math.pi * t) ** 0.7 + 1.3 * t
            ring = []
            for face in (1, -1):
                for k in range(9):
                    u = (k - 4) * face / 4
                    fold = math.sin(5 * u + phase) * (1.15 - 0.65 * t)
                    twist = side * u * (1.1 + 2.1 * math.sin(phase)) * (1 - t)
                    fringe = (0, 1, 0, 2, 4, 1, 0, 1, 0)[k if face > 0 else 8 - k]
                    ring.append(((x + u * width) / 1000,
                                 (y - fringe * t ** 8 - u * t) / 1000,
                                 (z + fold + twist + face * 0.32) / 1000))
            sections.append(ring)
        loft(f"RibbonTail_{side}", sections, red_cloth, root, split_angle=65)


build_asset(source, build)
