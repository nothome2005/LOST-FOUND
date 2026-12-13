"""Generate a glowing rocket-shaped Nuka-Cola Quantum bottle (Fallout Easter egg) along Blender Y."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import cylindrical_label, image_material, knurled_cylinder, lathe, loft, torus
from modeling import build_asset, material


def build(root):
    quantum_glass = material("Nuka quantum glass", "47BEF5", 0.075, 0.16, emission=0.09, alpha=0.32, coat=1.0)
    quantum_core = material("Nuka quantum glow", "169BE9", 0.16, 0.03, emission=0.68)
    label_mat = image_material("Nuka label wrap", source.parent / "nuka_flask_label.png", roughness=0.35, coat=0.40)
    red_label = material("Nuka label red", "C62828", 0.36, 0.08, coat=0.4)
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
    lathe("RocketBottle", bottle_prof, quantum_glass, root, pos=(0.0, 0.0, cz), segments=40, axis="Y")

    # 4 sleek swept triangular retro-rocket tail fins around lower body (at 45 deg so bottle rests flat!)
    # Rounded airfoil sections taper into the curved glass body.
    stations = [(-72, 17, 29, 1.4), (-71, 16, 31, 2.1), (-69, 16, 32, 2.6),
                (-58, 18, 31.6, 2.7), (-46, 19, 30, 2.6), (-34, 21, 27.5, 2), (-24, 22, 25, 1)]
    for i in range(4):
        ang = i * (math.pi / 2.0) + math.pi / 4.0
        rx, rz = math.cos(ang), math.sin(ang)
        tx, tz = -rz, rx  # tangent perpendicular to radial direction in XZ plane
        secs = []
        for y, inner, outer, thick in stations:
            sec = []
            for j in range(12):
                a = j * math.tau / 12
                r = (inner + outer + (outer - inner) * math.cos(a)) / 2000
                s = thick * math.sin(a) / 1000
                sec.append((rx * r + tx * s, y / 1000, cz + rz * r + tz * s))
            secs.append(sec)
        loft(f"RocketFin_{i}", secs, quantum_glass, root, smooth=True, split_angle=35.0)

    # Catchlights below the shoulder and at the foot of the bottle.
    for y, radius in ((-0.065, 0.021), (0.034, 0.0183)):
        torus("GlassBead", (0, y, cz), radius, 0.0011, quantum_glass, root,
              major_seg=32, minor_seg=8, axis="Y")

    # Flat flush UV-mapped Nuka Quantum waist label (no bulky 3D torus trim)
    cylindrical_label("BottleLabel", [(0.02676, -0.020), (0.02676, 0.006)], label_mat, root,
                      pos=(0.0, 0.0, cz), segments=48, axis="Y")

    # Beaded glass neck collar & fluted serrated crimped metal crown cap
    torus("NeckBead", (0.0, 0.065, cz), 0.0116, 0.0014, quantum_glass, root, major_seg=20, minor_seg=6, axis="Y")
    knurled_cylinder("CrimpedCap", (0.0, 0.071, cz), 0.0128, 0.0075, cap_metal, root,
                     teeth=20, depth=0.0012, axis="Y")
    lathe("CapTop", [(0.0, 0.0), (0.0112, 0.0), (0.0105, 0.0025), (0.0, 0.0028)],
          red_label, root, pos=(0.0, 0.0745, cz), segments=20, axis="Y")


build_asset(source, build)
