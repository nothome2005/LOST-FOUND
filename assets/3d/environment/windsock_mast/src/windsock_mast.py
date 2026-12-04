"""Build an airfield windsock on a striped landing-field mast."""
from pathlib import Path
from math import cos, sin, tau
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material, mesh, tube


def build_windsock(root):
    cream = material("Weathered mast paint", "DED5C4", 0.72, 0.16)
    red = material("Aviation red enamel", "AA3A28", 0.59, 0.22)
    cloth_red = material("Faded windsock orange", "D86238", 0.91)
    cloth_white = material("Windsock canvas", "EBE0BB", 0.94)
    grey = material("Galvanized metal", "848781", 0.52, 0.58)
    rubber = material("Concrete anchor", "746D5E", 0.9)
    lamp = material("Position lamp", "A63821", 0.42, 0.22, 0.55)

    box("Concrete foundation", (0, 0, 0.085), (1.10, 1.10, 0.17), rubber, root, bevel=0.035)
    cylinder("Base flange", (0, 0, 0.20), 0.27, 0.11, grey, root, sides=16)
    for x in (-0.18, 0.18):
        for y in (-0.18, 0.18):
            cylinder("Foundation bolt", (x, y, 0.26), 0.027, 0.052, grey, root, sides=6)
    for i in range(7):
        cylinder("Mast segment " + str(i + 1), (0, 0, 0.245 + (i + 0.5) * 0.70),
                 0.075 - i * 0.004, 0.70, red if i % 2 == 0 else cream, root, sides=14,
                 upper=0.071 - i * 0.004)
    cylinder("Head swivel", (0, 0, 5.23), 0.092, 0.20, grey, root, sides=14)
    cylinder("Obstruction light", (0, 0, 5.38), 0.068, 0.11, lamp, root, sides=14)
    tube("Swivel bracket", [(0, 0, 5.10), (0.20, 0, 5.10), (0.29, 0, 5.01)],
         0.025, grey, root, sides=8)

    profiles = [(0.29, 0, 5.00, .315), (.70, .01, 5.01, .285), (1.17, .045, 4.97, .219),
                (1.63, .12, 4.88, .165), (2.08, .23, 4.73, .130), (2.46, .38, 4.54, .101)]
    sides = 20
    corners = [(cos(step * tau / sides), sin(step * tau / sides)) for step in range(sides)]
    for i, (first, second) in enumerate(zip(profiles, profiles[1:])):
        vertices = [(x, y + radius * c, z + radius * s)
                    for x, y, z, radius in (first, second) for c, s in corners]
        faces = [(edge, edge + sides, (edge + 1) % sides + sides, (edge + 1) % sides)
                 for edge in range(sides)]
        band = mesh("Canvas band " + str(i + 1), vertices, faces,
                    cloth_red if i % 2 == 0 else cloth_white, (0, 0, 0), root)
        for face in band.data.polygons:
            face.use_smooth = True
        band.modifiers.new("Canvas thickness", "SOLIDIFY").thickness = 0.004
    tube("Inlet ring", [(0.287, .315 * c, 5.00 + .315 * s) for c, s in corners],
         0.013, grey, root, closed=True)
    tube("Tail seam", [(2.461, .38 + .101 * c, 4.54 + .101 * s) for c, s in corners],
         0.009, cloth_red, root, closed=True)


build_asset(source, build_windsock)
