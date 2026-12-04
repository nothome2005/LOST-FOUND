"""Generate standing ring binders and banker archive box in Blender."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, box, cylinder, material


def build_archive_binders(root):
    ochre = material("BinderOchre", "D6A844", 0.72)
    cream = material("BinderCream", "E6DAC0", 0.76)
    charcoal = material("BinderCharcoal", "3F4340", 0.70)
    slate_lid = material("BoxLidSlate", "4D524E", 0.74)
    label = material("SpineLabel", "F4EFE2", 0.85)
    ring_dark = material("RingHole", "252725", 0.85)
    cardboard = material("BankerBox", "DDD3BC", 0.82)

    palette = (ochre, cream, ochre, charcoal, cream, ochre, charcoal)
    # 7 standing binders on the right side (x from -0.02 to +0.34), banker box on left (-0.22)
    for i, mat in enumerate(palette):
        bx = -0.03 + i * 0.056
        tilt = 0.03 if i == len(palette) - 1 else 0.0
        box(f"Binder{i:02d}", (bx, 0.0, 0.16), (0.048, 0.25, 0.32), mat, root, bevel=0.004, rotation=(0, tilt, 0))
        box(f"Label{i:02d}", (bx, 0.127, 0.22), (0.030, 0.004, 0.075), label, root, bevel=0.001, rotation=(0, tilt, 0))
        cylinder(f"FingerHole{i:02d}", (bx, 0.127, 0.085), 0.011, 0.006, ring_dark, root, sides=10, axis="Y")

    # Banker archive box with lid on left (-0.23)
    box("BankerBody", (-0.23, 0.0, 0.115), (0.28, 0.24, 0.23), cardboard, root, bevel=0.005)
    box("BankerLid", (-0.23, 0.0, 0.235), (0.296, 0.256, 0.045), slate_lid, root, bevel=0.005)
    box("BankerLabel", (-0.23, 0.122, 0.125), (0.11, 0.004, 0.065), label, root, bevel=0.001)


build_asset(source, build_archive_binders)
