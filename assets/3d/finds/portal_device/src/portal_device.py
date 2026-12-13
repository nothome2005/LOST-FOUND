"""Generate a high-craft miniature Portal Device (Portal Easter egg) along Blender X."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import lathe, loft, sweep_tube
from modeling import build_asset, material


def build(root):
    white_shell = material("Portal shell white", "EEF2F5", 0.22, 0.08, coat=0.85)
    dark_frame = material("Portal dark chassis", "1E2328", 0.44, 0.55)
    steel_mech = material("Portal steel", "8C99A2", 0.30, 0.78)
    cyan_core = material("Portal cyan energy", "0DCDED", 0.19, 0.06, emission=0.72)
    orange_acc = material("Portal orange pulse", "FF8A2B", 0.20, 0.0, emission=1.1)

    # All profiles share the same axis. Design dimensions are in millimetres.
    cz = 0.036

    def spin(name, surface, profile, count=28):
        lathe(name, [(radius * 0.001, x * 0.001) for x, radius in profile],
              surface, root, pos=(0, 0, cz), segments=count, axis="X", split_angle=42)

    spin("PorcelainCowl", white_shell, [
        (-89, 0), (-89, 8), (-87, 15), (-83, 21), (-77, 27), (-69, 31.6),
        (-59, 34.7), (-49, 36), (-41, 36), (-34, 35.5), (-25, 34),
        (-16, 31.5), (-7, 28), (0, 25), (2, 23), (2, 0)], 32)
    spin("InlaidSeam", dark_frame, [(-49, 0), (-49, 35.8), (-48.5, 36.2),
                                   (-46, 36.2), (-45.5, 35.8), (-45.5, 0)], 32)
    spin("BackMedallion", dark_frame, [(-91, 0), (-91, 10), (-90, 13), (-87, 16), (-86, 0)])
    spin("AmberInset", orange_acc, [(-91.6, 0), (-91.5, 6), (-91, 7), (-90, 0)], 20)
    spin("Socket", dark_frame, [(-3, 0), (-3, 25), (0, 25), (4, 24), (8, 21), (8, 0)])
    spin("InnerLight", cyan_core, [(6, 0), (6, 15), (11, 15), (25, 13),
                                   (40, 15), (46, 15), (46, 0)])
    for x in (9, 40):
        spin("InsetTrim", steel_mech, [(x-2, 0), (x-2, 16), (x-1, 17),
                                      (x+1, 17), (x+2, 16), (x+2, 0)], 20)

    # A pair of arched ceramic cheeks frames the luminous centre. Both ends
    # sink into the dark collars. The two sides are exact reflections.
    for sign in (-1, 1):
        rings = []
        for x, radius, width, depth in [
                (-15, 27, 17, 3), (-6, 26, 16, 4.5), (6, 24.5, 13, 5),
                (21, 23, 9.5, 4.6), (34, 21.8, 8, 4), (44, 20, 7, 3.6), (50, 18, 5, 2)]:
            ring = []
            for i in range(12):
                a = i * math.tau / 12
                z = width * math.sin(a)
                y = radius + depth * math.cos(a) - z * z / 62
                ring.append((x / 1000, sign * y / 1000, cz + z / 1000))
            rings.append(ring)
        loft("CeramicCheek", rings, white_shell, root)
        sweep_tube("Spine", [(x / 1000, 0, cz + sign * r / 1000)
                            for x, r in [(3, 19), (14, 20), (31, 20), (48, 18)]],
                   0.0023, dark_frame, root, sides=8)

    # The raised amber jewel sits in a dark bezel on the crown.
    for name, surface, profile in [
            ("Bezel", dark_frame, [(0, 31), (7, 31), (7, 34), (6, 35), (0, 35)]),
            ("Jewel", orange_acc, [(0, 34), (5, 34), (5, 35), (4, 36), (0, 36.5)])]:
        lathe(name, [(r / 1000, z / 1000) for r, z in profile], surface, root,
              pos=(-28 / 1000, 0, cz), segments=16)

    spin("FrontHousing", dark_frame, [
        (42, 0), (42, 19), (44, 22), (49, 23), (56, 23), (61, 21),
        (70, 19), (81, 18), (85, 16), (85, 13), (80, 12), (80, 0)])
    spin("SilverEdge", steel_mech, [(76, 0), (76, 18.2), (77, 18.8), (80, 18.8),
                                   (81, 18), (81, 0)])
    spin("Lens", cyan_core, [(80.5, 0), (80.5, 12), (82, 11.6), (84, 9), (85, 5), (85.3, 0)])
    spin("Halo", cyan_core, [(64, 0), (64, 20.6), (66, 20.3), (66, 0)])

    # Three identical curved petals, each with its own local radial and tangent axes.
    for i in range(3):
        a = math.pi / 2 + i * math.tau / 3
        ca, sa = math.cos(a), math.sin(a)

        def point(x, r, side=0):
            return (x / 1000, (r * ca - side * sa) / 1000, cz + (r * sa + side * ca) / 1000)

        sections = []
        for x, r, w, h in [(47, 20, 5, 2), (51, 23, 6, 4), (57, 28, 5, 3.5),
                            (64, 31, 4.4, 3), (72, 31.5, 4, 2.5), (85, 30, 3.2, 2.3),
                            (91, 28, 3, 2.2), (97, 24, 2.6, 2), (102, 18, 1.8, 1.6),
                            (103, 16, 1, 1)]:
            sections.append([point(x, r + h * math.cos(j * math.pi / 4),
                                   w * math.sin(j * math.pi / 4)) for j in range(8)])
        loft("Petal", sections, dark_frame, root, split_angle=53)
        for name, mat, radius, width in [("Joint", steel_mech, 4.3, 4.8), ("Hub", dark_frame, 2.4, 5.1)]:
            lathe(name, [(0, -width/1000), (radius/1000, -width/1000),
                         (radius/1000, width/1000), (0, width/1000)], mat, root,
                  pos=point(65, 31), rotation=(a, 0, 0), segments=12)


build_asset(source, build)
