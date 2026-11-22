"""Build the wall-mounted archive hoist and its moving spreader."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, cylinder, empty, material, panel, tube, build_asset


def build_archive_crane(root):
    paint = material("archive_crane_paint", "B08030", roughness=0.65, metallic=0.2)
    rope = material("archive_crane_cable", "434648", roughness=0.56, metallic=0.72)
    warning = material("archive_hazard_stripes", "C49B31", roughness=0.63)
    steel = material("archive_machined_steel", "687376", roughness=0.52, metallic=0.60)
    dark = material("Graphite frame", "353B3D", roughness=0.68, metallic=0.4)
    rubber = material("Rubber", "292727", roughness=0.9)

    gantry = empty("Gantry", parent=root)
    # Cantilevers bear against the rear wall. Their diagonal braces are above the cage.
    for side, x in (("Left", -0.84), ("Right", 0.84)):
        box(f"{side}WallPlate", (x, -1.185, 3.87), (0.25, 0.085, 0.62), dark, gantry, 0.013)
        for bolt_x in (x - 0.082, x + 0.082):
            for z in (3.62, 4.12):
                cylinder("WallAnchor", (bolt_x, -1.132, z), 0.018, 0.022, steel,
                         gantry, sides=6, axis="Y")
        box(f"{side}Cantilever", (x, -0.49, 4.18), (0.18, 1.46, 0.17), paint, gantry, 0.012)
        brace_tip = (x, -0.07, 4.10)
        brace_foot = (x, -1.14, 3.66)
        brace_length = math.dist(brace_tip, brace_foot)
        angle = math.atan2(brace_tip[2] - brace_foot[2], brace_tip[1] - brace_foot[1])
        brace_mid = tuple((start + end) / 2 for start, end in zip(brace_tip, brace_foot))
        box(f"{side}DiagonalBrace", brace_mid, (0.13, brace_length, 0.12), paint,
            gantry, 0.009, rotation=(angle, 0, 0))
        box(f"{side}HeadPlate", (x, 0.155, 4.05), (0.24, 0.24, 0.29), dark, gantry, 0.01)
        for z in (3.97, 4.13):
            cylinder("HeadPlateBolt", (x, 0.285, z), 0.021, 0.024, steel,
                     gantry, sides=6, axis="Y")

    box("BridgeWeb", (0, 0.12, 4.055), (2.64, 0.22, 0.235), paint, gantry, 0.01)
    for z in (3.92, 4.19):
        box("BridgeFlange", (0, 0.12, z), (2.68, 0.34, 0.038), paint, gantry, 0.008)
    for x in (-1.32, 1.32):
        box("BridgeEndStop", (x, 0.12, 4.05), (0.07, 0.34, 0.25), dark, gantry, 0.012)
        box("EndStopPad", (x * 0.952, 0.12, 4.05), (0.065, 0.16, 0.13),
            rubber, gantry, 0.009)
    for x in (-0.51, 0.51):
        box("WarningPanel", (x, 0.236, 4.055), (0.32, 0.012, 0.13), warning, gantry, 0.005)
        for edge in (-0.109, 0.006):
            stripe = panel("WarningChevron", [(edge - 0.039, -0.060), (edge + 0.015, -0.060),
                                             (edge + 0.085, 0.060), (edge + 0.031, 0.060)],
                           0, 0.002, dark, gantry)
            stripe.location = (x, 0.244, 4.055)
            stripe.rotation_euler.x = math.pi / 2

    trolley = empty("Trolley", parent=root)
    box("HoistBed", (0, -0.065, 4.04), (0.64, 0.56, 0.085), dark, trolley, 0.01)
    box("HoistEndPlate", (0, -0.26, 4.08), (0.48, 0.085, 0.19), paint, trolley, 0.014)
    cylinder("DrumBarrel", (0, -0.11, 4.14), 0.13, 0.32, rope, trolley, sides=28, axis="X")
    for x in (-0.155, 0.155):
        cylinder("DrumFlange", (x, -0.11, 4.14), 0.151, 0.032, dark,
                 trolley, sides=24, axis="X")
    for x in (-0.112, -0.075, -0.038, 0, 0.038, 0.075, 0.112):
        cylinder("DrumWrap", (x, -0.11, 4.14), 0.134, 0.019, steel,
                 trolley, sides=24, axis="X")
    box("GearReductionCase", (0.23, -0.11, 4.12), (0.16, 0.26, 0.26),
        paint, trolley, 0.025)
    cylinder("MotorBody", (0.43, -0.11, 4.12), 0.097, 0.26, dark,
             trolley, sides=24, axis="X")
    for x in (0.355, 0.397, 0.439, 0.481):
        cylinder("CoolingFin", (x, -0.11, 4.12), 0.105, 0.015, dark,
                 trolley, sides=24, axis="X")
    cylinder("FanCover", (0.56, -0.11, 4.12), 0.106, 0.045, paint,
             trolley, sides=24, axis="X", upper=0.087)
    for z in (4.07, 4.095, 4.12, 4.145, 4.17):
        box("FanVent", (0.584, -0.11, z), (0.002, 0.12, 0.008), dark, trolley, 0)
    box("TerminalBox", (0.47, -0.11, 4.235), (0.13, 0.116, 0.065), paint, trolley, 0.01)
    box("StarterEnclosure", (-0.51, -0.09, 4.095), (0.23, 0.26, 0.22),
        paint, trolley, 0.022)
    tube("MotorSupply", [(-0.51, -0.22, 4.03), (-0.51, -0.29, 4.03),
                         (-0.48, -0.35, 4.08), (0.40, -0.35, 4.08),
                         (0.46, -0.29, 4.17), (0.46, -0.17, 4.24)],
         0.013, rubber, trolley, sides=10)
    for x in (-0.105, 0.105):
        cylinder("UpperGuidePulley", (x, -0.04, 4.10), 0.057, 0.026, steel,
                 trolley, sides=20, axis="X")
        box("SheaveGuard", (x, -0.014, 4.113), (0.077, 0.13, 0.095),
            dark, trolley, 0.012)

    spreader = empty("Spreader", parent=root)
    for y in (-0.895, 0.895):
        box("SpreaderSide", (0, y, 2.264), (2.37, 0.105, 0.112),
            paint, spreader, 0.009)
    for x in (-1.14, 1.14):
        box("SpreaderEnd", (x, 0, 2.264), (0.105, 1.73, 0.112),
            paint, spreader, 0.009)
        for y in (-0.895, 0.895):
            box("CornerShoe", (x, y, 2.244), (0.14, 0.105, 0.12),
                dark, spreader, 0.009)
            cylinder("PickupPin", (x, y, 2.22), 0.023, 0.167, steel, spreader,
                     sides=16, axis="X")
            tube("AngledSpreaderStanchion", [(x * 0.92, y * 0.94, 2.315),
                                             (x * 0.125, y * 0.152, 2.65)],
                 0.038, paint, spreader, sides=8)
    box("LowerPulleyBail", (0, 0, 2.65), (0.28, 0.21, 0.13), paint, spreader, 0.016)
    for x in (-0.105, 0.105):
        cylinder("LowerPulley", (x, 0, 2.71), 0.059, 0.043, dark,
                 spreader, sides=20, axis="X")
        cylinder("LowerAxle", (x, 0, 2.71), 0.025, 0.077, steel,
                 spreader, sides=12, axis="X")


if __name__ == "__main__":
    build_asset(source, build_archive_crane)
