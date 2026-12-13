"""Generate a high-craft S.T.A.L.K.E.R. Echo/Otklik anomaly detector (Easter egg)."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import hemisphere, knurled_cylinder, lathe, rounded_box, sweep_tube, torus
from instrument_print import Print, decal
from modeling import build_asset, material


def build(root):
    olive = material("Detector olive", "3E4C38", 0.56, 0.24)
    olive_dark = olive
    rubber = material("Detector rubber", "1C201E", 0.80, 0.05)
    steel = material("Detector steel", "98A3A8", 0.30, 0.78)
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
    torus("ReflectorRing", (0.0, 0.028, 0.0385), 0.0115, 0.0022, steel, root, major_seg=28, minor_seg=8)
    scale = Print(256, 128, "171E1B")
    scale.text(128, 15, "ECHO-07", 5, "ECDFA7", centered=True)
    scale.rect(22, 59, 212, 3, "A4AF94")
    for i in range(11):
        scale.rect(25+i*20, 70, 6, 33 if i%5==0 else 17, "ECDFA7" if i<8 else "F05A38")
    decal(root, "HoodMark", scale.ink("Echo calibration"), (0, .04491, .04510),
          .028, .013, rotation=(.48, 0, 0))
    for i in range(4):
        y = .0155+i*.0062
        for side in (-1, 1):
            lathe("LampSocket", [(.0025, 0), (.0022, .0012)], steel, root,
                  pos=(side*.018, y, .0382), segments=14)
            hemisphere("Status", (side*.018, y, .0394), .00165, .00165, .0012,
                       led_amber if i<3 else rubber, root, segments=12, rings_count=4)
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
              rubber, root, pos=(side * 0.021, 0.050, 0.019), segments=18, axis="Y")
        for y in (.052, .057):
            torus("Collar", (side*.021, y, .019), .0067, .0009, steel, root,
                  major_seg=18, minor_seg=6, axis="Y")
        for y in (.010, .042):
            for z, sign in ((.0355, 1), (.0025, -1)):
                lathe("CaseScrew", [(.0023, 0), (.002, .0014)], steel, root,
                      pos=(side*.029, y, z), segments=12, rotation=(math.pi if sign<0 else 0, 0, 0))
                rounded_box("ScrewSlot", (side*.029, y, z+sign*.0014),
                            (.003, .00065, .0003), rubber, root, bevel=.0001, segments=1,
                            rotation=(0, 0, side*.6))
    arch_pts = [(-.021, .058, .019)]
    for i in range(17):
        a = math.pi*i/16
        arch_pts.append((-.022*math.cos(a), .069+.017*math.sin(a), .020+.001*math.sin(a)))
    arch_pts.append((.021, .058, .019))
    sweep_tube("SensorArch", arch_pts, 0.0036, steel, root, sides=10)

    # Side rotary sensitivity dial & rear belt clip
    knurled_cylinder("SensDial", (.0385, .024, .019), .0065, .007, rubber, root,
                     teeth=17, depth=.0008, axis="X")
    lathe("DialCap", [(.0047, 0), (.004, .001)], steel, root,
          pos=(.0418, .024, .019), segments=16, axis="X")
    rounded_box("BeltClip", (0.0, -0.006, 0.0015), (0.018, 0.052, 0.003), steel, root, bevel=0.0008, segments=1)


build_asset(source, build)
