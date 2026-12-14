"""Generate interactive yellow flatbed luggage pushcart without static suitcases."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, box, cylinder, material, tube


def build_luggage_pushcart(root):
    yellow = material("CartYellow", "DBA030", 0.50, 0.16)
    steel = material("CartSteel", "6D726E", 0.44, 0.50)
    dark = material("CartDark", "2D2E2A", 0.72, 0.20)
    rubber = material("WheelRubber", "222320", 0.88)

    # 4 casters under deck (deck top at z=0.227)
    for sx in (-0.23, 0.23):
        for sy in (-0.36, 0.36):
            box(f"Fork{sx:.2f}_{sy:.2f}", (sx, sy, 0.115), (0.068, 0.076, 0.052), steel, root, bevel=0.003)
            cylinder(f"Wheel{sx:.2f}_{sy:.2f}", (sx, sy, 0.068), 0.068, 0.038, rubber, root, sides=16, axis="X")
            cylinder(f"Hub{sx:.2f}_{sy:.2f}", (sx, sy, 0.068), 0.030, 0.044, yellow, root, sides=12, axis="X")

    # Yellow flatbed perimeter + rubber mat deck
    box("FrameDeck", (0.0, 0.0, 0.185), (0.62, 1.00, 0.064), yellow, root, bevel=0.012)
    box("RubberMat", (0.0, 0.0, 0.220), (0.55, 0.91, 0.014), rubber, root, bevel=0.004)
    for i in range(5):
        ry = -0.34 + i * 0.17
        box(f"Rib{i}", (0.0, ry, 0.229), (0.52, 0.032, 0.006), dark, root, bevel=0.002)

    # Tubular yellow U-handle at rear end (-Y in Blender = +Z in Godot) + front low guard rail
    tube("PushHandle", [
        (-0.26, -0.44, 0.21),
        (-0.26, -0.44, 0.86),
        (-0.23, -0.47, 0.94),
        (0.23, -0.47, 0.94),
        (0.26, -0.44, 0.86),
        (0.26, -0.44, 0.21),
    ], 0.022, yellow, root, sides=8)
    tube("HandleGrip", [(-0.18, -0.47, 0.94), (0.18, -0.47, 0.94)], 0.026, rubber, root, sides=8)
    tube("MidBar", [(-0.26, -0.44, 0.56), (0.26, -0.44, 0.56)], 0.014, yellow, root, sides=6)
    box("FrontStop", (0.0, 0.47, 0.255), (0.54, 0.034, 0.078), yellow, root, bevel=0.005)
    for sx in (-0.28, 0.28):
        box(f"SideRail{sx:.2f}", (sx, 0.02, 0.245), (0.026, 0.84, 0.056), yellow, root, bevel=0.004)


build_asset(source, build_luggage_pushcart)
