"""Generate the lift-out intake bin with an open interior, outlined rim edges, and two grips."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, material


def build(root):
    polymer = material("Workbench intake polymer", "3D636A", .58)
    steel = material("Workbench coated steel", "364042", .66, .12)
    rim_accent = material("Workbench intake rim", "F0A824", .38, .10)
    rim_edge = material("Workbench intake edge", "E8EAEB", .35, .12)

    # Floor base
    box("BinFloor", (0, 0, .014), (.472, .322, .028), polymer, root)

    for side in (-1, 1):
        x = side * .226
        y = side * .151

        # Molded bin walls
        box("LongWall", (x, 0, .095), (.020, .322, .162), polymer, root)
        box("EndWall", (0, y, .095), (.432, .020, .162), polymer, root)

        # Structural lip
        box("LongLip", (x, 0, .174), (.042, .350, .022), polymer, root, .005)
        box("EndLip", (0, y, .174), (.432, .046, .022), polymer, root, .005)

        # High-visibility outlined rim edge strips (container edge highlighting)
        box("LongLipRim", (x, 0, .185), (.044, .354, .007), rim_accent, root, .003)
        box("EndLipRim", (0, y, .185), (.432, .048, .007), rim_accent, root, .003)
        box("LongLipInnerEdge", (side * .214, 0, .178), (.006, .322, .014), rim_edge, root, .002)
        box("EndLipInnerEdge", (0, side * .139, .178), (.432, .006, .014), rim_edge, root, .002)

        # Reinforcing ribs
        for rib in (-.110, -.055, .055, .110):
            box("MoldedRib", (side * .238, rib, .097), (.009, .018, .108), polymer, root)

        # Corner protective edge outline bumpers at all four vertical corners
        for other in (-1, 1):
            box("CornerBumper", (x + side * .007, other * .156, .095), (.016, .016, .162), rim_accent, root, .003)

        # Grip handles
        for peg in (-.095, .095):
            box("GripMount", (peg, y, .195), (.028, .032, .032), steel, root, .005)
        box("Grip", (0, y, .215), (.216, .026, .026), steel, root, .006)

        # Base skids
        box("Skid", (side * .160, 0, .004), (.030, .260, .008), steel, root, .003)


build_asset(source, build)
