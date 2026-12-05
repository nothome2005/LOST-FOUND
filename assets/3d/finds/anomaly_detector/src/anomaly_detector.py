"""Generate a high-craft S.T.A.L.K.E.R. Echo/Otklik anomaly detector (Easter egg)."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import hemisphere, lathe, rounded_box, sweep_tube, torus
from modeling import build_asset, material


def build(root):
    olive = material("Detector olive", "3E4C38", 0.56, 0.24)
    olive_dark = material("Detector olive dark", "2B3527", 0.62, 0.18)
    rubber = material("Detector rubber", "1C201E", 0.80, 0.05)
    steel = material("Detector steel", "98A3A8", 0.30, 0.78)
    ceramic = material("Detector ceramic", "D6CFC2", 0.42, 0.04)
    led_amber = material("Detector LED", "FFB300", 0.16, 0.0, emission=1.7, coat=0.8)

    # Ergonomic beveled Soviet field-instrument casing
    rounded_box("MainBody", (0.0, -0.004, 0.019), (0.072, 0.114, 0.034), olive, root, bevel=0.006, segments=3)
    # Recessed lower ribbed black rubberized grip sleeve
    rounded_box("GripWrap", (0.0, -0.026, 0.019), (0.077, 0.056, 0.036), rubber, root, bevel=0.005, segments=3)
    for i in range(4):
        gy = -0.044 + i * 0.012
        rounded_box(f"GripRib_{i}", (0.0, gy, 0.0375), (0.068, 0.004, 0.0025), olive_dark, root, bevel=0.0008, segments=1)

    # Upper recessed sensor bay with parabolic metallic reflector & domed glowing amber pulse-LED
    rounded_box("SensorBay", (0.0, 0.028, 0.0355), (0.046, 0.034, 0.006), rubber, root, bevel=0.002, segments=2)
    torus("ReflectorRing", (0.0, 0.028, 0.0385), 0.0115, 0.0022, steel, root, major_seg=20, minor_seg=8)
    hemisphere("PulseLED", (0.0, 0.028, 0.0382), 0.0085, 0.0085, 0.0065, led_amber, root,
               segments=18, rings_count=8, upper=True)
    # Slightly lifted hinged protective top radar hood
    rounded_box("FlipHood", (0.0, 0.046, 0.043), (0.044, 0.016, 0.0045), olive_dark, root,
                bevel=0.0015, segments=2, rotation=(0.48, 0.0, 0.0))

    # Slotted acoustic beeper grille beside the sensor bay
    for i in range(4):
        sx = -0.016 + i * 0.0105
        rounded_box(f"BeeperSlot_{i}", (sx, 0.006, 0.0365), (0.0035, 0.009, 0.0016), rubber, root, bevel=0.0004, segments=1)

    # Curved twin-prong heavy steel sensor antenna arch with ceramic insulator bushings
    for side in (-1, 1):
        lathe(f"Bushing_{side}", [(0.0, 0.0), (0.0068, 0.0), (0.0068, 0.008), (0.0052, 0.010), (0.0, 0.010)],
              ceramic, root, pos=(side * 0.021, 0.052, 0.019), segments=14, axis="Y")
    arch_pts = [
        (-0.021, 0.058, 0.019), (-0.024, 0.074, 0.020), (-0.016, 0.084, 0.021),
        (0.0, 0.086, 0.021), (0.016, 0.084, 0.021), (0.024, 0.074, 0.020), (0.021, 0.058, 0.019),
    ]
    sweep_tube("SensorArch", arch_pts, 0.0036, steel, root, sides=10)

    # Side rotary sensitivity dial & rear belt clip
    lathe("SensDial", [(0.0, 0.0), (0.0065, 0.0), (0.0065, 0.005), (0.0, 0.005)],
          rubber, root, pos=(0.037, 0.024, 0.019), segments=14, axis="X")
    rounded_box("BeltClip", (0.0, -0.006, 0.0015), (0.018, 0.052, 0.003), steel, root, bevel=0.0008, segments=1)


build_asset(source, build)
