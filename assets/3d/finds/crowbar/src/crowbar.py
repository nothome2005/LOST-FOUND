"""Generate a forged octagonal Red Crowbar with split nail-puller claw (Half-Life Easter egg)."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import extrude_poly, lathe, sweep_tube
from modeling import build_asset, material


def build(root):
    red_paint = material("Crowbar crimson", "C6281C", 0.38, 0.30, coat=0.25)
    steel_forged = material("Crowbar forged steel", "A6B0B6", 0.28, 0.85)
    tag_orange = material("Black Mesa tag", "EB9824", 0.42, 0.12)
    dark_stripe = material("Black Mesa ink", "1E2226", 0.60, 0.10)

    cz = 0.0105  # Resting flat along X

    # True octagonal forged steel crowbar shaft sweeping smoothly into a gooseneck J-hook
    shaft_pts = [
        (-0.082, 0.0, cz),
        (-0.020, 0.0, cz),
        (0.036, 0.0, cz),
        (0.058, 0.005, cz),
        (0.076, 0.016, cz),
        (0.088, 0.032, cz),
        (0.089, 0.047, cz),
        (0.080, 0.056, cz),
        (0.068, 0.056, cz),
    ]
    sweep_tube("OctagonalShaft", shaft_pts, 0.0082, red_paint, root, sides=8, split_angle=30.0)

    # Rear forged steel beveled chisel pry-blade (-X end)
    chisel_pts = [(-0.080, -0.0078), (-0.098, -0.0105), (-0.114, -0.0095), (-0.114, 0.0095), (-0.098, 0.0105), (-0.080, 0.0078)]
    extrude_poly("RearChisel", chisel_pts, cz - 0.0032, 0.0064, steel_forged, root,
                 bevel=0.0014, bevel_segs=2, rotation=(0.0, 0.10, 0.0))

    # Front forged steel split nail-puller claw with real V-notch
    claw_pts = [
        (0.000, -0.0075), (0.026, -0.0110), (0.026, -0.0038),
        (0.012, 0.0000), (0.026, 0.0038), (0.026, 0.0110), (0.000, 0.0075),
    ]
    extrude_poly("SplitClaw", claw_pts, cz - 0.0030, 0.0060, steel_forged, root,
                 pos=(0.072, 0.056, 0.0), rotation=(0.0, 0.0, math.pi + 0.25),
                 bevel=0.0012, bevel_segs=2)

    # Orange "Black Mesa Property" inventory band with dark accent collar lines
    lathe("PropertyBand", [(0.0, -0.011), (0.0096, -0.011), (0.0096, 0.011), (0.0, 0.011)],
          tag_orange, root, pos=(-0.026, 0.0, cz), segments=8, axis="X", split_angle=25.0)
    for ox in (-0.036, -0.016):
        lathe(f"BandStripe_{ox}", [(0.0, -0.0012), (0.0099, -0.0012), (0.0099, 0.0012), (0.0, 0.0012)],
              dark_stripe, root, pos=(ox, 0.0, cz), segments=8, axis="X", split_angle=25.0)


build_asset(source, build)
