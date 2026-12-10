"""Generate the baggage inspection workbench with a recessed intake opening."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material, mesh


def build(root):
    laminate = material("Workbench laminate", "856442", .66)
    steel = material("Workbench coated steel", "364042", .66, .12)
    rubber = material("Workbench rubber", "383C37", .86)

    # Blender's +X maps to the left of the player-facing bench in the hangar.
    for x in (-.81, .97):
        for y in (-.335, .335):
            box("Upright", (x, y, .43), (.064, .064, .86), steel, root)
            box("Foot", (x, y, .017), (.10, .098, .034), rubber, root)
        box("SideBrace", (x, 0, .245), (.044, .64, .056), steel, root)
    box("RearCrossBrace", (.08, -.333, .245), (1.77, .045, .061), steel, root)
    box("OpeningBayApron", (-.245, .347, .815), (1.27, .047, .097), steel, root)
    box("RearApron", (.08, -.347, .811), (1.78, .047, .100), steel, root)
    box("RearStop", (.08, -.393, .939), (1.89, .026, .066), steel, root)

    # One slab with an open, through-cut socket. Ring faces share their edges.
    outer = [(-.90, -.41), (1.06, -.41), (1.06, .41), (-.90, .41)]
    opening = [(.49, .025), (.99, .025), (.99, .375), (.49, .375)]
    verts = [(x, y, z) for z in (.844, .908) for loop in (outer, opening) for x, y in loop]
    faces = []
    for i in range(4):
        j = (i + 1) % 4
        faces.extend([(i, i + 8, j + 8, j)[::-1], (i + 4, i + 12, j + 12, j + 4),
                      (i + 8, j + 8, j + 12, i + 12), (i, i + 4, j + 4, j)])
    slab = mesh("RecessedCountertop", verts, faces, laminate, (0, 0, 0), root)
    bevel = slab.modifiers.new("Countertop edge", "BEVEL")
    bevel.width = .005
    bevel.segments = 2
    bevel.limit_method = "ANGLE"

    box("OpeningMat", (-.16, .057, .904), (1.14, .64, .015), rubber, root, .009)
    # Dual-opening cradle frame around the two sorting pipe drop shafts (centers at x=0.615 and x=0.865, y=0.224)
    box("IntakeCradleRear", (.74, .085, .723), (.50, .120, .038), steel, root)
    box("IntakeCradleFront", (.74, .340, .723), (.50, .070, .038), steel, root)
    box("IntakeCradleLeft", (.5125, .225, .723), (.045, .160, .038), steel, root)
    box("IntakeCradleCenter", (.740, .225, .723), (.090, .160, .038), steel, root)
    box("IntakeCradleRight", (.9675, .225, .723), (.045, .160, .038), steel, root)
    for x in (.505, .975):
        box("CradleGuide", (x, .20, .787), (.023, .34, .156), steel, root, .004)

    # Broad staging pass in front of the two small organizer cells.
    box("SortingLiner", (.74, -.181, .912), (.48, .377, .008), rubber, root, .003)
    for x in (.496, .984):
        box("TraySide", (x, -.182, .933), (.017, .389, .05), steel, root, .005)
    for y in (-.371, .008):
        box("TrayRim", (.74, y, .927), (.48, .016, .038), steel, root, .004)
    box("OrganizerRail", (.74, -.252, .934), (.473, .015, .052), steel, root, .004)
    box("OrganizerDivider", (.74, -.311, .934), (.015, .108, .052), steel, root, .004)
    for x in (.506, .974):
        for y in (-.338, -.025):
            cylinder("TrayFastener", (x, y, .960), .005, .004, steel, root, sides=8)


build_asset(source, build)
