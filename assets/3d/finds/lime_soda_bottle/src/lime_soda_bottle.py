"""Generate an iconic dimpled emerald-glass Lime Soda (Sprite-style) bottle with sloshing liquid."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import hemisphere, knurled_cylinder, lathe, sweep_tube, torus
from modeling import build_asset, material


def build(root):
    # Fallback preview materials (overridden in Godot by bottle_glass_green.tres & liquid_sprite.tres)
    glass_mat = material("Sprite green glass", "22B858", 0.06, 0.08, alpha=0.26, coat=1.0)
    liquid_mat = material("Sprite liquid", "C8FAD2", 0.06, 0.0, coat=0.9)
    label_green = material("Sprite label emerald", "0F8A42", 0.28, 0.04, coat=0.5)
    sash_yellow = material("Sprite lemon yellow", "F6DC2A", 0.26, 0.02, coat=0.45)
    stripe_white = material("Sprite white crisp", "FAFDFB", 0.24, 0.02, coat=0.45)
    cap_green = material("Sprite crown cap", "138F46", 0.28, 0.72)

    # 1. BottleGlass — classic Sprite-style emerald glass bottle (height ~0.194m, max dia ~0.056m)
    glass_prof = [
        (0.0, 0.000),
        (0.0220, 0.000),
        (0.0268, 0.004),
        (0.0280, 0.014),
        (0.0280, 0.106),    # crisp cylindrical lower body
        (0.0272, 0.118),    # smooth tapered dimpled shoulder
        (0.0235, 0.132),
        (0.0175, 0.148),
        (0.0128, 0.164),    # slender neck
        (0.0118, 0.184),
        (0.0128, 0.188),    # rolled glass lip collar
        (0.0112, 0.191),
        (0.0, 0.191),
    ]
    glass_obj = lathe("GlassShell", glass_prof, glass_mat, root, segments=32)
    glass_obj["merge_name"] = "BottleGlass"

    # 2 staggered rings of iconic Sprite shoulder glass bubble-dimples
    from mathutils import Vector
    for ring_idx, (dz, r_ring, n_dimples, ang_off) in enumerate((
        (0.116, 0.0271, 12, 0.0),
        (0.128, 0.0246, 12, math.pi / 12.0),
    )):
        for i in range(n_dimples):
            ang = i * math.tau / n_dimples + ang_off
            nx, ny = math.cos(ang), math.sin(ang)
            n = Vector((nx, ny, 0.30)).normalized()
            rot = n.to_track_quat("Z", "Y").to_euler()
            d = hemisphere(f"Dimple_{ring_idx}_{i}", (nx * r_ring, ny * r_ring, dz),
                           0.0032, 0.0032, 0.0014, glass_mat, root,
                           segments=10, rings_count=3, upper=True, cap=False, rotation=rot, split_angle=60.0)
            d["merge_name"] = "BottleGlass"

    # 2. BottleLiquid — smooth closed inner cavity inset ~2.5mm from glass wall (z = 0.008..0.168)
    liquid_prof = [
        (0.0, 0.008),
        (0.0230, 0.008),
        (0.0252, 0.016),
        (0.0252, 0.106),
        (0.0244, 0.118),
        (0.0206, 0.132),
        (0.0148, 0.148),
        (0.0100, 0.164),
        (0.0094, 0.168),
        (0.0, 0.168),
    ]
    liq_obj = lathe("LiquidVolume", liquid_prof, liquid_mat, root, segments=28)
    liq_obj["merge_name"] = "BottleLiquid"

    # 3. BottleHardware — emerald waist label, bold lemon-yellow citrus sash & white accent, crimped cap
    lbl = lathe("EmeraldLabel", [(0.0281, 0.058), (0.0286, 0.059), (0.0286, 0.095), (0.0281, 0.096)],
                label_green, root, segments=32, cap_bottom=False, cap_top=False)
    lbl["merge_name"] = "BottleHardware"

    # Bold lemon-yellow diagonal citrus sash & bright white sparkle stripe around waist label
    sash_pts = []
    white_pts = []
    n_sash = 32
    for i in range(n_sash):
        ang = i * math.tau / n_sash
        r = 0.0289
        z_sash = 0.077 + 0.0065 * math.cos(ang * 2.0)
        z_w = 0.077 + 0.0065 * math.cos(ang * 2.0) - 0.0045
        sash_pts.append((r * math.cos(ang), r * math.sin(ang), z_sash))
        white_pts.append((r * math.cos(ang), r * math.sin(ang), z_w))
    sash = sweep_tube("CitrusSash", sash_pts, 0.0020, sash_yellow, root, sides=8, closed=True, scale_y=1.7)
    sash["merge_name"] = "BottleHardware"
    w_sash = sweep_tube("SparkleStripe", white_pts, 0.0012, stripe_white, root, sides=8, closed=True, scale_y=1.5)
    w_sash["merge_name"] = "BottleHardware"

    for bz in (0.0595, 0.0945):
        b = torus(f"LabelTrim_{bz}", (0.0, 0.0, bz), 0.0287, 0.0007, sash_yellow, root, major_seg=32, minor_seg=6)
        b["merge_name"] = "BottleHardware"

    # Fluted crimped emerald-green metal crown cap with bright yellow top accent
    cap = knurled_cylinder("CrownCap", (0.0, 0.0, 0.191), 0.0132, 0.0068, cap_green, root, teeth=21, depth=0.0011)
    cap["merge_name"] = "BottleHardware"
    cap_top = lathe("CapTop", [(0.0, 0.0), (0.0118, 0.0), (0.0110, 0.0022), (0.0, 0.0024)],
                    cap_green, root, pos=(0.0, 0.0, 0.1942), segments=22)
    cap_top["merge_name"] = "BottleHardware"
    cap_dot = lathe("CapLemonDot", [(0.0, 0.0), (0.0060, 0.0), (0.0058, 0.0006), (0.0, 0.0006)],
                    sash_yellow, root, pos=(0.0, 0.0, 0.1963), segments=18)
    cap_dot["merge_name"] = "BottleHardware"


build_asset(source, build)
