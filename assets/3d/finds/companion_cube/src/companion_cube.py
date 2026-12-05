"""Generate a high-craft Weighted Companion Mini-Cube with sculpted 3D pink hearts (Portal Easter egg)."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import extrude_poly, heart_points_2d, lathe, rounded_box, torus
from modeling import build_asset, material


def build(root):
    light_shell = material("Cube light grey", "D2D7DB", 0.36, 0.22, coat=0.35)
    mid_trim = material("Cube mid grey", "7E868C", 0.44, 0.35)
    dark_core = material("Cube dark titanium", "2E3439", 0.48, 0.42)
    pink_heart = material("Cube pink heart", "F46AA0", 0.26, 0.04, emission=0.72)

    cz = 0.045  # Total height ~0.092m (fits inside all suitcases)

    # Inner dark titanium core + glowing pink seam channels along X, Y, Z axes
    rounded_box("Core", (0.0, 0.0, cz), (0.078, 0.078, 0.078), dark_core, root, bevel=0.004, segments=2)
    rounded_box("PinkBandX", (0.0, 0.0, cz), (0.080, 0.0055, 0.080), pink_heart, root, bevel=0.001, segments=1)
    rounded_box("PinkBandY", (0.0, 0.0, cz), (0.0055, 0.080, 0.080), pink_heart, root, bevel=0.001, segments=1)
    rounded_box("PinkBandZ", (0.0, 0.0, cz), (0.080, 0.080, 0.0055), pink_heart, root, bevel=0.001, segments=1)

    # 8 sculpted beveled corner armor bumpers
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                rounded_box(
                    f"Corner_{sx}_{sy}_{sz}",
                    (sx * 0.030, sy * 0.030, cz + sz * 0.030),
                    (0.028, 0.028, 0.028),
                    light_shell, root, bevel=0.0042, segments=3,
                )

    # 12 stepped edge bumper rails linking the corners
    for sy in (-1, 1):
        for sz in (-1, 1):
            rounded_box(f"RailX_{sy}_{sz}", (0.0, sy * 0.039, cz + sz * 0.039), (0.034, 0.010, 0.010),
                        mid_trim, root, bevel=0.0018, segments=2)
    for sx in (-1, 1):
        for sz in (-1, 1):
            rounded_box(f"RailY_{sx}_{sz}", (sx * 0.039, 0.0, cz + sz * 0.039), (0.010, 0.034, 0.010),
                        mid_trim, root, bevel=0.0018, segments=2)
    for sx in (-1, 1):
        for sy in (-1, 1):
            rounded_box(f"RailZ_{sx}_{sy}", (sx * 0.039, sy * 0.039, cz), (0.010, 0.010, 0.034),
                        mid_trim, root, bevel=0.0018, segments=2)

    # 6 circular metallic medallions with true sculpted 3D pink hearts on all 6 faces
    heart_pts = heart_points_2d(scale=0.0115, count=24)
    face_configs = [
        ("Top", (0.0, 0.0, cz + 0.040), (0.0, 0.0, 0.0)),
        ("Bottom", (0.0, 0.0, cz - 0.040), (math.pi, 0.0, 0.0)),
        ("Front", (0.0, -0.040, cz), (math.pi / 2.0, 0.0, 0.0)),
        ("Back", (0.0, 0.040, cz), (-math.pi / 2.0, 0.0, math.pi)),
        ("Right", (0.040, 0.0, cz), (math.pi / 2.0, 0.0, math.pi / 2.0)),
        ("Left", (-0.040, 0.0, cz), (math.pi / 2.0, 0.0, -math.pi / 2.0)),
    ]
    disc_prof = [(0.0, 0.0), (0.0205, 0.0), (0.0205, 0.0028), (0.0182, 0.0042), (0.0, 0.0042)]
    for label, pos, rot in face_configs:
        lathe(f"Disc_{label}", disc_prof, light_shell, root, pos=pos, segments=22, rotation=rot)
        torus(f"DiscRing_{label}", pos, 0.020, 0.0013, mid_trim, root,
              major_seg=22, minor_seg=6, rotation=rot)
        extrude_poly(f"Heart_{label}", heart_pts, 0.0034, 0.0026, pink_heart, root,
                     pos=pos, rotation=rot, bevel=0.0007, bevel_segs=2)


build_asset(source, build)
