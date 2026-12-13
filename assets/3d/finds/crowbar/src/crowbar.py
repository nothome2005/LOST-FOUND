"""Generate a forged octagonal Red Crowbar with split nail-puller claw (Half-Life Easter egg)."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import extrude_poly, lathe, loft
from modeling import build_asset, material


def build(root):
    red_paint = material("Crowbar crimson", "C6281C", 0.38, 0.30, coat=0.25)
    steel_forged = material("Crowbar forged steel", "A6B0B6", 0.28, 0.85)
    tag_orange = material("Black Mesa tag", "EB9824", 0.42, 0.12)
    dark_stripe = material("Black Mesa ink", "1E2226", 0.60, 0.10)

    # Dimensions in millimetres. The arc tangent defines the frame of each
    # section, keeping the forged flats continuous around the entire return.
    cz = 0.0076
    def section(x, y, angle, width, height):
        ring = []
        for j in range(8):
            a = (j + 0.5) * math.pi / 4
            for b in (a - 0.072, a + 0.072):
                d = width * math.cos(b)
                ring.append(((x - d * math.sin(angle)) / 1000,
                             (y + d * math.cos(angle)) / 1000,
                             cz + height * math.sin(b) / 1000))
        return ring

    shaft = [section(x, 0, 0, w, h) for x, w, h in
             [(-103, 7, 5), (-99, 6.6, 6.1), (-94, 6.3, 6.3)]]
    for i in range(21):
        a = i * math.pi / 20
        shaft.append(section(79 + 26 * math.sin(a), 26 * (1 - math.cos(a)), a, 6.3, 6.3))
    shaft.extend([section(74, 52, math.pi, 6.6, 5.8), section(70, 52, math.pi, 7.4, 4.6)])
    loft("EnamelShaft", shaft, red_paint, root, split_angle=32)

    heel = [section(x, 0, 0, w, h) for x, w, h in
            [(-137, 8.6, 0.65), (-136, 9.3, 1), (-128, 9.7, 2.2),
             (-111, 8.6, 3.7), (-103, 7.1, 5.05), (-101, 6, 4)]]
    loft("SatinHeel", heel, steel_forged, root)
    neck = [section(x, 52, math.pi, w, h) for x, w, h in
            [(72, 6, 4), (70, 7.5, 4.7), (65, 8.6, 3.4), (61, 9, 2.8)]]
    loft("ClawNeck", neck, steel_forged, root)
    outline = [(64, -7.7), (55, -9.6), (44, -10), (44, -3.6),
               (57, -0.8), (58, 0), (57, 0.8), (44, 3.6), (44, 10), (55, 9.6), (64, 7.7)]
    claw = extrude_poly("SplitClaw", [(x / 1000, y / 1000) for x, y in outline],
                        -0.0026, 0.0052, steel_forged, root, pos=(0, 0.052, cz),
                        bevel=0.0007, bevel_segs=2)
    for v in claw.data.vertices:
        v.co.z *= min(1, 0.34 + (v.co.x - 0.044) * 38)

    lathe("PropertyBand", [(0, -0.011), (0.0071, -0.011), (0.0071, 0.011), (0, 0.011)],
          tag_orange, root, pos=(-0.026, 0, cz), segments=16, axis="X")
    for x in (-0.036, -0.016):
        lathe("BandTrim", [(0, -0.0012), (0.0074, -0.0012), (0.0076, -0.0009),
                          (0.0076, 0.0009), (0.0074, 0.0012), (0, 0.0012)],
              dark_stripe, root, pos=(x, 0, cz), segments=16, axis="X")


build_asset(source, build)
