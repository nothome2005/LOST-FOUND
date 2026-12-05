"""Generate a high-craft hollow-cuff Pip-Wrist CRT bracelet computer (Fallout Easter egg)."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import hemisphere, knurled_cylinder, lathe, rounded_box, torus
from modeling import build_asset, material


def build(root):
    olive_metal = material("Pip olive cast", "4B5B42", 0.50, 0.34)
    dark_bezel = material("Pip bezel dark", "1F2420", 0.46, 0.28)
    leather_pad = material("Pip inner pad", "3C2C22", 0.78, 0.02)
    crt_green = material("Pip CRT phosphor", "3DFF2A", 0.16, 0.0, emission=1.25, coat=0.8)
    brass_dial = material("Pip brass dial", "C8984C", 0.34, 0.72)
    amber_led = material("Pip amber LED", "FFB300", 0.20, 0.0, emission=1.5)
    steel_clasp = material("Pip steel clasp", "9BA6AA", 0.32, 0.76)

    cy = 0.0
    cz = 0.032

    # True HOLLOW open wearable wrist cuff (thick-walled olive steel gauntlet along Y!)
    cuff_prof = [
        (0.025, -0.044), (0.033, -0.044), (0.036, -0.040), (0.036, 0.040),
        (0.033, 0.044), (0.025, 0.044), (0.025, -0.044),
    ]
    lathe("HollowWristCuff", cuff_prof, olive_metal, root, pos=(0.0, cy, cz), segments=28, axis="Y",
          cap_bottom=False, cap_top=False)
    # Soft dark leatherette inner wrist padding rings at both open ends
    for ey in (-0.043, 0.043):
        torus(f"CuffPad_{ey}", (0.0, ey, cz), 0.028, 0.0042, leather_pad, root,
              major_seg=26, minor_seg=10, axis="Y")
    # Side steel hinge clasps on left/right of gauntlet
    for side in (-1, 1):
        rounded_box(f"SideClasp_{side}", (side * 0.0365, 0.0, cz), (0.006, 0.028, 0.012),
                    steel_clasp, root, bevel=0.0015, segments=2)

    # Chunky beveled olive cast-metal CRT top housing (top around z = 0.076m)
    rounded_box("ScreenHousing", (0.003, 0.0, 0.058), (0.072, 0.082, 0.030), olive_metal, root, bevel=0.005, segments=3)
    # Hooded dark screen bezel frame + gently curved glowing phosphor-green CRT screen
    rounded_box("ScreenBezel", (-0.006, 0.0, 0.071), (0.050, 0.058, 0.009), dark_bezel, root, bevel=0.0025, segments=2)
    hemisphere("CRTScreen", (-0.006, 0.0, 0.073), 0.021, 0.025, 0.0045, crt_green, root,
               segments=20, rings_count=7, upper=True)
    # Subtle horizontal CRT scan-frame accent bars
    rounded_box("CRTBarTop", (-0.006, 0.021, 0.0762), (0.034, 0.0022, 0.0010), dark_bezel, root, bevel=0.0002, segments=1)
    rounded_box("CRTBarBot", (-0.006, -0.021, 0.0762), (0.034, 0.0022, 0.0010), dark_bezel, root, bevel=0.0002, segments=1)

    # 3 knurled brass rotary tuning dials (2 on top right, 1 on side)
    knurled_cylinder("TopDialLarge", (0.028, -0.020, 0.075), 0.0082, 0.0075, brass_dial, root, teeth=18, depth=0.0008)
    knurled_cylinder("TopDialSmall", (0.028, 0.006, 0.075), 0.0065, 0.0070, brass_dial, root, teeth=16, depth=0.0007)
    knurled_cylinder("SideWheel", (0.040, -0.022, 0.058), 0.0095, 0.0055, brass_dial, root,
                     teeth=18, depth=0.0008, axis="X")

    # Analog Geiger meter dial & glowing amber radiation indicator LED
    lathe("GeigerGauge", [(0.0, 0.0), (0.0072, 0.0), (0.0072, 0.0035), (0.0, 0.0035)],
          dark_bezel, root, pos=(0.028, 0.026, 0.0725), segments=16)
    hemisphere("RadLED", (0.028, 0.026, 0.076), 0.0032, 0.0032, 0.0024, amber_led, root,
               segments=12, rings_count=5, upper=True)

    # Slotted Geiger counter speaker grille on right flank
    rounded_box("GeigerFrame", (0.039, 0.010, 0.058), (0.004, 0.032, 0.016), dark_bezel, root, bevel=0.001, segments=2)
    for i in range(5):
        gy = -0.002 + i * 0.006
        rounded_box(f"VentSlot_{i}", (0.0412, gy, 0.058), (0.0015, 0.0024, 0.011), olive_metal, root, bevel=0.0003, segments=1)


build_asset(source, build)
