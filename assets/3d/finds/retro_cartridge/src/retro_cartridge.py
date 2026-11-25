"""Generate a 9999-in-1 retro game cartridge (Dendy / NES Easter egg)."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, material


def build(root):
    grey_plastic = material("Cartridge grey", "9E9E9E", 0.55, 0.05)
    dark_recess = material("Cartridge recess", "616161", 0.65, 0.05)
    label_yellow = material("Cartridge label", "FBC02D", 0.45, 0.0)
    pcb_gold = material("Cartridge gold pins", "D4AF37", 0.25, 0.85)

    # Main cartridge body lying flat
    box("Body", (0, 0.005, 0.011), (0.112, 0.128, 0.020), grey_plastic, root, bevel=0.003)
    # Grip ridges along top left
    for i in range(4):
        box(f"Ridge_{i}", (-0.036, 0.048 - i * 0.010, 0.022), (0.030, 0.005, 0.003), dark_recess, root, bevel=0.001)
    # Recessed yellow/blank label sticker
    box("LabelSticker", (0.012, 0.010, 0.0215), (0.064, 0.092, 0.002), label_yellow, root, bevel=0.001)
    # Exposed gold PCB edge at bottom
    box("PCBEdge", (0, -0.062, 0.011), (0.082, 0.012, 0.006), pcb_gold, root, bevel=0.001)


build_asset(source, build)
