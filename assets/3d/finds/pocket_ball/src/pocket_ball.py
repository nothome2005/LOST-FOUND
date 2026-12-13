"""Generate a glossy split-hemisphere Pocket Ball container (Pokemon Easter egg) facing Blender -Y / Godot +Z."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import hemisphere, lathe, rounded_box, torus
from modeling import build_asset, material


def build(root):
    red_gloss = material("Pocket ball crimson", "DC2E2A", 0.16, 0.06, coat=0.9)
    white_pearl = material("Pocket ball pearl", "F6F6F4", 0.18, 0.04, coat=0.85)
    black_groove = material("Pocket ball graphite", "1B1F24", 0.55, 0.20)
    silver_bezel = material("Pocket ball chrome", "C4CFD6", 0.22, 0.85)

    r = 0.041
    cz = 0.043  # Total height ~0.084m

    # Sleek slim rubberized display ring at z = 0 so it sits flush and stable
    stand_prof = [(0.014, 0.0), (0.023, 0.0), (0.024, 0.002), (0.021, 0.0065), (0.014, 0.0065)]
    lathe("DisplayRing", stand_prof, black_groove, root, segments=28)

    # Inner dark recessed equatorial core sphere (slightly smaller so seam groove is real depth!)
    lathe("InnerSeamCore", [(0.0, -0.008), (r - 0.0022, -0.008), (r - 0.0022, 0.008), (0.0, 0.008)],
          black_groove, root, pos=(0.0, 0.0, cz), segments=32)

    # Clean non-overlapping glossy upper crimson hemisphere & lower pearl-white hemisphere
    hemisphere("UpperRedShell", (0.0, 0.0, cz + 0.0016), r, r, r - 0.001, red_gloss, root,
               segments=32, rings_count=14, upper=True, cap=True, split_angle=45.0)
    hemisphere("LowerWhiteShell", (0.0, 0.0, cz - 0.0016), r, r, r - 0.001, white_pearl, root,
               segments=32, rings_count=14, upper=False, cap=True, split_angle=45.0)

    # Subtle chamfered seam lips framing the dark equatorial groove
    torus("UpperLip", (0.0, 0.0, cz + 0.0022), r - 0.0005, 0.0012, red_gloss, root, major_seg=32, minor_seg=8)
    torus("LowerLip", (0.0, 0.0, cz - 0.0022), r - 0.0005, 0.0012, white_pearl, root, major_seg=32, minor_seg=8)

    # Multi-ring stepped front latch button facing Blender -Y (= Godot +Z, matches all other finds!)
    front_rot = (math.pi / 2.0, 0.0, 0.0)
    lathe("ButtonCollar", [(0.0, 0.0), (0.0128, 0.0), (0.0128, 0.0045), (0.0112, 0.0055), (0.0, 0.0055)],
          black_groove, root, pos=(0.0, -(r - 0.0025), cz), segments=24, rotation=front_rot)
    torus("ButtonBezel", (0.0, -(r + 0.0028), cz), 0.0096, 0.0014, silver_bezel, root,
          major_seg=24, minor_seg=8, axis="Y")
    # Recessed circular channel between the rim and the flat push pad.
    pad = [(0, 0), (0.0088, 0), (0.0088, 0.0025), (0.0084, 0.0032),
           (0.0073, 0.0032), (0.0069, 0.0027), (0.0065, 0.0027),
           (0.0063, 0.0036), (0.0059, 0.004), (0.0053, 0.0042), (0, 0.0042)]
    lathe("ButtonPad", pad, white_pearl, root, pos=(0, -(r + 0.0015), cz),
          segments=32, rotation=front_rot, split_angle=48)

    # Rear hinge tab on +Y
    rounded_box("RearHinge", (0.0, r - 0.001, cz), (0.014, 0.005, 0.008), black_groove, root, bevel=0.0015, segments=2)


build_asset(source, build)
