"""Generate a Pip-Wrist CRT bracelet computer (Fallout Easter egg)."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material


def build(root):
    olive_cuff = material("Pip olive metal", "4B5A42", 0.58, 0.30)
    dark_bezel = material("Pip bezel dark", "232824", 0.50, 0.25)
    crt_green = material("Pip CRT green", "39FF14", 0.20, 0.0, emission=1.5)
    dial_brass = material("Pip brass dial", "B88B4A", 0.38, 0.65)

    # Wrist cuff base
    cylinder("WristCuff", (0, 0, 0.032), 0.044, 0.092, olive_cuff, root, sides=16, axis="Y")
    # Top CRT housing
    box("ScreenHousing", (0.004, 0.0, 0.062), (0.078, 0.088, 0.034), olive_cuff, root, bevel=0.005)
    box("ScreenBezel", (-0.004, 0.0, 0.076), (0.056, 0.064, 0.010), dark_bezel, root, bevel=0.003)
    box("CRTScreen", (-0.004, 0.0, 0.079), (0.046, 0.054, 0.006), crt_green, root, bevel=0.001)

    # Rotary knobs & Geiger vent
    cylinder("TopKnob", (0.032, -0.022, 0.078), 0.009, 0.010, dial_brass, root, sides=12)
    cylinder("SideKnob", (0.032, 0.020, 0.078), 0.007, 0.010, dial_brass, root, sides=12)
    box("GeigerGrill", (0.042, 0.0, 0.062), (0.008, 0.036, 0.016), dark_bezel, root, bevel=0.001)


build_asset(source, build)
