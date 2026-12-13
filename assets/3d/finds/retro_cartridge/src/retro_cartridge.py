"""Generate a high-craft retro 9999-in-1 game cartridge with exposed green PCB and 16 gold pins."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

import math

from find_mesh import extrude_poly, lathe, rounded_box
from instrument_print import Print, decal
from modeling import build_asset, material


def artwork():
    # The upper three quarters of this print are the front. Reserve the bottom for service data.
    art = Print(384, 704, "211B49")
    gold, cream, coral, ink = "FFBD35", "FFF5BF", "EA463E", "211B49"
    art.rect(0, 0, 384, 528, gold)
    art.rect(9, 9, 366, 510, ink)
    art.rect(16, 16, 352, 48, coral)
    art.text(192, 22, "ARCADE MIX", 5, cream, centered=True)
    for x, y, tint in ((30, 96, coral), (26, 90, "9B322D"), (22, 84, cream)):
        art.text(x, y, "9999", 14, tint)
    art.rect(102, 200, 180, 50, gold)
    art.text(192, 204, "IN-1", 6, ink, centered=True)
    for x in (24, 294):
        for y in (210, 224, 238):
            art.rect(x, y, 66, 6, coral)
    # Pixel sunset behind layered mountains and a receding highway.
    for y in range(260, 464, 4):
        art.rect(16, y, 352, 4, ("432061", "882C6C", "CC4264", "F56B44", gold)[(y-260)//44])
        if abs(y-364)<88 and (y<364 or y%16!=0):
            r = int(math.sqrt(88**2-(y-364)**2))
            art.rect(192-r, y, r*2, 4, cream if y<328 else gold)
    for x in range(16, 368, 8):
        y = 384 - abs(x-192)//3 + round(18*math.sin(x*.07))
        art.rect(x, y//8*8, 8, 464-y//8*8, "673065")
        y = 408 - abs(x-192)//2 + round(14*math.sin(x*.1))
        art.rect(x, y//8*8, 8, 464-y//8*8, ink)
    for y in range(392, 464, 4):
        r = 12+(y-392)*2
        art.rect(192-r, y, 2*r, 4, coral)
        art.rect(200-r, y, 2*r-16, 4, "393065")
        if y%20<12:
            art.rect(189, y, 6, 4, cream)
    art.text(192, 476, "8 BIT / VOL. 1", 4, cream, centered=True)
    art.rect(0, 528, 384, 176, "DDDDCF")
    art.text(20, 545, "KEEP DRY", 5, ink)
    art.rect(20, 591, 344, 4, ink)
    art.text(20, 606, "DO NOT OPEN", 4, ink)
    art.text(20, 658, "X-9999", 4, ink)
    for i in range(30):
        art.rect(187+i*6, 644, 1+(i*i+2*i)%5, 42, ink)
    return art.ink("Arcade print")


def build(root):
    grey_abs = material("Cartridge grey ABS", "A4A6A2", 0.48, 0.04)
    grey_dark = material("Cartridge dark recess", "6E716D", 0.58, 0.04)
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

    # Printed front label and reverse service label.
    rounded_box("LabelRecess", (0.014, 0.016, 0.0199), (0.064, 0.086, 0.0012), grey_dark, root, bevel=0.0004, segments=1)
    ink = artwork()
    decal(root, "FrontLabel", ink, (.014, .016, .02064), .060, .082, uv=(0, .25, 1, .75))
    rounded_box("ServiceFrame", (0, .006, .001), (.072, .036, .0012),
                grey_dark, root, bevel=.0005, segments=2)
    decal(root, "ServiceLabel", ink, (0, .006, .00025), .068, .032, rotation=(0, math.pi, 0),
          uv=(0, 0, 1, .25))
    for x in (-.044, .044):
        for y in (-.032, .054):
            lathe("ScrewWell", [(.004, 0), (.0046, .001)], grey_dark, root,
                  pos=(x, y, .0002), segments=18)
            lathe("Fastener", [(.0026, 0), (.003, .0006)], grey_abs, root,
                  pos=(x, y, .00005), segments=14)
            for angle in (.35, .35+math.pi/2):
                rounded_box("Cross", (x, y, -.00005), (.0038, .0007, .00025),
                            grey_dark, root, bevel=.0001, segments=1, rotation=(0, 0, angle))
    rounded_box("PullRecess", (0, .049, .001), (.066, .023, .0012),
                grey_dark, root, bevel=.0005, segments=2)
    for i in range(3):
        rounded_box("PullRib", (0, .042+i*.007, .0005), (.059, .003, .002),
                    grey_abs, root, bevel=.0008, segments=2)

    # Exposed dark-green PCB board inside bottom cavity + 16 distinct gold edge-connector pins
    rounded_box("PCBBoard", (0.0, -0.055, 0.0105), (0.078, 0.016, 0.0030), pcb_green, root, bevel=0.0004, segments=1)
    for i in range(16):
        px = -0.03375 + i * 0.0045
        rounded_box(f"GoldPin_{i}", (px, -0.058, 0.0105), (0.0026, 0.010, 0.0038), pcb_gold, root, bevel=0.0003, segments=1)


build_asset(source, build)
