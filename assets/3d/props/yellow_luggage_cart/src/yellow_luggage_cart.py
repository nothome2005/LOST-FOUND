"""Generate yellow flatbed luggage trolley with two static decorative suitcases in Blender."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, box, cylinder, material, tube


def build_yellow_luggage_cart(root):
    yellow = material("CartYellow", "DBA030", 0.50, 0.16)
    steel = material("CartSteel", "6D726E", 0.44, 0.50)
    dark = material("CartDark", "2D2E2A", 0.72, 0.20)
    rubber = material("WheelRubber", "222320", 0.88)
    teal = material("CaseTeal", "2D6D6C", 0.55)
    orange = material("CaseOrange", "C96733", 0.55)
    strap = material("CaseStrap", "2B2B29", 0.78)
    tag_paper = material("TagPaper", "EFE6CC", 0.84)

    # 4 casters under deck (deck top at z=0.22)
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

    # Tubular yellow U-handle at rear end (-Y) + front low guard rail (+Y)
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
    box("FrontStop", (0.0, 0.47, 0.25), (0.54, 0.034, 0.072), yellow, root, bevel=0.005)

    # Decorative Suitcase 1 (Teal) at y = -0.18
    box("TealBody", (-0.01, -0.18, 0.34), (0.48, 0.34, 0.22), teal, root, bevel=0.018, rotation=(0, 0, 0.05))
    box("TealStrap", (-0.01, -0.18, 0.34), (0.49, 0.045, 0.226), strap, root, bevel=0.004, rotation=(0, 0, 0.05))
    box("TealHandle", (-0.01, -0.01, 0.35), (0.14, 0.036, 0.030), dark, root, bevel=0.005, rotation=(0, 0, 0.05))
    box("TealTag", (0.12, 0.0, 0.33), (0.065, 0.008, 0.105), tag_paper, root, bevel=0.001, rotation=(0.15, 0.0, -0.18))

    # Decorative Suitcase 2 (Burnt Orange) at y = +0.23
    box("OrangeBody", (0.02, 0.23, 0.33), (0.46, 0.32, 0.20), orange, root, bevel=0.018, rotation=(0, 0, -0.08))
    box("OrangeStrap", (0.02, 0.23, 0.33), (0.47, 0.045, 0.206), strap, root, bevel=0.004, rotation=(0, 0, -0.08))
    box("OrangeHandle", (0.02, 0.39, 0.34), (0.14, 0.036, 0.030), dark, root, bevel=0.005, rotation=(0, 0, -0.08))
    box("OrangeTag", (-0.10, 0.40, 0.31), (0.065, 0.008, 0.105), tag_paper, root, bevel=0.001, rotation=(0.18, 0.0, 0.22))


build_asset(source, build_yellow_luggage_cart)
