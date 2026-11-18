"""Separate baggage locks with mechanical pivots for Godot scenes."""

import math

from modeling import box, cylinder, empty, material, tube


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
    box("Catch", (0, .008, .017), (.040, .019, .021), metal, root, .004)
    lever = empty("Lever", (0, .022, -.035), root)
    cylinder("HingePin", (0, 0, 0), .006, .053, highlight, lever, sides=10, axis="X")
    box("ToggleLever", (0, .007, .019), (.037, .012, .046), metal, lever, .005)
    tube("Hook", [(-.013, .006, .032), (-.013, .002, .052), (.013, .002, .052), (.013, .006, .032)],
         .0031, highlight, lever)
    for frame, angle in ((1, 0), (5, 12), (12, -79), (15, -71)):
        lever.rotation_euler.x = math.radians(angle)
        lever.keyframe_insert(data_path="rotation_euler", frame=frame)
    lever.animation_data.action.name = "Release"


SEGMENTS = (
    (0, .0037), (.0030, .0018), (.0030, -.0018), (0, -.0037),
    (-.0030, -.0018), (-.0030, .0018), (0, 0),
)
DIGITS = (
    (0, 1, 2, 3, 4, 5), (1, 2), (0, 1, 6, 4, 3), (0, 1, 6, 2, 3),
    (5, 6, 1, 2), (0, 5, 6, 2, 3), (0, 5, 4, 3, 2, 6),
    (0, 1, 2), (0, 1, 2, 3, 4, 5, 6), (0, 1, 2, 3, 5, 6),
)


def _number(dial, digit, angle, ink):
    radius = .0179
    for index in DIGITS[digit]:
        x, v = SEGMENTS[index]
        size = (.005, .0007, .00105) if index in (0, 3, 6) else (.00105, .0007, .0030)
        y = radius * math.cos(angle) - v * math.sin(angle)
        z = radius * math.sin(angle) + v * math.cos(angle)
        box("DigitSegment", (x, y, z), size, ink, dial, 0, rotation=(angle, 0, 0))


def _combination(root, dark, metal, highlight):
    box("Backplate", (0, .006, 0), (.118, .016, .047), metal, root, .005)
    for z in (-.021, .021):
        box("Bezel", (0, .019, z), (.113, .025, .007), metal, root, .003)
    for x in (-.056, .055):
        box("EndCap", (x, .022, 0), (.009, .026, .041), metal, root, .003)
    ink = material("Legible dial digits", "F6DFAC", .62)
    for index, x in enumerate((-.033, 0, .033), 1):
        dial = empty(f"Dial{index:02}", (x, .025, 0), root)
        cylinder("NumberDrum", (0, 0, 0), .0175, .026, dark, dial, sides=20, axis="X")
        for side in (-1, 1):
            cylinder("DrumRim", (side * .012, 0, 0), .019, .004, highlight, dial, sides=20, axis="X")
        for digit in range(10):
            _number(dial, digit, -digit * math.tau / 10, ink)
        box("IndexLine", (x, .033, -.024), (.010, .003, .003), highlight, root, .001)


LOCKS = {"zipper_pull": _zipper, "toggle_latch": _toggle, "combination_lock": _combination}


def build_lock(root, kind):
    dark = material("Gunmetal", "303C44", .58, .28)
    metal = material("Lock alloy", "AD987E" if kind == "combination_lock" else "9BAAB0", .39, .61)
    highlight = material("Burnished edges", "C5A568" if kind == "combination_lock" else "C7D0CB", .35, .60)
    LOCKS[kind](root, dark, metal, highlight)
