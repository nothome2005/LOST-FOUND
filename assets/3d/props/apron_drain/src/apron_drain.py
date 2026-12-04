"""Build a framed cast-iron drain grate fitted flush with the apron."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material


def build_apron_drain(root):
    iron = material("Cast iron", "535350", 0.82, 0.48)
    rim = material("Worn frame", "68665C", 0.79, 0.44)
    recess = material("Dark recess", "282B29", 0.94, 0.0)

    box("Recess", (0, 0, 0.001), (1.22, 0.365, 0.006), recess, root, bevel=0.003)
    for side in (-1, 1):
        box(f"Long frame {side}", (0, side * 0.173, 0.013), (1.22, 0.026, 0.026),
            rim, root, bevel=0.004)
        box(f"End frame {side}", (side * 0.596, 0, 0.013), (0.028, 0.325, 0.026),
            rim, root, bevel=0.004)
        for end in (-1, 1):
            cylinder(f"Fastener {side} {end}", (end * 0.577, side * 0.139, 0.019),
                     0.012, 0.009, rim, root, sides=6)
    for index in range(18):
        x = (index - 8.5) * 0.062
        box(f"Cast slat {index + 1}", (x, 0, 0.016), (0.032, 0.326, 0.016),
            iron, root, bevel=0.003, rotation=(0, 0, 0.08))
    box("Center spine", (0, 0, 0.016), (1.18, 0.023, 0.016), iron, root, bevel=0.003)


build_asset(source, build_apron_drain)
