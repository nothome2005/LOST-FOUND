"""Generate a low-profile industrial pneumatic sorting tube designed to sit inside the workbench intake bay."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material, mesh


def _hollow_ring(name, z0, z1, r_inner0, r_outer0, r_inner1, r_outer1, mat, parent, sides=24):
    """Build a hollow ring/collar or flared funnel wall between two Z heights."""
    vertices = []
    for z, r_in, r_out in ((z0, r_inner0, r_outer0), (z1, r_inner1, r_outer1)):
        for i in range(sides):
            ang = i * math.tau / sides
            c, s = math.cos(ang), math.sin(ang)
            vertices.append((r_out * c, r_out * s, z))
        for i in range(sides):
            ang = i * math.tau / sides
            c, s = math.cos(ang), math.sin(ang)
            vertices.append((r_in * c, r_in * s, z))

    faces = []
    lvl = sides * 2
    for i in range(sides):
        j = (i + 1) % sides
        faces.append((i, j, j + lvl, i + lvl))
        faces.append((sides + j, sides + i, sides + i + lvl, sides + j + lvl))
        faces.append((i + lvl, j + lvl, sides + j + lvl, sides + i + lvl))
        faces.append((j, i, sides + i, sides + j))
    return mesh(name, vertices, faces, mat, (0, 0, 0), parent)


def build(root):
    # Match workbench.py exact palette: coated steel (#364042), rubber (#383C37)
    steel = material("Workbench coated steel", "364042", 0.66, 0.12)
    dark_steel = material("Sorting tube housing", "262D2F", 0.58, 0.25)
    rubber = material("Workbench rubber", "383C37", 0.86)
    throat_dark = material("Sorting tube throat", "0A0C0D", 0.94, 0.0)
    rim_accent = material("Sorting tube rim", "2ECC71", 0.28, 0.15, emission=1.6)

    # Rectangular mounting plate seated flush on IntakeCradle (0.235m x 0.32m -> two fit side-by-side in 0.50x0.35 bay)
    box("BayMountPlate", (0, 0, 0.010), (0.232, 0.316, 0.020), steel, root, bevel=0.004)
    box("RubberGasket", (0, 0, 0.022), (0.214, 0.296, 0.006), rubber, root, bevel=0.002)

    # Corner hex bolts on the mounting plate
    for bx in (-0.096, 0.096):
        for by in (-0.136, 0.136):
            cylinder(f"MountBolt_{bx:.2f}_{by:.2f}", (bx, by, 0.024), 0.006, 0.006, dark_steel, root, sides=6)

    # Heavy pneumatic manifold body rising from cradle (z=0.025) to just below tabletop (z=0.165)
    cylinder("LowerManifold", (0, 0, 0.055), 0.098, 0.060, dark_steel, root, sides=24, upper=0.092)
    cylinder("MainPipe", (0, 0, 0.120), 0.088, 0.075, steel, root, sides=24, upper=0.088)

    # Reinforcement collar at tabletop level (z=0.166)
    cylinder("DeckCollar", (0, 0, 0.166), 0.104, 0.018, rubber, root, sides=24, upper=0.104)

    # Flared intake funnel rising cleanly just above the countertop (z=0.172 to 0.210)
    _hollow_ring(
        "FunnelBell",
        z0=0.172, z1=0.208,
        r_inner0=0.078, r_outer0=0.098,
        r_inner1=0.104, r_outer1=0.116,
        mat=steel, parent=root, sides=24,
    )

    # Deep dark suction throat inside the funnel
    cylinder("ThroatCore", (0, 0, 0.155), 0.080, 0.020, throat_dark, root, sides=24)

    # Crisp color-coded glowing rim ring (kept separate via merge_name for Green/Red override)
    rim = _hollow_ring(
        "RimOutline",
        z0=0.206, z1=0.222,
        r_inner0=0.102, r_outer0=0.119,
        r_inner1=0.100, r_outer1=0.116,
        mat=rim_accent, parent=root, sides=24,
    )
    rim["merge_name"] = "RimOutline"


build_asset(source, build)
