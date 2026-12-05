"""Generate a high-craft miniature Portal Device (Portal Easter egg) along Blender X."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import hemisphere, lathe, loft, rounded_box, sweep_tube, torus
from modeling import build_asset, material


def build(root):
    white_shell = material("Portal shell white", "EEF2F5", 0.22, 0.08, coat=0.85)
    dark_frame = material("Portal dark chassis", "1E2328", 0.44, 0.55)
    steel_mech = material("Portal steel", "8C99A2", 0.30, 0.78)
    cyan_core = material("Portal cyan energy", "1AE8FF", 0.14, 0.0, emission=1.6)
    orange_acc = material("Portal orange pulse", "FF8A2B", 0.20, 0.0, emission=1.1)

    cz = 0.036

    # Sculpted aerodynamic white rear carapace shell (lofted along X from rear -0.092 to mid +0.015)
    shell_specs = [
        (-0.088, 0.012, 0.010, 0.004),
        (-0.076, 0.026, 0.024, 0.003),
        (-0.056, 0.035, 0.033, 0.001),
        (-0.032, 0.036, 0.034, 0.000),
        (-0.008, 0.031, 0.030, 0.001),
        (0.010, 0.024, 0.024, 0.002),
    ]
    secs = []
    for x, ry, rz, zoff in shell_specs:
        sec = [(x, ry * math.cos(i * math.tau / 22), cz + zoff + rz * math.sin(i * math.tau / 22))
               for i in range(22)]
        secs.append(sec)
    loft("RearCarapace", secs, white_shell, root, smooth=True, split_angle=55.0)
    # Iconic black racing accent stripe along rear shell
    torus("ShellStripe", (-0.042, 0.0, cz + 0.001), 0.0352, 0.0024, dark_frame, root,
          major_seg=26, minor_seg=8, axis="X")

    # Rear curved palm shroud ring + ergonomic side grip handle
    torus("RearShroud", (-0.080, 0.0, cz + 0.002), 0.022, 0.0032, dark_frame, root,
          major_seg=22, minor_seg=8, axis="X")
    grip_pts = [(-0.030, 0.028, cz - 0.006), (-0.012, 0.039, cz - 0.008), (0.014, 0.036, cz - 0.006)]
    sweep_tube("SideGrip", grip_pts, [0.0065, 0.0072, 0.0060], dark_frame, root, sides=10)

    # Open-frame glowing cyan plasma core chamber (x from 0.008 to 0.050)
    lathe("ChamberRearRing", [(0.018, 0.0), (0.024, 0.0), (0.024, 0.008), (0.019, 0.010), (0.018, 0.010)],
          dark_frame, root, pos=(0.008, 0.0, cz), segments=24, axis="X", cap_bottom=False, cap_top=False)
    lathe("ChamberFrontRing", [(0.016, 0.0), (0.023, 0.0), (0.023, 0.008), (0.016, 0.008)],
          dark_frame, root, pos=(0.046, 0.0, cz), segments=24, axis="X", cap_bottom=False, cap_top=False)
    # Glowing cyan plasma cylinder + twin energy conduit tubes
    lathe("PlasmaCore", [(0.0, 0.0), (0.013, 0.0), (0.0145, 0.018), (0.013, 0.036), (0.0, 0.036)],
          cyan_core, root, pos=(0.012, 0.0, cz), segments=22, axis="X")
    # 3 structural steel chamber ribs framing the glowing plasma core
    for i in range(3):
        ang = i * math.tau / 3.0 + math.pi / 6.0
        ry, rz = math.cos(ang) * 0.0205, math.sin(ang) * 0.0205
        sweep_tube(f"ChamberStrut_{i}", [(0.010, ry, cz + rz), (0.050, ry * 0.95, cz + rz * 0.95)],
                   0.0028, dark_frame, root, sides=8)
    # Top arched white sensor fin with tiny glowing indicator dot
    arch_pts = [(-0.010, 0.0, cz + 0.030), (0.018, 0.0, cz + 0.034), (0.046, 0.0, cz + 0.027)]
    sweep_tube("TopArch", arch_pts, [0.006, 0.005, 0.0045], white_shell, root, sides=10, scale_y=0.55)
    hemisphere("TopIndicator", (0.020, 0.0, cz + 0.038), 0.0045, 0.0032, 0.0022, orange_acc, root,
               segments=12, rings_count=5, upper=True)

    # Stepped tactical muzzle barrel + dual emitter rings + glowing cyan emitter aperture
    barrel_prof = [
        (0.014, 0.0), (0.021, 0.0), (0.021, 0.016), (0.0185, 0.020),
        (0.0185, 0.034), (0.0155, 0.038), (0.012, 0.038), (0.012, 0.030), (0.0, 0.030),
    ]
    lathe("FrontBarrel", barrel_prof, dark_frame, root, pos=(0.052, 0.0, cz), segments=24, axis="X", cap_bottom=False)
    torus("MuzzleRingA", (0.068, 0.0, cz), 0.0198, 0.0018, steel_mech, root, major_seg=24, minor_seg=8, axis="X")
    torus("MuzzleRingB", (0.084, 0.0, cz), 0.0172, 0.0018, steel_mech, root, major_seg=24, minor_seg=8, axis="X")
    hemisphere("EmitterGlow", (0.086, 0.0, cz), 0.0115, 0.0115, 0.0055, cyan_core, root,
               segments=20, rings_count=7, upper=True, rotation=(0.0, math.pi / 2.0, 0.0))

    # 3 articulated dual-jointed robotic claw prongs curving inward around the muzzle
    for i in range(3):
        ang = i * math.tau / 3.0 + math.pi / 2.0
        ca, sa = math.cos(ang), math.sin(ang)
        prong_pts = [
            (0.058, ca * 0.019, cz + sa * 0.019),
            (0.072, ca * 0.028, cz + sa * 0.028),
            (0.092, ca * 0.027, cz + sa * 0.027),
            (0.105, ca * 0.016, cz + sa * 0.016),
        ]
        sweep_tube(f"ClawProng_{i}", prong_pts, [0.0034, 0.0030, 0.0026, 0.0016], dark_frame, root, sides=8)
        # Metallic joint knuckles on each prong
        lathe(f"ClawJoint_{i}", [(0.0, -0.003), (0.0036, -0.003), (0.0036, 0.003), (0.0, 0.003)],
              steel_mech, root, pos=(0.072, ca * 0.028, cz + sa * 0.028), segments=10)


build_asset(source, build)
