"""Separate baggage locks with mechanical pivots for Godot scenes."""

import math

import bpy

from modeling import box, cylinder, empty, material, mesh, tube


def _zipper(root, dark, metal, highlight):
    box("SliderBody", (0, .001, 0), (.029, .018, .015), metal, root, .004)
    box("Bridge", (0, .011, .002), (.014, .011, .011), dark, root, .002)
    hinge = empty("PullTab", (0, .017, .001), root)
    cylinder("PullPin", (0, 0, 0), .003, .016, highlight, hinge, sides=8, axis="X")
    for x in (-.007, .007):
        box("PinLink", (x, 0, -.003), (.004, .004, .007), metal, hinge, .001)
    tube("PullLoop", [(-.008, 0, -.006), (-.010, .005, -.023), (-.006, .008, -.032),
                      (.006, .008, -.032), (.010, .005, -.023), (.008, 0, -.006)],
         .0025, metal, hinge, closed=True)
    box("GripTip", (0, .008, -.030), (.019, .006, .009), metal, hinge, .002)


def _toggle(root, dark, metal, highlight):
    box("MountingPlate", (0, .008, -.023), (.056, .019, .045), dark, root, .004)
    for x in (-.018, .018):
        cylinder("Rivet", (x, .021, -.036), .004, .005, highlight, root, sides=8, axis="Y")
    lever = empty("Lever", (0, .022, -.035), root)
    cylinder("HingePin", (0, 0, 0), .006, .053, highlight, lever, sides=10, axis="X")
    box("ToggleLever", (0, .007, .019), (.037, .012, .046), metal, lever, .005)
    # Closed eye on the moving lever, with a clear opening for both fittings.
    tube("LatchEye", [(0, .011, .010), (0, .024, .010), (0, .028, .012),
                      (0, .029, .015), (0, .029, .023), (0, .027, .027),
                      (0, .024, .028), (0, .011, .028)], .0022, highlight, lever, sides=10)
    tube("Hook", [(-.013, .006, .032), (-.013, .002, .052), (.013, .002, .052), (.013, .006, .032)],
         .0031, highlight, lever)
    for frame, angle in ((1, 0), (5, 12), (12, -79), (15, -71)):
        lever.rotation_euler.x = math.radians(angle)
        lever.keyframe_insert(data_path="rotation_euler", frame=frame)
    lever.animation_data.action.name = "Release"


def _number(dial, digit, angle, radius, ink):
    name = f"Number{digit}"
    font = bpy.data.curves.new(name, "FONT")
    font.body = str(digit)
    font.offset = .02
    text = bpy.data.objects.new(name, font)
    bpy.context.collection.objects.link(text)
    evaluated = text.evaluated_get(bpy.context.evaluated_depsgraph_get())
    glyph = bpy.data.meshes.new_from_object(evaluated)
    bpy.data.objects.remove(text, do_unlink=True)
    bpy.data.curves.remove(font)

    left = min(vertex.co.x for vertex in glyph.vertices)
    right = max(vertex.co.x for vertex in glyph.vertices)
    bottom = min(vertex.co.y for vertex in glyph.vertices)
    top = max(vertex.co.y for vertex in glyph.vertices)
    scale = .0155 / (top - bottom)
    for vertex in glyph.vertices:
        vertex.co.x = (vertex.co.x - (left + right) / 2) * scale
        vertex.co.y = (vertex.co.y - (bottom + top) / 2) * scale
    glyph.materials.append(ink)
    number = bpy.data.objects.new(name, glyph)
    bpy.context.collection.objects.link(number)
    number.parent = dial
    number.location = (0, radius * math.cos(angle), radius * math.sin(angle))
    number.rotation_euler = (-math.pi / 2 - angle, math.pi, 0)


def _combination(root, dark, metal, highlight):
    drum_center = (0, .029, .002)
    read_angle = math.radians(50)
    radius = .027
    step = math.tau / 10
    face_radius = radius * math.cos(step / 2)
    box("Backplate", (0, .005, 0), (.121, .015, .054), metal, root, .004)
    for x in (-.055, .055):
        cylinder("EndCap", (x, *drum_center[1:]), .031, .009, metal, root, sides=24, axis="X")

    # The case is inspected from the lock side, so +X is on the player's left.
    ink = material("Ivory dial markings", "FFF1D7", .78, emission=.6)
    dial_angles = [read_angle + (index - .5) * step for index in range(10)]
    for index, x in enumerate((.033, 0, -.033), 1):
        dial = empty(f"Dial{index:02}", (x, *drum_center[1:]), root)
        vertices = [(side * .013, radius * math.cos(angle), radius * math.sin(angle))
                    for side in (-1, 1) for angle in dial_angles]
        faces = [(i, (i + 1) % 10, (i + 1) % 10 + 10, i + 10) for i in range(10)]
        mesh("NumberDrum", vertices, faces, dark, (0, 0, 0), dial)
        for side in (-1, 1):
            cylinder("DrumRim", (side * .013, 0, 0), .0275, .0025, highlight, dial, sides=30, axis="X")
        for digit in range(10):
            _number(dial, digit, read_angle - digit * step, face_radius + .0003, ink)

    # The housing covers the neighbouring digits and frames the active row.
    opening = math.radians(23)
    angles = [read_angle + opening + (math.tau - 2 * opening) * index / 28 for index in range(29)]
    vertices = [(x, r * math.cos(angle), r * math.sin(angle))
                for x, r in ((-.051, .031), (.051, .031), (.051, .0285), (-.051, .0285))
                for angle in angles]
    stride = len(angles)
    faces = []
    for side in range(4):
        a = side * stride
        b = (side + 1) % 4 * stride
        faces.extend((a + i, a + i + 1, b + i + 1, b + i) for i in range(stride - 1))
    faces.extend([(0, stride, stride * 2, stride * 3),
                  (stride * 4 - 1, stride * 3 - 1, stride * 2 - 1, stride - 1)])
    mesh("ReadoutHousing", vertices, faces, metal, drum_center, root)


LOCKS = {
    "zipper_pull": _zipper,
    "toggle_latch": _toggle,
    "combination_lock": _combination,
}


def _padlock(root, dark, metal, highlight):
    """Compact brass-and-steel luggage padlock with animated pivoting shackle."""
    brass = material("Padlock brass", "CFA352", .35, .74)
    steel = material("Shackle steel", "B8C5CA", .28, .82)
    keyway = material("Keyway slot", "1E2429", .72, .15)

    # Origin (0, 0, 0) sits at the shackle hook center so the lock hangs naturally from a zipper/latch.
    shackle_pivot = empty("Shackle", (-.0095, 0, -.005), root)
    from find_mesh import sweep_tube
    arch = [(.0095 * (1 - math.cos(theta)), 0, .0085 + .0095 * math.sin(theta))
            for theta in (i * math.pi / 16 for i in range(17))]
    sweep_tube("ShackleArc", [(0, 0, -.004), *arch, (.019, 0, -.004)],
               .0027, steel, shackle_pivot, sides=10)

    # Lock body hanging below the shackle arch
    body_z = -.025
    box("PadlockBody", (0, 0, body_z), (.033, .015, .034), brass, root, .003)
    box("TopCollar", (0, 0, body_z + .0155), (.0342, .0162, .0045), dark, root, .0015)
    box("BottomCollar", (0, 0, body_z - .0155), (.0342, .0162, .0045), dark, root, .0015)
    for x in (-.0095, .0095):
        cylinder("ShackleCollar", (x, 0, body_z + .0185), .0042, .003, steel, root, sides=12)
    for side in (-1, 1):
        # Front (+Y -> Godot -Z) and back (-Y -> Godot +Z) keyway plates
        cylinder("KeyCylinder", (0, side * .0076, body_z), .0072, .0018, highlight, root, sides=14, axis="Y")
        box("KeySlot", (0, side * .0083, body_z), (.0020, .0016, .0082), keyway, root, .0004)
        # Subtle side grip flutes
        for gz in (-.006, 0.0, .006):
            box("SideGroove", (side * .0166, 0, body_z + gz), (.0014, .010, .0020), dark, root, .0004)

    for frame, dz, ang in ((1, 0.0, 0.0), (5, .0075, 0.0), (14, .0085, 52.0)):
        shackle_pivot.location = (-.0095, 0, -.005 + dz)
        shackle_pivot.rotation_euler.y = math.radians(ang)
        shackle_pivot.keyframe_insert(data_path="location", frame=frame)
        shackle_pivot.keyframe_insert(data_path="rotation_euler", frame=frame)
    shackle_pivot.animation_data.action.name = "Release"
    bpy.context.scene.frame_end = 15


def _security_seal(root, dark, metal, highlight):
    """Tamper-evident pull-tight security zip-tie seal with serial flag and snapping loop."""
    seal_red = material("Seal polymer red", "C9372C", .46, .05)
    seal_strap = material("Seal strap crimson", "D64B3E", .50, .04)
    flag_cream = material("Seal tag cream", "F0DF9B", .52, .0)
    ink_dark = material("Seal ink", "222A30", .70, .05)

    # Locking ratchet head on the left (-X), loop curving over (+Z), tail extending down-left
    head = empty("SealHeadGroup", (0, 0, 0), root)
    box("LockingHead", (-.013, .001, -.004), (.011, .0085, .0115), seal_red, head, .002)
    box("HeadCollar", (-.013, .001, .0025), (.0085, .0065, .0035), dark, head, .001)

    # High-contrast tamper flag protruding cleanly to the left of the locking head
    box("TamperFlag", (-.027, .001, -.004), (.022, .0028, .0135), flag_cream, head, .0012)
    for y_sign in (-1, 1):
        box("FlagHeader", (-.027, .001 + y_sign * .0015, -.0005), (.017, .0006, .0024), seal_red, head, 0)
        for bx in (-.033, -.029, -.026, -.022, -.019):
            box("FlagBarcode", (bx, .001 + y_sign * .0015, -.0062), (.0014, .0006, .0048), ink_dark, head, 0)

    # Ribbed tail sticking out of the bottom of the locking head
    tail_pts = [(-.013, .001, -.009), (-.014, .001, -.019), (-.017, .001, -.031), (-.020, .001, -.039)]
    tube("SealTail", tail_pts, .0015, seal_strap, head, sides=6)
    for tz in (-.014, -.019, -.024, -.029, -.034):
        tx = -.013 - (-.009 - tz) * .22
        box("TailTooth", (tx, .001, tz), (.0036, .0038, .0012), seal_red, head, .0003)

    # Two snapping halves of the security loop (meet cleanly at the top-right apex)
    left_loop = empty("SealLoopLeft", (-.013, .001, .001), root)
    tube("LoopArcLeft", [
        (0, 0, 0),
        (-.001, 0, .011),
        (.005, 0, .017),
        (.014, 0, .0175),
    ], .0017, seal_strap, left_loop, sides=6)

    right_loop = empty("SealLoopRight", (-.009, .001, -.004), root)
    tube("LoopArcRight", [
        (0, 0, 0),
        (.013, 0, -.001),
        (.022, 0, .004),
        (.024, 0, .014),
        (.018, 0, .021),
        (.010, 0, .0225),
    ], .0017, seal_strap, right_loop, sides=6)

    for frame, l_ang, r_ang, dz in ((1, 0.0, 0.0, 0.0), (5, 22.0, -32.0, -.002), (12, 42.0, -58.0, -.006)):
        left_loop.rotation_euler.y = math.radians(l_ang)
        left_loop.keyframe_insert(data_path="rotation_euler", frame=frame)
        right_loop.rotation_euler.y = math.radians(r_ang)
        right_loop.keyframe_insert(data_path="rotation_euler", frame=frame)
        head.location = (0, 0, dz)
        head.keyframe_insert(data_path="location", frame=frame)
    for obj in (left_loop, right_loop, head):
        anim = obj.animation_data
        act = anim.action
        track = anim.nla_tracks.new()
        track.name = "Release"
        track.strips.new(act.name, 1, act)
        anim.action = None
    bpy.context.scene.frame_end = 13


def _baggage_key(root, dark, metal, highlight):
    """Small brass luggage key with split ring and red leather fob lying flat on XY (Godot XZ)."""
    brass = material("Key brass", "D2A854", .34, .76)
    steel = material("Key ring steel", "B5C2C8", .32, .78)
    fob_red = material("Key fob red", "B93E36", .58, .05)

    # Bow (handle) and blade sit just above Z=0 so the bottom rests cleanly on bag surfaces.
    zc = .0024
    bow_pts = [
        (-.004, -.009, zc), (-.010, -.013, zc), (-.011, -.021, zc), (-.005, -.026, zc),
        (.005, -.026, zc), (.011, -.021, zc), (.010, -.013, zc), (.004, -.009, zc),
    ]
    tube("KeyBow", bow_pts, .0026, brass, root, sides=8, closed=True)
    box("BowNeck", (0, -.007, zc), (.010, .007, .0036), brass, root, .001)
    box("KeyBlade", (0, .012, zc), (.0052, .033, .0024), brass, root, .0006)
    box("BladeGroove", (-.0012, .012, zc), (.0015, .029, .0032), dark, root, .0004)
    for y, depth in ((.005, .0030), (.013, .0022), (.021, .0032)):
        box("KeyTooth", (.0026 + depth * .5, y, zc), (depth, .0030, .0022), brass, root, .0004)

    # Split ring + tilted crimson fob tag for high visibility on dark or light luggage
    ring_pts = [
        (.0052 * math.cos(i * math.tau / 12), -.029 + .0052 * math.sin(i * math.tau / 12), zc + .0006)
        for i in range(12)
    ]
    tube("SplitRing", ring_pts, .0010, steel, root, sides=6, closed=True)
    fob = empty("FobPivot", (.003, -.033, zc + .0006), root)
    fob.rotation_euler.z = math.radians(-26)
    box("KeyFob", (0, -.012, 0), (.013, .022, .0030), fob_red, fob, .0012)
    cylinder("FobEyelet", (0, -.004, 0), .0024, .0036, brass, fob, sides=10)


LOCKS.update({
    "padlock": _padlock,
    "security_seal": _security_seal,
    "baggage_key": _baggage_key,
})


def build_lock(root, kind):
    dark = material("Gunmetal", "303C44", .58, .28)
    metal = material("Lock alloy", "AD987E" if kind == "combination_lock" else "9BAAB0", .39, .61)
    highlight = material("Burnished edges", "C5A568" if kind == "combination_lock" else "C7D0CB", .35, .60)
    LOCKS[kind](root, dark, metal, highlight)
