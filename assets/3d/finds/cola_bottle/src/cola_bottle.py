"""Generate an iconic contoured glass Cola bottle with separate BottleGlass, BottleLiquid, and BottleHardware meshes."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import knurled_cylinder, lathe, loft, sweep_tube, torus
from modeling import build_asset, material


def _fluted_contour_loft(name, specs, mat, parent, flutes=12, segs=36):
    """Build iconic Coca-Cola contoured glass bottle with delicate vertical flutes on skirt & shoulder."""
    sections = []
    for z, r, flute_amp in specs:
        sec = []
        for i in range(segs):
            ang = i * math.tau / segs
            rr = r + flute_amp * math.cos(ang * flutes)
            sec.append((rr * math.cos(ang), rr * math.sin(ang), z))
        sections.append(sec)
    return loft(name, sections, mat, parent, smooth=True, split_angle=55.0)


def build(root):
    # Fallback preview materials (overridden in Godot by bottle_glass_clear.tres & liquid_cola.tres)
    glass_mat = material("Cola glass", "DFF4F2", 0.06, 0.08, alpha=0.18, coat=1.0)
    liquid_mat = material("Cola liquid", "3B1006", 0.08, 0.0, coat=0.9)
    label_red = material("Cola label crimson", "CC1922", 0.28, 0.04, coat=0.55)
    ribbon_white = material("Cola ribbon white", "FAF8F5", 0.25, 0.02, coat=0.45)
    cap_red = material("Cola crown cap", "C41820", 0.28, 0.72)

    # 1. BottleGlass — iconic waisted contour glass silhouette (height ~0.194m, max dia ~0.056m)
    glass_specs = [
        (0.000, 0.0215, 0.0),
        (0.004, 0.0268, 0.0002),
        (0.016, 0.0282, 0.0006),
        (0.038, 0.0274, 0.0007),
        (0.056, 0.0252, 0.0003),
        (0.066, 0.0246, 0.0),      # smooth waist for crimson label
        (0.094, 0.0250, 0.0),
        (0.108, 0.0282, 0.0006),   # iconic bulging fluted upper shoulder
        (0.124, 0.0286, 0.0007),
        (0.140, 0.0235, 0.0004),
        (0.156, 0.0155, 0.0001),   # slender neck
        (0.172, 0.0118, 0.0),
        (0.184, 0.0116, 0.0),
        (0.188, 0.0128, 0.0),      # rolled glass collar
        (0.191, 0.0112, 0.0),
    ]
    glass_obj = _fluted_contour_loft("GlassShell", glass_specs, glass_mat, root, flutes=12, segs=36)
    glass_obj["merge_name"] = "BottleGlass"

    # 2. BottleLiquid — smooth closed inner cavity inset ~2.5mm from glass wall (z = 0.008..0.168)
    liquid_prof = [
        (0.0, 0.008),
        (0.0225, 0.008),
        (0.0248, 0.016),
        (0.0242, 0.038),
        (0.0224, 0.056),
        (0.0220, 0.066),
        (0.0224, 0.094),
        (0.0252, 0.108),
        (0.0256, 0.124),
        (0.0205, 0.140),
        (0.0128, 0.156),
        (0.0094, 0.168),
        (0.0, 0.168),
    ]
    liq_obj = lathe("LiquidVolume", liquid_prof, liquid_mat, root, segments=28)
    liq_obj["merge_name"] = "BottleLiquid"

    # 3. BottleHardware — crimson waist label, flowing white wave ribbon, crimped crown cap
    label_prof = [
        (0.0248, 0.062), (0.0256, 0.063), (0.0255, 0.079),
        (0.0260, 0.096), (0.0252, 0.097),
    ]
    lbl = lathe("CrimsonLabel", label_prof, label_red, root, segments=32, cap_bottom=False, cap_top=False)
    lbl["merge_name"] = "BottleHardware"

    # Iconic flowing white dynamic ribbon wave wrapping around the crimson waist label
    wave_pts = []
    n_wave = 32
    for i in range(n_wave):
        ang = i * math.tau / n_wave
        z = 0.0795 + 0.0055 * math.sin(ang * 2.0 + 0.4)
        r = 0.0260
        wave_pts.append((r * math.cos(ang), r * math.sin(ang), z))
    wave = sweep_tube("WhiteRibbon", wave_pts, 0.0016, ribbon_white, root, sides=8, closed=True, scale_y=1.8)
    wave["merge_name"] = "BottleHardware"

    # Crisp thin white pinstripe borders top & bottom of label
    for bz, br in ((0.0635, 0.0257), (0.0955, 0.0261)):
        stripe = torus(f"LabelBorder_{bz}", (0.0, 0.0, bz), br, 0.0007, ribbon_white, root, major_seg=32, minor_seg=6)
        stripe["merge_name"] = "BottleHardware"

    # Fluted crimped crimson crown cap
    cap = knurled_cylinder("CrownCap", (0.0, 0.0, 0.191), 0.0132, 0.0068, cap_red, root, teeth=21, depth=0.0011)
    cap["merge_name"] = "BottleHardware"
    cap_top = lathe("CapTop", [(0.0, 0.0), (0.0118, 0.0), (0.0110, 0.0022), (0.0, 0.0024)],
                    cap_red, root, pos=(0.0, 0.0, 0.1942), segments=22)
    cap_top["merge_name"] = "BottleHardware"
    cap_dot = lathe("CapAccent", [(0.0, 0.0), (0.0062, 0.0), (0.0060, 0.0006), (0.0, 0.0006)],
                    ribbon_white, root, pos=(0.0, 0.0, 0.1963), segments=18)
    cap_dot["merge_name"] = "BottleHardware"


build_asset(source, build)
