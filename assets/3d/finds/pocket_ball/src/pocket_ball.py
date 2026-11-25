"""Generate a red-and-white Pocket Ball container (Pokemon Easter egg) facing Godot -Z."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, cylinder, material, sphere


def build(root):
    red_top = material("Pocket ball red", "E53935", 0.25, 0.10)
    white_bot = material("Pocket ball white", "F5F5F5", 0.28, 0.05)
    black_seam = material("Pocket ball black", "1A1C1E", 0.55, 0.20)

    # Subtle dark rubberized display ring at z = 0 so it sits flush and stable on shelves
    cylinder("BaseRing", (0, 0, 0.004), 0.024, 0.008, black_seam, root, sides=16, upper=0.020)
    # Lower white hemisphere + upper red cap
    sphere("LowerSphere", (0, 0, 0.046), (0.088, 0.088, 0.086), white_bot, root, segments=16, belts=8)
    sphere("UpperCap", (0, 0, 0.049), (0.089, 0.089, 0.084), red_top, root, segments=16, belts=8)
    # Equator seam band & front latch button facing Blender +Y (Godot -Z = front of DisplayShelf)
    cylinder("EquatorBand", (0, 0, 0.047), 0.0455, 0.009, black_seam, root, sides=20)
    cylinder("ButtonRing", (0, 0.043, 0.047), 0.013, 0.007, black_seam, root, sides=16, axis="Y")
    cylinder("ButtonCore", (0, 0.045, 0.047), 0.008, 0.006, white_bot, root, sides=16, axis="Y")


build_asset(source, build)
