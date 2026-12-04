"""Generate rolling steel wire-mesh luggage cage cart in Blender."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, box, cylinder, material, tube


def build_wire_cage_cart(root):
    steel = material("CageSteel", "828680", 0.45, 0.55)
    dark = material("CageDark", "363835", 0.60, 0.35)
    deck = material("CageDeck", "4E524E", 0.72, 0.25)
    rubber = material("CasterRubber", "242523", 0.85)

    w, d, h = 0.80, 0.48, 1.50
    base_z = 0.13
    # 4 casters
    for sx in (-w * 0.42, w * 0.42):
        for sy in (-d * 0.38, d * 0.38):
            box(f"CasterPlate{sx:.1f}_{sy:.1f}", (sx, sy, 0.112), (0.065, 0.065, 0.014), dark, root, bevel=0.002)
            cylinder(f"Wheel{sx:.1f}_{sy:.1f}", (sx, sy, 0.052), 0.052, 0.032, rubber, root, sides=12, axis="X")

    # Bottom deck + corner uprights (front open at +Y)
    box("BottomDeck", (0, 0, base_z + 0.016), (w, d, 0.032), deck, root, bevel=0.005)
    for sx in (-w * 0.48, w * 0.48):
        for sy in (-d * 0.46, d * 0.46):
            cylinder(f"Post{sx:.1f}_{sy:.1f}", (sx, sy, (base_z + h) * 0.5), 0.015, h - base_z, steel, root, sides=8)

    # Top perimeter rails (3 sides + front crossbar)
    tube("TopRail", [
        (-w * 0.48, d * 0.46, h),
        (-w * 0.48, -d * 0.46, h),
        (w * 0.48, -d * 0.46, h),
        (w * 0.48, d * 0.46, h),
    ], 0.015, steel, root, sides=8)
    tube("TopFrontBar", [(-w * 0.48, d * 0.46, h), (w * 0.48, d * 0.46, h)], 0.012, steel, root, sides=8)
    # Mid shelf at z=0.82
    box("MidShelf", (0, 0, 0.82), (w - 0.04, d - 0.04, 0.022), deck, root, bevel=0.004)

    # Wire grid on back (-Y)
    for ix in range(7):
        x = -w * 0.40 + ix * (w * 0.80 / 6.0)
        cylinder(f"BackV{ix}", (x, -d * 0.46, (base_z + h) * 0.5), 0.005, h - base_z - 0.04, steel, root, sides=6)
    for iz in range(8):
        z = base_z + 0.14 + iz * 0.165
        tube(f"BackH{iz}", [(-w * 0.48, -d * 0.46, z), (w * 0.48, -d * 0.46, z)], 0.005, steel, root, sides=6)

    # Wire grid on left & right sides
    for side in (-1, 1):
        px = side * w * 0.48
        for iy in range(4):
            y = -d * 0.34 + iy * (d * 0.68 / 3.0)
            cylinder(f"SideV{side}_{iy}", (px, y, (base_z + h) * 0.5), 0.005, h - base_z - 0.04, steel, root, sides=6)
        for iz in range(8):
            z = base_z + 0.14 + iz * 0.165
            tube(f"SideH{side}_{iz}", [(px, -d * 0.46, z), (px, d * 0.46, z)], 0.005, steel, root, sides=6)

    # Push handle on +X end
    tube("PushHandle", [(w * 0.52, -0.18, 0.92), (w * 0.58, -0.18, 0.95), (w * 0.58, 0.18, 0.95), (w * 0.52, 0.18, 0.92)],
         0.014, dark, root, sides=8)


build_asset(source, build_wire_cage_cart)
