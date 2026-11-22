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
    # Keep all sill details at floor level and leave the full aperture clear.
    for side in (-1, 1):
        box("EndSill", (0, side * 1.118, -0.028), (2.92, 0.211, 0.056),
            dark, frame, 0.008)
        box("InsetWarning", (0, side * 1.136, 0.0005), (2.83, 0.149, 0.002),
            warning, frame, 0.002)
        for i in range(14):
            x = -1.32 + i * 0.19
            panel("SillWarningChevron", [(x - 0.075, side * 1.065), (x + 0.005, side * 1.065),
                                         (x + 0.075, side * 1.207), (x - 0.005, side * 1.207)],
                  0.0015, 0.001, dark, frame)
        box("SideSill", (side * 1.363, 0, -0.028), (0.192, 2.025, 0.056),
            dark, frame, 0.008)
        for y in (-0.83, -0.42, 0, 0.42, 0.83):
            box("MortisedAnchor", (side * 1.365, y, -0.019), (0.145, 0.12, 0.038),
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
        box("LeafSkin", (cx, 0, -0.023), (1.26, 2.029, 0.046),
            steel, leaf, 0.007)
        box("LeadChannel", (side * 0.023, 0, -0.026), (0.036, 2.0, 0.046),
            dark, leaf, 0.004)
        box("TailChannel", (side * 1.242, 0, -0.026), (0.041, 2.0, 0.046),
            dark, leaf, 0.004)
        for i in range(8):
            for j in range(13):
                x = cx + (i - 3.5) * 0.147
                y = (j - 6) * 0.145
                angle = (1 if (i + j) % 2 == 0 else -1) * math.pi * 0.25
                box("RaisedTread", (x, y, 0.0012), (0.069, 0.016, 0.0035),
                    steel, leaf, 0.0015, rotation=(0, 0, angle))
        # Direction marks remain visible in the aisle while the cage is parked.
        arrow = [(0.12, 0.833), (0.33, 0.833), (0.33, 0.785),
                 (0.49, 0.87), (0.33, 0.955), (0.33, 0.907), (0.12, 0.907)]
        panel("TravelArrow", [(side * x, y) for x, y in arrow], 0.0031, 0.001,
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
    for side in (-1, 1):
        box("ShaftEndWall", (0, side * 1.092, -2.53), (2.62, 0.1, 4.99),
            dark, pit, 0.005)
        box("ShaftSideWall", (side * 1.328, 0, -2.53), (0.10, 2.19, 4.99),
            dark, pit, 0.005)
        for z in (-0.75, -2.06, -3.37, -4.68):
            box("WallStiffener", (0, side * 1.056, z), (2.61, 0.053, 0.12),
                dark, pit, 0.006)
            box("WallStiffener", (side * 1.29, 0, z), (0.053, 2.04, 0.12),
                dark, pit, 0.006)
        for y in (-0.79, 0.79):
            box("GuideRail", (side * 1.269, y, -2.52), (0.035, 0.063, 4.81),
                dark, pit, 0.004)
            box("GuideRailFace", (side * 1.25, y, -2.52), (0.012, 0.038, 4.81),
                machined, pit, 0.002)
            cylinder("LandingBuffer", (side * 0.91, y, -4.87), 0.085, 0.2,
                     rubber, pit, sides=16)
    box("ShaftBottom", (0, 0, -5.04), (2.62, 2.18, 0.08), dark, pit, 0.005)
    box("SumpCover", (0, 0, -4.988), (0.43, 0.37, 0.018), machined, pit, 0.005)
    for i in range(6):
        box("DrainSlot", (0, -0.135 + i * 0.054, -4.978), (0.33, 0.024, 0.006),
            dark, pit, 0.002)


if __name__ == "__main__":
    build_asset(source, build_archive_hatch)
