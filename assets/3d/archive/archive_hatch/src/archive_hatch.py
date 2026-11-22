"""Build the flush two-leaf archive hatch and the fitted shaft lining."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, cylinder, empty, material, panel, build_asset


def build_archive_hatch(root):
    steel = material("archive_hatch_steel", "64696A", roughness=0.58, metallic=0.65)
    machined = material("archive_machined_steel", "7B8082", roughness=0.45, metallic=0.72)
    warning = material("archive_hazard_stripes", "C49B31", roughness=0.63)
    enamel = material("archive_crane_paint", "B08030", roughness=0.65, metallic=0.2)
    dark = material("Graphite frame", "363B3C", roughness=0.66, metallic=0.4)
    rubber = material("Rubber", "282727", roughness=0.9)

    frame = empty("Frame", parent=root)
    # Build the warning band from adjacent pieces so only one surface is visible at each point.
    for side in (-1, 1):
        box("EndSill", (0, side * 1.118, -0.033), (2.92, 0.211, 0.056),
            dark, frame, 0.008)
        cuts = [-1.4 + i * .14 for i in range(21)]
        diagonal = [cuts[0], *(x + .06 for x in cuts[1:-1]), cuts[-1]]
        for i in range(len(cuts) - 1):
            panel("SillWarningStripe", [(cuts[i], side * 1.057), (cuts[i + 1], side * 1.057),
                                        (diagonal[i + 1], side * 1.207), (diagonal[i], side * 1.207)],
                  -0.007, 0.010, warning if i % 2 == 0 else dark, frame)
        box("SideSill", (side * 1.363, 0, -0.033), (0.192, 2.025, 0.056),
            dark, frame, 0.008)
        for y in (-0.83, -0.42, 0, 0.42, 0.83):
            box("MortisedAnchor", (side * 1.365, y, -0.013), (0.145, 0.12, 0.025),
                machined, frame, 0.004)
            cylinder("SillAnchorHead", (side * 1.365, y, 0.001), 0.022, 0.006,
                     dark, frame, sides=8)
        box("SupportChannel", (0, side * 1.084, -0.105), (4.0, 0.10, 0.12),
            dark, frame, 0.007)
        box("SlideGuide", (0, side * 1.041, -0.049), (3.98, 0.018, 0.032),
            machined, frame, 0.003)
        for x in (-1.63, 1.63):
            cylinder("DriveCylinder", (x, side * 1.096, -0.16), 0.055, 0.38,
                     dark, frame, sides=16, axis="X")
            cylinder("DriveRod", (x * 0.84, side * 1.096, -0.16), 0.024, 0.35,
                     machined, frame, sides=12, axis="X")

    for side, name in ((-1, "DoorLeft"), (1, "DoorRight")):
        leaf = empty(name, parent=root)
        cx = side * 0.635
        box("LeafSkin", (cx, 0, -0.023), (1.188, 2.029, 0.046),
            steel, leaf, 0.007)
        box("LeadChannel", (side * 0.023, 0, -0.026), (0.036, 2.0, 0.046),
            dark, leaf, 0.004)
        box("TailChannel", (side * 1.249, 0, -0.026), (0.040, 2.0, 0.046),
            dark, leaf, 0.004)
        for i in range(8):
            for j in range(13):
                x = cx + (i - 3.5) * 0.147
                y = (j - 6) * 0.145
                if y > .80 and abs(x) < .55:
                    continue
                angle = (1 if (i + j) % 2 == 0 else -1) * math.pi * 0.25
                box("RaisedTread", (x, y, 0.0012), (0.069, 0.016, 0.0035),
                    steel, leaf, 0.0015, rotation=(0, 0, angle))
        # Direction marks remain visible in the aisle while the cage is parked.
        arrow = [(0.12, 0.833), (0.33, 0.833), (0.33, 0.785),
                 (0.49, 0.87), (0.33, 0.955), (0.33, 0.907), (0.12, 0.907)]
        panel("TravelArrow", [(side * x, y) for x, y in arrow], -0.001, 0.006,
              enamel, leaf)
        for y in (-0.977, 0.977):
            box("RollerCarrier", (cx, y, -0.064), (1.22, 0.084, 0.084),
                dark, leaf, 0.006)
            for x in (side * 0.18, side * 1.12):
                cylinder("TrackRoller", (x, y * 1.041, -0.065), 0.03, 0.035,
                         machined, leaf, sides=14, axis="Y")
        for y in (-0.63, -0.21, 0.21, 0.63):
            box("LeafReinforcement", (cx, y, -0.066), (1.19, 0.045, 0.065),
                dark, leaf, 0.003)

    pit = empty("ShaftPit", parent=root)
    upper_lining = material("Shaft upper lining", "1E2226", roughness=0.91)
    middle_lining = material("Shaft middle lining", "14181B", roughness=0.94)
    lower_lining = material("Shaft lower lining", "0B0E10", roughness=0.97)
    guide = material("Shaft guide steel", "292E32", roughness=0.86, metallic=0.15)
    lining = ((-0.035, -2.25, upper_lining), (-2.25, -4.85, middle_lining),
              (-4.85, -8.75, lower_lining))
    for side in (-1, 1):
        for top, bottom, finish in lining:
            center = (top + bottom) / 2
            box("ShaftEndWall", (0, side * 1.092, center), (2.556, .10, top - bottom),
                finish, pit, 0.005)
            box("ShaftSideWall", (side * 1.328, 0, center), (.10, 2.284, top - bottom),
                finish, pit, 0.005)
        for z in (-0.76, -2.25, -3.55, -4.85, -6.25, -7.68):
            box("WallStiffener", (0, side * 1.056, z), (2.55, .053, .12),
                guide, pit, 0.006)
            box("WallStiffener", (side * 1.29, 0, z), (.053, 2.04, .12),
                guide, pit, 0.006)
        for y in (-0.79, 0.79):
            box("GuideRail", (side * 1.269, y, -4.43), (.035, .063, 8.46),
                guide, pit, 0.004)
            cylinder("LandingBuffer", (side * 0.91, y, -8.55), 0.085, 0.28,
                     rubber, pit, sides=16)
    box("ShaftBottom", (0, 0, -8.79), (2.556, 2.084, .08), lower_lining, pit, 0.005)


if __name__ == "__main__":
    build_asset(source, build_archive_hatch)
