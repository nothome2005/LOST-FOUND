"""Generate an iconic contoured glass Cola bottle with separate BottleGlass, BottleLiquid, and BottleHardware meshes."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import cylindrical_label, image_material, knurled_cylinder, lathe, loft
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
    label_mat = image_material("Cola label wrap", source.parent / "cola_bottle_label.png", roughness=0.32, coat=0.45)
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
    glass_obj = _fluted_contour_loft("GlassShell", glass_specs, glass_mat, root, flutes=12, segs=48)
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
    liq_obj = lathe("LiquidVolume", liquid_prof, liquid_mat, root, segments=36)
    liq_obj["merge_name"] = "BottleLiquid"

    # 3. Flat flush UV-mapped BottleLabel + crimped crown cap
    label_prof = [
        (0.02492, 0.064),
        (0.02488, 0.066),
        (0.02505, 0.079),
        (0.02528, 0.094),
        (0.02548, 0.095),
    ]
    cylindrical_label("BottleLabel", label_prof, label_mat, root, segments=48)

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
