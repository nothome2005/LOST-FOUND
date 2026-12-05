"""Generate a glowing rocket-shaped Nuka-Cola Quantum bottle (Fallout Easter egg) along Blender Y."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import knurled_cylinder, lathe, loft, torus
from modeling import build_asset, material


def build(root):
    quantum_glass = material("Nuka quantum glass", "36C6FF", 0.10, 0.04, emission=0.85, alpha=0.84, coat=1.0)
    quantum_core = material("Nuka quantum glow", "5EE6FF", 0.18, 0.0, emission=1.65)
    red_label = material("Nuka label red", "C62828", 0.36, 0.08, coat=0.4)
    ivory_trim = material("Nuka label ivory", "F6EFE0", 0.45, 0.02)
    cap_metal = material("Nuka bottle cap", "C2CCD2", 0.28, 0.85)

    cz = 0.028  # Resting flat along Y

    # Inner glowing Quantum soda core (gives rich luminous depth inside the glass rocket bottle)
    core_prof = [
        (0.0, -0.064), (0.015, -0.064), (0.019, -0.045), (0.022, -0.010),
        (0.021, 0.016), (0.012, 0.036), (0.007, 0.052), (0.0, 0.052),
    ]
    lathe("QuantumCore", core_prof, quantum_core, root, pos=(0.0, 0.0, cz), segments=24, axis="Y")

    # Contoured rocket-shaped outer glass bottle fuselage
    bottle_prof = [
        (0.0, -0.072), (0.017, -0.072), (0.021, -0.067), (0.0235, -0.048),
        (0.0265, -0.016), (0.0265, 0.012), (0.022, 0.028), (0.0135, 0.042),
        (0.0105, 0.055), (0.0115, 0.066), (0.0125, 0.069), (0.009, 0.069), (0.0, 0.069),
    ]
    lathe("RocketBottle", bottle_prof, quantum_glass, root, pos=(0.0, 0.0, cz), segments=28, axis="Y")

    # 4 sleek swept triangular retro-rocket tail fins around lower body (at 45 deg so bottle rests flat!)
    fin_outline = [(-0.072, 0.016), (-0.072, 0.031), (-0.054, 0.030), (-0.024, 0.024), (-0.024, 0.016)]
    for i in range(4):
        ang = i * (math.pi / 2.0) + math.pi / 4.0
        rx, rz = math.cos(ang), math.sin(ang)
        tx, tz = -rz, rx  # tangent perpendicular to radial direction in XZ plane
        secs = []
        for s in (-0.0022, 0.0022):
            sec = [(rx * r + tx * s, y, cz + rz * r + tz * s) for y, r in fin_outline]
            secs.append(sec)
        loft(f"RocketFin_{i}", secs, quantum_glass, root, smooth=True, split_angle=35.0)

    # Classic crimson-red waist label band with crisp ivory trim stripes
    lathe("LabelBand", [(0.0266, -0.022), (0.0274, -0.021), (0.0274, 0.006), (0.0266, 0.007)],
          red_label, root, pos=(0.0, 0.0, cz), segments=28, axis="Y", cap_bottom=False, cap_top=False)
    for ly in (-0.019, 0.004):
        torus(f"LabelTrim_{ly}", (0.0, ly, cz), 0.0272, 0.0010, ivory_trim, root,
              major_seg=28, minor_seg=6, axis="Y")

    # Beaded glass neck collar & fluted serrated crimped metal crown cap
    torus("NeckBead", (0.0, 0.065, cz), 0.0116, 0.0014, quantum_glass, root, major_seg=20, minor_seg=6, axis="Y")
    knurled_cylinder("CrimpedCap", (0.0, 0.071, cz), 0.0128, 0.0075, cap_metal, root,
                     teeth=20, depth=0.0012, axis="Y")
    lathe("CapTop", [(0.0, 0.0), (0.0112, 0.0), (0.0105, 0.0025), (0.0, 0.0028)],
          red_label, root, pos=(0.0, 0.0745, cz), segments=20, axis="Y")


build_asset(source, build)
