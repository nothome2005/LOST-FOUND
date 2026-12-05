"""Generate a high-craft retro 9999-in-1 game cartridge with exposed green PCB and 16 gold pins."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import extrude_poly, rounded_box
from modeling import build_asset, material


def build(root):
    grey_abs = material("Cartridge grey ABS", "A4A6A2", 0.48, 0.04)
    grey_dark = material("Cartridge dark recess", "6E716D", 0.58, 0.04)
    label_yellow = material("Cartridge label yellow", "F6C12D", 0.34, 0.02, coat=0.45)
    label_red = material("Cartridge label stripe", "C8382B", 0.40, 0.02)
    pcb_green = material("Cartridge PCB green", "1E5B3A", 0.42, 0.12)
    pcb_gold = material("Cartridge gold pins", "DFB73B", 0.22, 0.90)

    # Upper main molded ABS cartridge casing
    rounded_box("UpperShell", (0.0, 0.010, 0.0105), (0.110, 0.114, 0.019), grey_abs, root, bevel=0.0028, segments=2)
    # Slightly narrower lower connector skirt (classic NES/Famicom stepped silhouette)
    rounded_box("LowerSkirtL", (-0.046, -0.052, 0.0105), (0.014, 0.018, 0.017), grey_abs, root, bevel=0.0018, segments=2)
    rounded_box("LowerSkirtR", (0.046, -0.052, 0.0105), (0.014, 0.018, 0.017), grey_abs, root, bevel=0.0018, segments=2)
    rounded_box("ConnectorLipTop", (0.0, -0.052, 0.0175), (0.088, 0.016, 0.003), grey_abs, root, bevel=0.0008, segments=1)
    rounded_box("ConnectorLipBot", (0.0, -0.052, 0.0035), (0.088, 0.016, 0.003), grey_abs, root, bevel=0.0008, segments=1)
    rounded_box("CavityShadow", (0.0, -0.048, 0.0105), (0.084, 0.008, 0.012), grey_dark, root, bevel=0.0005, segments=1)

    # Recessed left-side vertical grip channel + 5 crisp tactile ribs
    rounded_box("GripChannel", (-0.036, 0.012, 0.0198), (0.026, 0.104, 0.0016), grey_dark, root, bevel=0.0005, segments=1)
    for i in range(5):
        ry = 0.050 - i * 0.011
        rounded_box(f"GripRib_{i}", (-0.036, ry, 0.0208), (0.024, 0.0042, 0.0018), grey_abs, root, bevel=0.0006, segments=1)

    # Indented top grip lip + directional insertion triangle arrow at bottom
    rounded_box("TopPullTab", (0.0, 0.062, 0.0202), (0.064, 0.008, 0.0016), grey_dark, root, bevel=0.0005, segments=1)
    extrude_poly("InsertArrow", [(-0.008, -0.032), (0.008, -0.032), (0.0, -0.042)], 0.0196, 0.0010, grey_dark, root)

    # Recessed golden-yellow blank label sticker with crisp vintage red header stripe
    rounded_box("LabelRecess", (0.014, 0.016, 0.0199), (0.064, 0.086, 0.0012), grey_dark, root, bevel=0.0004, segments=1)
    rounded_box("LabelSticker", (0.014, 0.016, 0.0205), (0.060, 0.082, 0.0012), label_yellow, root, bevel=0.0004, segments=1)
    rounded_box("LabelAccent", (0.014, 0.048, 0.0211), (0.056, 0.008, 0.0006), label_red, root, bevel=0.0002, segments=1)

    # Exposed dark-green PCB board inside bottom cavity + 16 distinct gold edge-connector pins
    rounded_box("PCBBoard", (0.0, -0.055, 0.0105), (0.078, 0.016, 0.0030), pcb_green, root, bevel=0.0004, segments=1)
    for i in range(16):
        px = -0.03375 + i * 0.0045
        rounded_box(f"GoldPin_{i}", (px, -0.058, 0.0105), (0.0026, 0.010, 0.0038), pcb_gold, root, bevel=0.0003, segments=1)


build_asset(source, build)
