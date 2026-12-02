"""Handheld inspection tools built on the shared low-poly modeling pipeline."""

import math

from modeling import box, cylinder, material, panel, tube


def _uv_light(root, m):
    # Tactical 1980s handheld UV inspection torch pointing along +Y (-Z in Godot)
    cylinder("Barrel", (0, -.022, 0), .016, .106, m["graphite"], root, sides=12, axis="Y")
    cylinder("TailCap", (0, -.078, 0), .0175, .014, m["steel_dark"], root, sides=12, axis="Y")
    cylinder("TailPlug", (0, -.085, 0), .011, .004, m["brass"], root, sides=10, axis="Y")
    tube("LanyardLoop", [
        (.007, -.084, 0), (.008, -.094, 0), (0, -.099, 0), (-.008, -.094, 0), (-.007, -.084, 0)
    ], .0022, m["steel"], root, sides=6)

    for i in range(5):
        y = -.060 + i * .013
        cylinder("GripBand", (0, y, 0), .0185, .0065, m["rubber"], root, sides=12, axis="Y")

    cylinder("AntiRollCollar", (0, .018, 0), .0205, .014, m["steel_dark"], root, sides=6, axis="Y")
    box("SwitchHousing", (0, .002, .017), (.015, .034, .008), m["steel_dark"], root, .002)
    box("ThumbSwitch", (0, 0, .0215), (.011, .015, .005), m["ochre"], root, .0015)
    box("PowerLED", (0, .014, .0212), (.005, .004, .003), m["led_amber"], root, .0006)
    tube("PocketClip", [
        (-.017, .018, .004), (-.023, .014, .004), (-.023, -.042, .003), (-.020, -.048, .002)
    ], .0020, m["steel"], root, sides=6)

    cylinder("HeadFlare", (0, .040, 0), .0175, .030, m["graphite"], root, sides=12, upper=.0265, axis="Y")
    cylinder("UvCollar", (0, .057, 0), .0275, .008, m["uv_ring"], root, sides=12, axis="Y")
    cylinder("Bezel", (0, .067, 0), .027, .013, m["steel"], root, sides=12, axis="Y")
    for angle in (math.pi / 4, 3 * math.pi / 4, 5 * math.pi / 4, 7 * math.pi / 4):
        x = .0265 * math.cos(angle)
        z = .0265 * math.sin(angle)
        box("BezelLug", (x, .067, z), (.005, .014, .005), m["steel_dark"], root, .001, rotation=(0, angle, 0))
    cylinder("Reflector", (0, .071, 0), .022, .004, m["steel_dark"], root, sides=12, axis="Y")
    cylinder("UvLens", (0, .0735, 0), .019, .004, m["uv_lens"], root, sides=12, axis="Y")


def _seal_cutters(root, m):
    # Heavy-duty diagonal security-seal nippers pointing along +Y
    for side in (-1, 1):
        tube("HandleGrip", [
            (side * .009, -.005, 0),
            (side * .020, -.024, 0),
            (side * .031, -.054, 0),
            (side * .033, -.084, 0),
            (side * .026, -.096, 0),
        ], .0082, m["red"], root, sides=8)
        cap = cylinder("HandleCap", (side * .024, -.098, 0), .0092, .012, m["rubber"], root,
                       sides=8, axis="Y")
        cap.rotation_euler.z = side * .48
        box("FingerGuard", (side * .014, -.004, 0), (.014, .009, .018), m["ochre"], root, .002,
            rotation=(0, 0, -side * .32))
        box("Tang", (side * .008, .008, 0), (.011, .026, .011), m["steel_dark"], root, .002,
            rotation=(0, 0, -side * .18))

    tube("ReturnSpring", [
        (-.019, -.024, 0), (-.008, -.048, 0), (0, -.052, 0), (.008, -.048, 0), (.019, -.024, 0)
    ], .0020, m["steel"], root, sides=6)

    # Forged pivot joint and converging cutting jaws
    cylinder("PivotHead", (0, .024, 0), .017, .014, m["steel_dark"], root, sides=12)
    cylinder("PivotBolt", (0, .024, 0), .007, .0175, m["brass"], root, sides=10)
    for side in (-1, 1):
        jaw_pts = [
            (side * .013, .024),
            (side * .011, .052),
            (side * .003, .084),
            (side * .0008, .084),
            (side * .0018, .042),
        ]
        panel("ShearJaw", jaw_pts, -.0055, .011, m["steel"], root)
        bevel_pts = [
            (side * .0018, .044),
            (side * .0008, .084),
            (side * .0045, .076),
            (side * .0055, .044),
        ]
        panel("CuttingEdge", bevel_pts, -.0062, .0124, m["steel_dark"], root)


def _master_key(root, m):
    # Industrial customs master key flat in XY plane, blade pointing +Y
    bow_pts = [
        (-.007, -.024), (-.016, -.030), (-.018, -.042), (-.010, -.051),
        (.010, -.051), (.018, -.042), (.016, -.030), (.007, -.024),
    ]
    tube("KeyBow", [(x, y, 0) for x, y in bow_pts], .0046, m["brass"], root, sides=8, closed=True)
    box("BowBolster", (0, -.020, 0), (.020, .012, .0075), m["brass"], root, .002)
    box("GripInlay", (0, -.020, 0), (.013, .007, .0088), m["graphite"], root, .001)
    tube("KeyRing", [
        (.008 * math.cos(i * math.tau / 12), -.054 + .008 * math.sin(i * math.tau / 12), .003)
        for i in range(12)
    ], .0016, m["steel"], root, sides=6, closed=True)

    cylinder("KeyCollar", (0, -.010, 0), .0065, .009, m["brass"], root, sides=8, axis="Y")
    box("KeyBlade", (0, .024, 0), (.0095, .062, .0038), m["steel"], root, .0008)
    box("KeyRib", (-.0024, .023, 0), (.0028, .056, .0054), m["steel_dark"], root, .0006)
    panel("BladeTip", [(-.0048, .053), (.0048, .053), (.0018, .060), (-.0048, .058)], -.0018, .0036, m["steel"], root)

    for y, depth in ((.008, .0055), (.017, .0038), (.026, .0062), (.036, .0042), (.045, .0058)):
        box("KeyTooth", (.0048 + depth * .5, y, 0), (depth, .0048, .0034), m["steel"], root, .0006)


def _lockpick(root, m):
    # Precision lockpick + tension wrench held together, pointing along +Y
    box("PickHandle", (-.005, -.024, 0), (.011, .052, .0055), m["graphite"], root, .0015)
    box("PickCollar", (-.005, .004, 0), (.012, .006, .0065), m["brass"], root, .001)
    for y in (-.036, -.026, -.016):
        box("HandleRivet", (-.005, y, 0), (.0035, .0035, .0068), m["steel"], root, .0006)
    box("PickShaft", (-.005, .032, 0), (.0032, .054, .0022), m["steel"], root, .0004)
    panel("PickHook", [(-.0066, .057), (-.0034, .057), (.0025, .064), (.0005, .067), (-.0066, .062)], -.0011, .0022, m["steel"], root)

    # Companion L-shaped tension wrench
    box("WrenchGrip", (.009, -.018, .003), (.0055, .048, .0026), m["steel_dark"], root, .0005)
    box("WrenchBlade", (.009, .022, .003), (.0036, .036, .0020), m["steel"], root, .0004)
    panel("WrenchTip", [(.0072, .039), (.0108, .039), (.0108, .045), (.020, .045), (.020, .0485), (.0072, .0485)], .0020, .0020, m["steel"], root)


def _dial_decoder(root, m):
    # Compact handheld electronic dial decoder pointing along +Y, readout facing +Z
    box("MainChassis", (0, -.004, 0), (.064, .114, .022), m["graphite"], root, .005)
    box("RubberBoot", (0, -.028, 0), (.068, .062, .025), m["rubber"], root, .004)
    for side in (-1, 1):
        for i in range(3):
            box("SideGripRib", (side * .0345, -.044 + i * .014, 0), (.003, .006, .016), m["steel_dark"], root, .001)

    # Recessed green phosphor display
    box("DisplayBezel", (0, .022, .0115), (.050, .038, .005), m["steel_dark"], root, .002)
    box("DisplayGlass", (0, .022, .014), (.042, .030, .002), m["screen_bg"], root, .001)
    for i, h in enumerate((.010, .017, .013, .020)):
        x = -.012 + i * .008
        box("SignalBar", (x, .016 + h * .5 - .004, .0152), (.0045, h, .0012), m["screen_glow"], root, .0003)

    # Tactile keypad & controls
    box("KeypadPlate", (0, -.025, .0125), (.048, .042, .003), m["steel_dark"], root, .0015)
    for row, ry in enumerate((-.014, -.024)):
        for col, cx in enumerate((-.014, 0, .014)):
            key_mat = m["ochre"] if (row == 0 and col == 1) else m["steel"]
            box("KeypadButton", (cx, ry, .0152), (.009, .0065, .0035), key_mat, root, .001)
    box("DecodeTrigger", (0, -.036, .0155), (.034, .008, .004), m["red"], root, .0015)

    cylinder("StatusLED", (-.020, .046, .012), .0032, .003, m["led_amber"], root, sides=10)
    cylinder("ThumbWheel", (.034, .012, 0), .009, .006, m["brass"], root, sides=12, axis="X")

    # Front inductive probe nose + 3 spring-loaded copper/steel contacts + stub antenna
    box("SensorNose", (0, .054, -.001), (.052, .014, .018), m["steel_dark"], root, .003)
    for x in (-.016, 0, .016):
        cylinder("ProbeCollar", (x, .062, -.001), .0042, .008, m["copper"], root, sides=10, axis="Y")
        cylinder("ProbePin", (x, .073, -.001), .0022, .018, m["steel"], root, sides=8, axis="Y")
        cylinder("ProbeTip", (x, .083, -.001), .0028, .004, m["brass"], root, sides=8, axis="Y")

    cylinder("AntennaBase", (-.022, .058, .008), .0038, .012, m["rubber"], root, sides=8, axis="Y")
    cylinder("AntennaMast", (-.022, .069, .008), .0020, .014, m["steel"], root, sides=8, axis="Y")


TOOLS = {
    "uv_light": _uv_light,
    "seal_cutters": _seal_cutters,
    "master_key": _master_key,
    "lockpick": _lockpick,
    "dial_decoder": _dial_decoder,
}


def build_tool(root, kind):
    materials = {
        "graphite": material("Tool graphite", "263742", .62, .20),
        "rubber": material("Tool rubber", "222629", .88, .04),
        "steel": material("Tool steel", "A9BAC3", .36, .65),
        "steel_dark": material("Tool dark steel", "566066", .45, .55),
        "brass": material("Tool brass", "CCA75C", .36, .72),
        "ochre": material("Tool ochre", "D99438", .50, .08),
        "red": material("Tool grip red", "B9463E", .56, .06),
        "copper": material("Tool copper", "C27A48", .34, .78),
        "uv_ring": material("UV bezel", "5A3D8A", .40, .25),
        "uv_lens": material("UV emitter", "7B3CFF", .16, .10, emission=1.8),
        "screen_bg": material("Decoder screen", "162E24", .22, .10, emission=.35),
        "screen_glow": material("Decoder readout", "5CE68A", .20, 0.0, emission=1.5),
        "led_amber": material("Tool amber LED", "FFB02E", .20, 0.0, emission=1.6),
    }
    TOOLS[kind](root, materials)
