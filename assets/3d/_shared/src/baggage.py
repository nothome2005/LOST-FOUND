"""Five opening baggage silhouettes with a common set of Godot anchors."""

import math
import bpy

from baggage_interior import build_interior_and_open
from baggage_zipper import build_zipper
from modeling import box, cylinder, empty, material, mesh, outline, rings, sphere, tube


# Width, depth, base depth, lid depth, corner radius and Blender preview color.
CASES = {
    "duck_bag": (0.49, 0.34, 0.127, 0.048, 0.090, "C56389"),
    "travel_duffel": (0.63, 0.38, 0.135, 0.115, 0.115, "517C70"),
    "metal_case": (0.53, 0.36, 0.120, 0.043, 0.035, "D38B55"),
    "leather_trunk": (0.65, 0.43, 0.190, 0.074, 0.040, "996642"),
    "spinner_suitcase": (0.42, 0.64, 0.148, 0.087, 0.070, "467990"),
}


def _shell(name, w, d, h, r, shell, liner, origin, parent, direction):
    wall = 0.013
    shoulder = min(h * 0.42, r * 0.60)
    profiles = [
        (0, w - 2 * shoulder, d - 2 * shoulder, max(r - shoulder, 0.010)),
        (shoulder, w, d, r),
        (h, w, d, r),
        (h, w - wall * 2, d - wall * 2, max(r - wall, 0.009)),
        (wall, w - 2 * (shoulder + wall), d - 2 * (shoulder + wall),
         max(r - shoulder - wall, 0.009)),
    ]
    obj = rings("ShellTemplate", profiles, shell, origin, parent, direction)
    vertices = [vertex.co.copy() for vertex in obj.data.vertices]
    faces = [tuple(face.vertices) for face in obj.data.polygons]
    split = 1 + 2 * len(outline(w, d, r))
    paint = mesh(name + "Paint", vertices, faces[:split], shell, origin, parent)
    paint["merge_name"] = name + "Paint"
    mesh(name + "Lining", vertices, faces[split:], liner, origin, parent)
    data = obj.data
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.meshes.remove(data)


def _handle(parent, w, d, seam, dark):
    handle = empty("Handle", (0, d / 2, seam - 0.043), parent)
    span = w * 0.22
    tube("Grip", [(-span, 0.001, 0), (-span * 0.82, 0.043, 0),
                  (-span * 0.61, 0.058, 0), (span * 0.61, 0.058, 0),
                  (span * 0.82, 0.043, 0), (span, 0.001, 0)], 0.013, dark, handle)
    for x in (-span, span):
        box("GripMount", (x, 0, 0), (0.048, 0.024, 0.039), dark, handle, 0.005)


def _lock_mounts(root, kind, w, d, seam):
    if kind == "metal_case":
        empty("LockMountLeft", (-w * .31, d / 2, seam), root)
        empty("LockMountRight", (w * .31, d / 2, seam), root)
    elif kind == "leather_trunk":
        empty("LockMount", (0, d / 2, seam), root)


def _duck_sticker(lid, z, center):
    paper = material("Cream decal backing", "F3E7D0")
    yellow = material("Duck yellow", "F3C64F")
    orange = material("Duck orange", "E48348")
    black = material("Printed ink", "293341")
    x, y = center
    cylinder("Sticker", (x, y, z), 0.044, 0.0018, paper, lid, sides=20)
    sphere("DuckBody", (x - .005, y - .010, z + .001), (.053, .032, .003), yellow, lid)
    sphere("DuckHead", (x + .013, y + .009, z + .001), (.030, .031, .003), yellow, lid)
    sphere("DuckBill", (x + .029, y + .006, z + .002), (.018, .009, .002), orange, lid)
    sphere("DuckEye", (x + .018, y + .014, z + .0025), (.004, .004, .002), black, lid)


def _saturn_sticker(lid, z, center):
    x, y = center
    blue = material("Night decal backing", "2C414F")
    gold = material("Saturn print", "F1CD78")
    cylinder("Sticker", (x, y, z), .048, .0018, blue, lid, sides=20)
    cylinder("Saturn", (x, y, z + .001), .019, .001, gold, lid, sides=16)
    tilt = .52
    path = []
    for i in range(20):
        t = i * math.tau / 20
        u, v = .036 * math.cos(t), .010 * math.sin(t)
        path.append((x + u * math.cos(tilt) - v * math.sin(tilt),
                     y + u * math.sin(tilt) + v * math.cos(tilt), z + .002))
    tube("SaturnRing", path, .0017, gold, lid, closed=True)


def _details(kind, root, lid, front, w, d, h, seam, trim, metal, shell):
    center = d / 2
    top = h + 0.002
    if kind == "duck_bag":
        width = w * 0.66
        pocket = rings("FrontPocket", [(0, width, d * .39, .026),
                                       (.012, width - .014, d * .39 - .014, .025)],
                       shell, (0, center - d * .15, h - .003), lid)
        pocket["merge_name"] = "LidPaint"
        path = [(i * width / 16, center - d * .174 + .034 * (1 - (i / 7) ** 2), top + .010)
                for i in range(-7, 8)]
        tube("PocketZipper", path, .0038, trim, lid, sides=5)
        _duck_sticker(lid, top + .008, (w * .165, center - d * .23))
    elif kind == "travel_duffel":
        for flap, side in ((lid, 1), (front, -1)):
            y = d * .265 * side
            for x in (-w * .272, w * .272):
                tube("Webbing", [(x, .008 * side, .005),
                                 (x, d * .105 * side, top * .86),
                                 (x, d * .385 * side, top * .92)],
                     .011, trim, flap, sides=4)
            tube("CarryStrap", [(-w * .272, y, top), (-.108, y, top + .045),
                                (-.052, y, top + .075), (.052, y, top + .075),
                                (.108, y, top + .045), (w * .272, y, top)],
                 .013, trim, flap, sides=4)
    elif kind == "metal_case":
        alloy = material("Lock alloy", "9BAAB0", .39, .61)
        for x in (-w * .31, w * .31):
            catch = box("LatchCatch", (x, d + .008, .014), (.040, .019, .021), alloy, lid, .004)
            catch["merge_name"] = "LatchCatches"
        for y in (-.25, -.08, .09, .26):
            box("PressedRib", (0, center + d * y, top), (w * .80, .022, .011), metal, lid, .004)
        _saturn_sticker(lid, top + .005, (w * .276, center + d * .035))
    elif kind == "leather_trunk":
        for x in (-w * .315, w * .315):
            box("LeatherStrap", (x, center, top), (.033, d - .045, .010), trim, lid, .003)
            box("StrapBuckle", (x, center + d * .283, top + .008), (.054, .044, .009), metal, lid, .004)
            box("BuckleInset", (x, center + d * .283, top + .014), (.032, .024, .004), trim, lid, .002)
            box("StrapTail", (x, d / 2 - .001, seam * .53), (.034, .015, seam * .91), trim, root)
    else:
        for x in (-.135, -.0675, 0, .0675, .135):
            rib = box("ShellRib", (x, center, top), (.017, d * .71, .014), shell, lid, .005)
            rib["merge_name"] = "LidPaint"
        for x in (-w * .353, w * .353):
            for parent, y, z in ((root, -d / 2 - .020, .028), (lid, -.020, .053)):
                # Follow the chamfer up into the base. Keep the other pair
                # local to the moving lid so the mounts never span the seam.
                if parent == root:
                    box("CasterSaddle", (x, y + .052, z + .030), (.054, .080, .033),
                        trim, parent, .006, rotation=(-.45, 0, 0))
                box("CasterFork", (x, y + .035, z), (.042, .054, .040), trim, parent, .006)
                for side in (-1, 1):
                    box("AxlePlate", (x + side * .016, y + .009, z),
                        (.006, .042, .027), trim, parent, .0025)
                cylinder("CasterWheel", (x, y, z), .028, .025, trim, parent, axis="X", sides=16)
                cylinder("Hub", (x, y, z), .009, .041, metal, parent, axis="X")
            box("RestFoot", (x, d / 2 - .101, .025), (.047, .071, .050), trim, root)
        for x in (-.074, .074):
            box("TrolleyRail", (x, -.013, .046), (.016, d * .70, .023), metal, root, .004)
        box("TrolleyGrip", (0, d / 2 - .024, .051), (.177, .030, .023), trim, root, .006)


def build_case(root, kind):
    w, d, base, h, r, color = CASES[kind]
    shell = material("Shell", color, .45 if kind == "spinner_suitcase" else .72,
                     .22 if kind == "metal_case" else 0)
    trim = material("Binding", "4E3428" if kind == "leather_trunk" else "273540")
    metal = material("Hardware", "CC9E56" if kind == "leather_trunk" else "A8B7BB", .36, .55)
    lining = material("Lining", {
        "duck_bag": "856370", "travel_duffel": "4E605D", "metal_case": "49525D",
        "leather_trunk": "776A4B", "spinner_suitcase": "606978",
    }[kind])
    rubber = material("Feet", "26313B")
    offset = .049 if kind == "spinner_suitcase" else .013
    seam = base + offset
    _shell("Body", w, d, base, r, shell, lining, (0, 0, offset), root, 1)
    front = None
    if kind == "spinner_suitcase":
        hinge = empty("Lid", (-w / 2, 0, seam + .003), root)
        lid = empty("LidFrame", (w / 2, -d / 2, 0), hinge)
    else:
        hinge = empty("Lid", (0, -d / 2, seam + .003), root)
        lid = hinge
    if kind == "travel_duffel":
        front = empty("FrontFlap", (0, d / 2, seam + .003), root)
        for flap, side, name in ((lid, 1, "Lid"), (front, -1, "Front")):
            _shell(name, w, d * .485, h, .052, shell, lining, (0, side * d * .2525, h), flap, -1)
    else:
        _shell("Lid", w, d, h, r, shell, lining, (0, d / 2, h), lid, -1)
    if kind not in ("duck_bag", "spinner_suitcase"):
        tube("ClosureTrack", [(x, y, seam) for x, y in outline(w, d, r)], .0055, trim, root, closed=True)
    _handle(root, w, d, seam, trim)
    _lock_mounts(root, kind, w, d, seam)
    if kind in ("duck_bag", "travel_duffel", "spinner_suitcase"):
        build_zipper(kind, root, lid, front, w, d, seam, h, r, trim, metal)
    _details(kind, root, lid, front, w, d, h, seam, trim, metal, shell)
    for x in (-w * .30, w * .30):
        if kind in ("metal_case", "leather_trunk"):
            cylinder("HingeBarrel", (x, -d / 2, seam), .010, .055, metal, root, axis="X")
        if kind != "spinner_suitcase":
            for y in (-d * .335, d * .335):
                box("Foot", (x, y, offset / 2), (.057, .044, offset), rubber, root, .003)
    if kind == "spinner_suitcase":
        for y in (-d * .32, d * .32):
            cylinder("HingeBarrel", (-w / 2, y, seam), .010, .069, metal, root, axis="Y")
    tag_y = d * .35 if front else d * .776
    tag = empty("BaggageTag", (-w * .27, tag_y, h + .008), lid)
    tag.rotation_euler.z = -.30
    tube("TagLoop", [(-.030, -.029, 0), (-.014, -.038, .006), (.007, -.029, .001)], .0026,
         trim, tag)
    box("Tag", (0, 0, 0), (.045, .068, .004), material("Routing tag", "EDC661"), tag, .004)
    for index, x in enumerate((-.013, -.009, -.003, .003, .007, .013)):
        box("Barcode", (x, .009, .0021), (.002 if index % 2 else .0013, .016, .0005),
            trim, tag, 0)
    box("TagStripe", (0, -.012, .0022), (.029, .003, .0005), trim, tag, 0)
    for i, (x, y) in enumerate(((-.22, -.20), (.22, -.20), (-.22, .20), (.22, .20)), 1):
        empty(f"LootSlot{i:02}", (w * x, d * y, offset + .027), root)
    interior = empty("Interior", (0, 0, offset + .013), root)
    bpy.context.scene.frame_end = build_interior_and_open(
        kind, interior, hinge, lid, front, w, d, base, h, lining, trim)
