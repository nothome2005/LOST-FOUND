"""Generate a high-craft hollow-cuff Pip-Wrist CRT bracelet computer (Fallout Easter egg)."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import hemisphere, knurled_cylinder, lathe, rounded_box, torus
from modeling import build_asset, material
from instrument_print import Print, decal


def scope():
    panel = Print(320, 384, "071D18")
    bright, grid = "89FF99", "19533D"
    for x in range(24, 298, 34):
        panel.rect(x, 96, 2, 162, grid)
    for y in range(96, 260, 32):
        panel.rect(24, y, 274, 2, grid)
    panel.text(35, 34, "SIG", 6, bright)
    panel.text(190, 40, "081", 5, bright)
    panel.rect(24, 85, 272, 3, bright)
    panel.rect(24, 268, 272, 3, bright)
    last = 176
    for x in range(25, 296):
        t = x-160
        y = round(176-57*math.sin(t*.115)*math.exp(-(t/69)**2)-5*math.sin(t*.24))
        panel.rect(x-2, min(y, last)-6, 6, abs(y-last)+13, "228950")
        panel.rect(x, min(y, last)-2, 3, abs(y-last)+5, bright)
        last = y
    panel.text(36, 295, "PWR", 4, bright)
    for i in range(10):
        panel.rect(121+i*16, 292, 12, 34, bright if i<8 else grid)
    panel.rect(38, 343, 244, 4, grid)
    panel.pixels[::4, :, :3] //= 2
    return panel.ink("Phosphor trace", emission=.75)


def build(root):
    olive_metal = material("Pip olive cast", "4B5B42", 0.50, 0.34)
    dark_bezel = material("Pip bezel dark", "1F2420", 0.46, 0.28)
    brass_dial = material("Pip brass dial", "C8984C", 0.34, 0.72)
    amber_led = material("Pip amber LED", "FFB300", 0.20, 0.0, emission=1.5)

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
        torus(f"CuffPad_{ey}", (0.0, ey, cz), 0.028, 0.0042, dark_bezel, root,
              major_seg=26, minor_seg=10, axis="Y")
    # Hinge barrels, brass locking tongue and pivot pins.
    for side in (-1, 1):
        rounded_box(f"SideClasp_{side}", (side * 0.0365, 0.0, cz), (0.006, 0.028, 0.012),
                    dark_bezel, root, bevel=0.0015, segments=2)
        rounded_box("Latch", (side*.0396, 0, cz), (.0025, .015, .009),
                    brass_dial, root, bevel=.001, segments=2)
        for y in (-.011, .011):
            lathe("Pivot", [(.0022, 0), (.0022, .002)], brass_dial, root,
                  pos=(side*.039, y, cz), segments=12,
                  rotation=(0, side*math.pi/2, 0))
        lathe("Hinge", [(.002, -.010), (.002, .010)], brass_dial, root,
              pos=(side*.037, 0, cz-.0058), axis="Y", segments=12)
        for y in (-.003, 0, .003):
            rounded_box("ThumbNotch", (side*.0408, y, cz), (.0006,.0013,.006),
                        dark_bezel, root, bevel=.0002, segments=1)

    # Chunky beveled olive cast-metal CRT top housing (top around z = 0.076m)
    rounded_box("ScreenHousing", (0.003, 0.0, 0.058), (0.072, 0.082, 0.030), olive_metal, root, bevel=0.005, segments=3)
    # Hooded dark screen bezel frame + gently curved glowing phosphor-green CRT screen
    rounded_box("ScreenBezel", (-0.006, 0.0, 0.071), (0.050, 0.058, 0.009), dark_bezel, root, bevel=0.0025, segments=2)
    decal(root, "CRTScreen", scope(), (-.006, 0, .07565), .042, .050, dome=.0031)
    for side in (-1, 1):
        rounded_box("HoodLip", (-.006, side*.0264, .0756), (.043, .0026, .0026),
                    olive_metal, root, bevel=.001, segments=2)
        for y in (-.026, .026):
            lathe("BezelScrew", [(.0013, 0), (.001, .0008)], brass_dial, root,
                  pos=(-.006+side*.0228, y, .0753), segments=10)

    # 3 knurled brass rotary tuning dials (2 on top right, 1 on side)
    knurled_cylinder("TopDialLarge", (0.028, -0.020, 0.075), 0.0082, 0.0075, brass_dial, root, teeth=18, depth=0.0008)
    knurled_cylinder("TopDialSmall", (0.028, 0.006, 0.075), 0.0065, 0.0070, brass_dial, root, teeth=16, depth=0.0007)
    for y, z in ((-.020, .0788), (.006, .07855)):
        rounded_box("DialIndex", (.028, y+.0028, z), (.0013, .004, .0006), dark_bezel,
                    root, bevel=.00015, segments=1)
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
