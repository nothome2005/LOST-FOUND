"""Build the archive lift's wall-mounted control station."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, cylinder, empty, material, mesh, panel, rings, build_asset


def turned_profile(name, profiles, z, mat, parent):
    """Revolve a stepped profile around the axis facing the player."""
    sides = 40
    vertices = [
        (radius * math.cos(i * math.tau / sides), depth, -radius * math.sin(i * math.tau / sides))
        for depth, radius in profiles
        for i in range(sides)
    ]
    faces = [tuple(reversed(range(sides)))]
    for start in range(0, len(vertices) - sides, sides):
        for i in range(sides):
            a = start + i
            b = start + (i + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    faces.append(tuple(range(len(vertices) - sides, len(vertices))))
    return mesh(name, vertices, faces, mat, (0, 0, z), parent)


def build_red_button(root):
    housing = material("red_button_housing", "454846", roughness=0.66, metallic=0.3)
    enamel = material("red_button_cap", "B62622", roughness=0.35)
    lamp = material("red_button_lamp", "83C29A", roughness=0.28, emission=0.5)
    warning = material("archive_crane_paint", "D5A73A", roughness=0.68)
    steel = material("archive_machined_steel", "828789", roughness=0.43, metallic=0.6)
    dark = material("Graphite frame", "333634", roughness=0.67, metallic=0.4)
    ivory = material("Warm paper", "DDD2B5", roughness=0.76)

    shell = empty("Box", parent=root)
    box("WallBracket", (0, 0.008, 0), (0.192, 0.016, 0.238), dark, shell, 0.009)
    enclosure = rings("CastEnclosure", [
        (0.011, 0.151, 0.214, 0.018),
        (0.023, 0.178, 0.220, 0.02),
        (0.069, 0.176, 0.219, 0.02),
        (0.081, 0.153, 0.204, 0.015),
    ], housing, (0, 0, 0), shell)
    enclosure.rotation_euler.x = -math.pi / 2
    gasket = rings("CoverGasket", [(0.076, 0.167, 0.219, 0.018),
                                   (0.082, 0.167, 0.219, 0.018)],
                   dark, (0, 0, 0), shell)
    gasket.rotation_euler.x = -math.pi / 2
    cover = rings("CastCover", [(0.083, 0.171, 0.222, 0.018),
                                (0.089, 0.171, 0.222, 0.018),
                                (0.096, 0.154, 0.204, 0.014)],
                  housing, (0, 0, 0), shell)
    cover.rotation_euler.x = -math.pi / 2
    for x in (-0.065, 0.065):
        for z in (-0.091, 0.091):
            cylinder("TorxScrew", (x, 0.097, z), 0.0065, 0.004, steel,
                     shell, sides=14, axis="Y")
            box("ScrewDrive", (x, 0.0993, z), (0.007, 0.0009, 0.0015),
                dark, shell, 0)

    cylinder("ConduitGland", (0, 0.038, -0.114), 0.018, 0.024, steel,
             shell, sides=6)
    cylinder("CableOutlet", (0, 0.037, -0.131), 0.011, 0.016, dark,
             shell, sides=16)
    turned_profile("SafetyCollar", [(0.094, 0.061), (0.098, 0.061),
                                   (0.101, 0.057), (0.1015, 0.036)],
                   -0.014, warning, shell)
    turned_profile("PlungerSeal", [(0.100, 0.032), (0.111, 0.033),
                                  (0.116, 0.029)],
                   -0.014, dark, shell)
    arrow = panel("DirectionMark", [(-0.015, 0), (-0.005, 0), (-0.005, 0.009),
                                   (0.005, 0.009), (0.005, 0), (0.015, 0),
                                   (0, -0.013)],
                  0, 0.001, ivory, shell)
    arrow.rotation_euler.x = math.pi / 2
    arrow.location = (0, 0.097, -0.086)

    button = empty("Button", parent=root)
    turned_profile("MushroomCap", [(0.109, 0.03), (0.116, 0.034), (0.12, 0.046),
                                  (0.125, 0.051), (0.133, 0.053), (0.14, 0.051),
                                  (0.145, 0.046), (0.148, 0.032), (0.149, 0.012)],
                   -0.014, enamel, button)

    lens = empty("Lamp", parent=root)
    turned_profile("IndicatorBezel", [(0.095, 0.019), (0.099, 0.019), (0.103, 0.0155)],
                   0.069, steel, lens)
    turned_profile("FresnelLens", [(0.101, 0.0135), (0.106, 0.0135),
                                   (0.11, 0.0115), (0.112, 0.007)],
                   0.069, lamp, lens)


if __name__ == "__main__":
    build_asset(source, build_red_button)
