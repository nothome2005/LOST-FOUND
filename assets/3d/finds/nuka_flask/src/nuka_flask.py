"""Generate a glowing blue Nuka Flask bottle (Fallout Easter egg)."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, cylinder, material


def build(root):
    quantum_blue = material("Nuka quantum blue", "1EA8FF", 0.18, 0.05, emission=1.5)
    red_band = material("Nuka label red", "C62828", 0.45, 0.10)
    cap_metal = material("Nuka bottle cap", "B0BEC5", 0.35, 0.80)

    # Rocket-style ribbed bottle lying flat along Y (with fins)
    cylinder("BaseBody", (0, -0.042, 0.028), 0.025, 0.055, quantum_blue, root, sides=16, upper=0.029, axis="Y")
    cylinder("UpperBody", (0, 0.012, 0.028), 0.029, 0.055, quantum_blue, root, sides=16, upper=0.018, axis="Y")
    cylinder("Neck", (0, 0.052, 0.028), 0.011, 0.030, quantum_blue, root, sides=12, upper=0.010, axis="Y")
    cylinder("Cap", (0, 0.070, 0.028), 0.012, 0.008, cap_metal, root, sides=14, axis="Y")
    # Red label band around waist
    cylinder("LabelBand", (0, -0.012, 0.028), 0.0298, 0.026, red_band, root, sides=16, axis="Y")


build_asset(source, build)
