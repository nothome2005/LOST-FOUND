"""Generate an iconic spiral-ribbed clear glass Orange Soda (Fanta-style) bottle with sloshing liquid."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import knurled_cylinder, lathe, loft, sweep_tube, torus
from modeling import build_asset, material


def _twisted_ribbed_loft(name, specs, mat, parent, flutes=10, segs=36):
    """Build iconic Fanta-style twisted ribbed clear glass bottle silhouette."""
    sections = []
    for z, r, flute_amp, twist_rad in specs:
        sec = []
        for i in range(segs):
            ang = i * math.tau / segs
            rr = r + flute_amp * math.cos(ang * flutes + twist_rad)
            sec.append((rr * math.cos(ang), rr * math.sin(ang), z))
        sections.append(sec)
    return loft(name, sections, mat, parent, smooth=True, split_angle=55.0)


def build(root):
    # Fallback preview materials (overridden in Godot by bottle_glass_clear.tres & liquid_fanta.tres)
    glass_mat = material("Fanta clear glass", "F2FAF8", 0.06, 0.08, alpha=0.18, coat=1.0)
    liquid_mat = material("Fanta orange liquid", "F26B05", 0.08, 0.0, coat=0.9)
    label_blue = material("Fanta label royal blue", "0F47A1", 0.28, 0.04, coat=0.55)
    sash_orange = material("Fanta splash orange", "FF6E0A", 0.25, 0.02, coat=0.50)
    leaf_green = material("Fanta citrus leaf green", "29A83B", 0.26, 0.02, coat=0.45)
    trim_white = material("Fanta crisp white", "FAF9F6", 0.24, 0.02, coat=0.45)
    cap_orange = material("Fanta crown cap", "F06008", 0.28, 0.72)

    # 1. BottleGlass — iconic Fanta ring/splash twisted-ribbed clear glass silhouette (height ~0.194m, max dia ~0.058m)
    glass_specs = [
        (0.000, 0.0218, 0.0, 0.0),
        (0.004, 0.0268, 0.0002, 0.0),
        (0.014, 0.0284, 0.0007, 0.00),     # spiral-ribbed lower skirt
        (0.032, 0.0280, 0.0008, 0.35),
        (0.050, 0.0262, 0.0005, 0.70),     # gentle inward taper into label waist
        (0.062, 0.0252, 0.0, 0.90),        # smooth waist for royal-blue & orange label
        (0.095, 0.0256, 0.0, 0.90),
        (0.108, 0.0290, 0.0007, 1.10),     # signature bulging ribbed upper belly / splash shoulder
        (0.123, 0.0292, 0.0008, 1.38),
        (0.138, 0.0242, 0.0005, 1.62),
        (0.154, 0.0160, 0.0001, 1.80),     # slender neck
        (0.172, 0.0119, 0.0, 1.80),
        (0.184, 0.0116, 0.0, 1.80),
        (0.188, 0.0128, 0.0, 1.80),        # rolled glass lip collar
        (0.191, 0.0112, 0.0, 1.80),
    ]
    glass_obj = _twisted_ribbed_loft("GlassShell", glass_specs, glass_mat, root, flutes=10, segs=36)
    glass_obj["merge_name"] = "BottleGlass"

    # Subtle iconic glass grip ring just above the waist
    ring_band = torus("ShoulderGlassRing", (0.0, 0.0, 0.102), 0.0273, 0.0009, glass_mat, root, major_seg=32, minor_seg=6)
    ring_band["merge_name"] = "BottleGlass"

    # 2. BottleLiquid — smooth closed inner cavity inset ~2.5mm from glass wall (z = 0.008..0.168)
    liquid_prof = [
        (0.0, 0.008),
        (0.0226, 0.008),
        (0.0250, 0.016),
        (0.0246, 0.036),
        (0.0230, 0.052),
        (0.0224, 0.062),
        (0.0228, 0.095),
        (0.0256, 0.108),
        (0.0258, 0.123),
        (0.0210, 0.138),
        (0.0132, 0.154),
        (0.0094, 0.168),
        (0.0, 0.168),
    ]
    liq_obj = lathe("LiquidVolume", liquid_prof, liquid_mat, root, segments=28)
    liq_obj["merge_name"] = "BottleLiquid"

    # 3. BottleHardware — royal-blue waist label, tangerine splash wave, leaf-green accent, white trim & orange crown cap
    label_prof = [
        (0.0253, 0.060),
        (0.0261, 0.061),
        (0.0261, 0.078),
        (0.0265, 0.095),
        (0.0257, 0.096),
    ]
    lbl = lathe("BlueLabel", label_prof, label_blue, root, segments=32, cap_bottom=False, cap_top=False)
    lbl["merge_name"] = "BottleHardware"

    # Vibrant tangerine-orange diagonal splash sash & fresh green leaf accent around waist label
    orange_pts = []
    green_pts = []
    n_wave = 32
    for i in range(n_wave):
        ang = i * math.tau / n_wave
        r = 0.0265
        z_org = 0.078 + 0.0068 * math.sin(ang * 2.0 + 0.25)
        z_grn = 0.078 + 0.0068 * math.sin(ang * 2.0 + 0.25) + 0.0046
        orange_pts.append((r * math.cos(ang), r * math.sin(ang), z_org))
        green_pts.append((r * math.cos(ang), r * math.sin(ang), z_grn))
    org_sash = sweep_tube("OrangeSplashSash", orange_pts, 0.0021, sash_orange, root, sides=8, closed=True, scale_y=1.7)
    org_sash["merge_name"] = "BottleHardware"
    grn_sash = sweep_tube("CitrusLeafAccent", green_pts, 0.0012, leaf_green, root, sides=8, closed=True, scale_y=1.4)
    grn_sash["merge_name"] = "BottleHardware"

    # Crisp white highlight borders top & bottom of label
    for bz, br in ((0.0615, 0.0262), (0.0945, 0.0266)):
        trim = torus(f"LabelTrim_{bz}", (0.0, 0.0, bz), br, 0.0007, trim_white, root, major_seg=32, minor_seg=6)
        trim["merge_name"] = "BottleHardware"

    # Fluted crimped vibrant-orange metal crown cap with royal-blue & white top accent
    cap = knurled_cylinder("CrownCap", (0.0, 0.0, 0.191), 0.0132, 0.0068, cap_orange, root, teeth=21, depth=0.0011)
    cap["merge_name"] = "BottleHardware"
    cap_top = lathe("CapTop", [(0.0, 0.0), (0.0118, 0.0), (0.0110, 0.0022), (0.0, 0.0024)],
                    cap_orange, root, pos=(0.0, 0.0, 0.1942), segments=22)
    cap_top["merge_name"] = "BottleHardware"
    cap_dot = lathe("CapBlueDot", [(0.0, 0.0), (0.0064, 0.0), (0.0062, 0.0006), (0.0, 0.0006)],
                    label_blue, root, pos=(0.0, 0.0, 0.1963), segments=18)
    cap_dot["merge_name"] = "BottleHardware"


build_asset(source, build)
