"""Generate safety-yellow industrial pallet jack in Blender."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, box, cylinder, material, tube


def build_pallet_jack(root):
    yellow = material("JackYellow", "D89C2F", 0.52, 0.18)
    steel = material("JackSteel", "3A3D3B", 0.48, 0.50)
    chrome = material("JackChrome", "B0B3AC", 0.28, 0.80)
    rubber = material("JackRubber", "242523", 0.85)
    red = material("JackRed", "B53B2F", 0.55)

    # Forks extend from y=0.0 to y=+1.10 (pointing +Y), chassis & handle at y=-0.18
    for sx in (-0.195, 0.195):
        box(f"Fork{sx:.2f}", (sx, 0.52, 0.068), (0.15, 1.06, 0.048), yellow, root, bevel=0.006)
        box(f"ForkTip{sx:.2f}", (sx, 1.07, 0.062), (0.13, 0.08, 0.032), yellow, root, bevel=0.005)
        cylinder(f"LoadRoller{sx:.2f}", (sx, 0.94, 0.034), 0.034, 0.072, rubber, root, sides=14, axis="X")
        box(f"Shoulder{sx:.2f}", (sx, -0.02, 0.105), (0.155, 0.14, 0.115), yellow, root, bevel=0.006)

    # Cross yoke + hydraulic pump cylinder
    box("CrossYoke", (0.0, -0.06, 0.11), (0.54, 0.14, 0.11), yellow, root, bevel=0.006)
    cylinder("PumpHousing", (0.0, -0.14, 0.17), 0.068, 0.22, steel, root, sides=14)
    cylinder("PumpPiston", (0.0, -0.14, 0.30), 0.028, 0.16, chrome, root, sides=12)
    cylinder("SteerAxle", (0.0, -0.16, 0.085), 0.022, 0.22, steel, root, sides=10, axis="X")
    for sx in (-0.085, 0.085):
        cylinder(f"SteerWheel{sx:.2f}", (sx, -0.16, 0.085), 0.085, 0.048, rubber, root, sides=16, axis="X")
        cylinder(f"SteerHub{sx:.2f}", (sx, -0.16, 0.085), 0.040, 0.052, yellow, root, sides=10, axis="X")

    # Tall steering handle angled slightly back (-Y)
    h_base = (0.0, -0.16, 0.24)
    h_top = (0.0, -0.32, 1.08)
    tube("HandleShaft", [h_base, h_top], 0.019, yellow, root, sides=8)
    tube("HandleLoop", [
        (-0.09, -0.33, 1.07),
        (-0.11, -0.35, 1.17),
        (0.11, -0.35, 1.17),
        (0.09, -0.33, 1.07),
        (0.0, -0.32, 1.07),
    ], 0.015, rubber, root, sides=8, closed=True)
    box("ReleaseTrigger", (0.0, -0.33, 1.12), (0.06, 0.018, 0.032), red, root, bevel=0.003)


build_asset(source, build_pallet_jack)
