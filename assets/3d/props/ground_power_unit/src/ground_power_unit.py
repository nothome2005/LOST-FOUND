"""Build a towable ground power unit for the service yard."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material, tube


def build_ground_power_unit(root):
    shell = material("Weathered ochre enamel", "C89234", 0.68, 0.28)
    edge = material("Faded enamel edges", "E0AF56", 0.65, 0.22)
    steel = material("Galvanized steel", "91958E", 0.50, 0.57)
    frame = material("Charcoal chassis", "313736", 0.74, 0.30)
    rubber = material("Tire rubber", "252727", 0.91)
    dark = material("Radiator recess", "212624", 0.81, 0.19)
    red = material("Rear marker lens", "A33B26", 0.45, 0.16)
    ivory = material("Rating plate", "D2C6A6", 0.70, 0.25)

    box("Chassis", (0, 0, 0.31), (1.14, 2.04, 0.16), frame, root, bevel=0.032)
    box("Engine canopy", (0, 0.075, 0.78), (1.02, 1.71, 0.86), shell, root, bevel=0.075)
    box("Rain lip", (0, 0.075, 1.208), (1.045, 1.74, 0.058), edge, root, bevel=0.025)
    box("Rear grille recess", (0, 0.937, 0.776), (0.76, 0.035, 0.53), dark, root)
    for row in range(11):
        box(f"Rear grille {row + 1}", (0, 0.96, 0.542 + row * 0.046),
            (0.73, 0.035, 0.02), frame, root, bevel=0.003)

    for side in (-1, 1):
        box(f"Access panel {side}", (side * 0.512, -0.15, 0.81),
            (0.034, 0.67, 0.64), edge, root, bevel=0.012)
        box(f"Door handle {side}", (side * 0.538, -0.36, 0.85),
            (0.035, 0.105, 0.052), frame, root)
        for row in range(7):
            box(f"Side vent {side} {row + 1}", (side * 0.519, 0.48, 0.60 + 0.045 * row),
                (0.015, 0.42, 0.02), dark, root, bevel=0.003)
        for axle in (-0.63, 0.63):
            cylinder(f"Tire {side} {axle}", (side * 0.555, axle, 0.22),
                     0.217, 0.154, rubber, root, sides=20, axis="X")
            cylinder(f"Steel hub {side} {axle}", (side * 0.639, axle, 0.22),
                     0.102, 0.032, steel, root, sides=12, axis="X")
        box(f"Rear reflector {side}", (side * 0.395, 1.021, 0.353),
            (0.15, 0.023, 0.072), red, root)

    box("Instrument panel", (0, -0.79, 0.96), (0.53, 0.044, 0.32), frame, root, bevel=0.018)
    box("Identification plate", (0, -0.82, 1.022), (0.38, 0.012, 0.065), ivory, root, bevel=0.002)
    for x in (-0.12, 0.0, 0.12):
        cylinder(f"Connector {x}", (x, -0.82, 0.896), 0.031, 0.034, steel, root, axis="Y")
    tube("Cable loop", [
        (-0.26, -0.825, 0.69), (-0.33, -0.88, 0.45), (-0.20, -0.89, 0.35),
        (0.21, -0.88, 0.36), (0.32, -0.87, 0.51), (0.25, -0.86, 0.68),
        (0.05, -0.87, 0.73), (-0.19, -0.83, 0.69), (-0.28, -0.86, 0.52),
        (-0.13, -0.90, 0.40), (0.18, -0.89, 0.43),
    ], 0.026, rubber, root, sides=10)
    box("Power plug grip", (0.17, -0.89, 0.43), (0.12, 0.075, 0.062), frame, root, bevel=0.012)
    for x in (-0.41, 0.41):
        tube(f"Drawbar {x}", [(x, -0.89, 0.32), (0, -1.30, 0.19)], 0.032, steel, root, sides=8)
    tube("Tow ring", [(-0.06, -1.32, 0.19), (0, -1.40, 0.19), (0.06, -1.32, 0.19),
                       (0, -1.28, 0.19)], 0.017, steel, root, sides=8, closed=True)


build_asset(source, build_ground_power_unit)
