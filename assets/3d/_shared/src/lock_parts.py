"""Separate baggage locks with mechanical pivots for Godot scenes."""

import math

import bpy

from modeling import box, cylinder, empty, material, mesh, tube


def _zipper(root, dark, metal, highlight):
    box("SliderBody", (0, .001, 0), (.029, .018, .015), metal, root, .004)
    box("Bridge", (0, .011, .002), (.014, .011, .011), dark, root, .002)
    hinge = empty("PullTab", (0, .017, .001), root)
    cylinder("PullPin", (0, 0, 0), .003, .016, highlight, hinge, sides=8, axis="X")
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


LOCKS = {"zipper_pull": _zipper, "toggle_latch": _toggle, "combination_lock": _combination}


def build_lock(root, kind):
    dark = material("Gunmetal", "303C44", .58, .28)
    metal = material("Lock alloy", "AD987E" if kind == "combination_lock" else "9BAAB0", .39, .61)
    highlight = material("Burnished edges", "C5A568" if kind == "combination_lock" else "C7D0CB", .35, .60)
    LOCKS[kind](root, dark, metal, highlight)
