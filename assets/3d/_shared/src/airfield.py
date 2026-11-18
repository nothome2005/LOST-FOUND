"""Exterior airfield dressing: fence, yard props, hangar trim, background."""

import math

from modeling import box, cylinder, empty, material, mesh, panel, rings, sphere, tube


def _colors():
    return {
        "steel": "8e9492",
        "steel_dark": "4b5153",
        "galvanized": "a3a9a4",
        "chain": "7c837f",
        "concrete": "b3ab9b",
        "concrete_dark": "8d8678",
        "rubber": "1c1d1e",
        "dark": "242627",
        "yellow": "d9ac32",
        "yellow_dark": "a87e1f",
        "white": "e6e4dc",
        "blue": "2c527f",
        "blue_dark": "1d3a5c",
        "glass": "162126",
        "skin": "e9eae6",
        "livery": "234f86",
        "wall_light": "9aa3a4",
        "roof_grey": "6e7473",
        "wood": "9a7648",
        "wood_dark": "6d5332",
        "green": "4d6040",
    }


def _uv_plane(name, width, height, mat, parent, pos=(0, 0, 0), uv_scale=(1, 1)):
    vertices = [(-width / 2, 0, 0), (width / 2, 0, 0),
                (width / 2, 0, height), (-width / 2, 0, height)]
    obj = mesh(name, vertices, [(0, 1, 2, 3)], mat, pos, parent)
    layer = obj.data.uv_layers.new(name="UVMap")
    for loop, coordinate in zip(layer.data, [(0, 0), (uv_scale[0], 0),
                                             (uv_scale[0], uv_scale[1]), (0, uv_scale[1])]):
        loop.uv = coordinate
    obj["preserve_uvs"] = True
    return obj


def _chainlink_fence(root, m):
    for x in (-1.5, 1.5):
        cylinder("Post", (x, 0, 1.10), .045, 2.20, m["galvanized"], root, sides=10)
        cylinder("PostCap", (x, 0, 2.225), .054, .055, m["galvanized"], root, sides=10)
        box("BasePlate", (x, 0, .012), (.17, .17, .024), m["concrete_dark"], root, .004)
    tube("TopRail", [(-1.5, 0, 2.09), (1.5, 0, 2.09)], .026, m["galvanized"], root, sides=8)
    tube("BottomWire", [(-1.5, 0, .13), (1.5, 0, .13)], .011, m["galvanized"], root, sides=6)
    _uv_plane("ChainMesh", 2.97, 1.96, m["chain"], root, pos=(0, 0, .10))


def _chainlink_gate(root, m):
    for x in (-1.42, 1.42):
        box("GateStile", (x, 0, 1.0), (.075, .075, 1.94), m["galvanized"], root, .004)
    for z in (.06, 1.03, 1.94):
        box("GateRail", (0, 0, z), (2.86, .062, .062), m["galvanized"], root, .004)
    tube("GateBrace", [(-1.38, 0, .12), (1.38, 0, 1.86)], .028, m["galvanized"], root, sides=6)
    _uv_plane("ChainMesh", 2.78, 1.84, m["chain"], root, pos=(0, 0, .10))
    box("LatchPlate", (1.42, -.05, 1.05), (.13, .02, .30), m["steel_dark"], root, .003)
    tube("HingePin", [(-1.46, 0, .25), (-1.46, 0, 1.75)], .022, m["steel_dark"], root, sides=8)
    for z in (.30, 1.70):
        box("HingeStrap", (-1.38, 0, z), (.22, .05, .07), m["steel_dark"], root, .003)


def _baggage_tug(root, m):
    box("Chassis", (0, 0, .40), (2.10, .96, .16), m["steel_dark"], root, .012)
    box("Hood", (.72, 0, .62), (1.24, .92, .34), m["yellow"], root, .025)
    box("HoodTop", (.72, 0, .80), (1.08, .78, .06), m["yellow_dark"], root, .012)
    box("NoseBumper", (1.38, 0, .38), (.10, .86, .16), m["rubber"], root, .015)
    box("FloorPan", (-.52, 0, .44), (.92, .84, .10), m["dark"], root, .012)
    box("SeatBase", (-.42, 0, .58), (.58, .62, .22), m["blue"], root, .018)
    box("SeatBack", (-.70, 0, .87), (.16, .62, .48), m["blue"], root, .018)
    box("Dash", (.26, 0, .82), (.22, .70, .22), m["yellow"], root, .014)
    cylinder("SteeringColumn", (.32, 0, .92), .025, .34, m["steel_dark"], root,
             sides=8, axis="X")
    wheel = empty("SteeringWheel", (.46, 0, 1.06), root)
    wheel.rotation_euler.y = math.radians(-62)
    tube("SteerRing", [(math.cos(a * math.tau / 14) * .15, math.sin(a * math.tau / 14) * .15, 0)
                       for a in range(14)], .018, m["dark"], wheel, sides=6, closed=True)
    for x in (-.80, .82):
        for y in (-.50, .50):
            cylinder("Tire", (x, y, .28), .28, .185, m["rubber"], root, axis="Y", sides=14)
            cylinder("Hub", (x, y * 1.06, .28), .135, .03, m["steel"], root, axis="Y", sides=12)
            box("Fender", (x, y, .56), (.62, .16, .05), m["yellow_dark"], root, .012)
    for x in (-1.02, -1.02):
        for y in (-.44, .44):
            tube("GuardPost", [(x, y, .52), (x, y, 1.62)], .026, m["steel_dark"], root, sides=6)
    box("GuardRoof", (-1.02, 0, 1.66), (1.20, 1.02, .06), m["yellow"], root, .012)
    tube("TowBar", [(-1.20, 0, .34), (-1.62, 0, .30), (-1.62, 0, .18)],
         .036, m["steel_dark"], root, sides=6)
    cylinder("TowPin", (-1.62, 0, .30), .065, .06, m["steel"], root, axis="Y", sides=8)
    box("RearPlate", (-1.15, 0, .42), (.05, .52, .14), m["dark"], root, .004)


def _floodlight_mast(root, m):
    box("Foundation", (0, 0, .10), (.75, .75, .20), m["concrete"], root, .012)
    cylinder("Mast", (0, 0, 3.4), .11, 6.4, m["galvanized"], root, sides=10,
             upper=.07)
    cylinder("Collar", (0, 0, 1.0), .15, .18, m["steel_dark"], root, sides=10)
    box("CrossArm", (0, 0, 6.72), (.20, 3.6, .16), m["steel_dark"], root, .006)
    for y in (-1.55, -.52, .52, 1.55):
        head = empty("LampHead", (0, y, 6.55), root)
        head.rotation_euler.x = math.radians(28)
        box("LampBack", (0, 0, .0), (.24, .40, .34), m["steel_dark"], head, .012)
        box("LampGlass", (.12, 0, 0), (.03, .34, .28), m["white"], head, .006)
        box("LampHood", (.16, 0, .19), (.16, .44, .03), m["steel_dark"], head, .004)


def _airliner(root, m):
    cylinder("Fuselage", (0, 0, 2.55), 1.88, 31.0, m["skin"], root, axis="X", sides=16)
    cylinder("NoseCone", (16.6, 0, 2.55), 1.88, 2.2, m["skin"], root, axis="X",
             sides=16, upper=.62)
    cylinder("TailCone", (-16.4, 0, 2.55), .35, 3.2, m["skin"], root, axis="X",
             sides=16, upper=1.88)
    box("BellyStripe", (0, 0, 1.05), (30.5, 3.15, .60), m["livery"], root, .01)
    for side in (-1, 1):
        box("WindowBand", (-.5, side * 1.845, 2.98), (23.0, .035, .20), m["glass"], root, 0)
        box("CheatLine", (-.5, side * 1.93, 1.55), (27.0, .03, .28), m["livery"], root, 0)
    for side in (-1, 1):
        wing = empty("Wing", (-1.2, side * 4.4, 2.12), root)
        wing.rotation_euler.x = side * math.radians(3)
        wing.rotation_euler.z = side * math.radians(17)
        box("WingPanel", (0, 0, 0), (7.4, 8.4, .30), m["skin"], wing, .01)
        box("Winglet", (0, side * 4.2, .55), (2.2, .12, 1.4), m["livery"], wing, .006,
            rotation=(0, 0, math.radians(8)))
        engine = empty("Engine", (2.2, side * 4.4, -.42), wing)
        cylinder("Nacelle", (0, 0, 0), .78, 3.4, m["skin"], engine, axis="X", sides=12)
        cylinder("Intake", (1.72, 0, 0), .70, .18, m["dark"], engine, axis="X", sides=12)
        cylinder("Exhaust", (-1.72, 0, 0), .60, .12, m["steel_dark"], engine, axis="X", sides=10)
        box("Pylon", (.2, 0, .68), (2.2, .22, .95), m["skin"], engine, .01)
    box("Fin", (-14.2, 0, 4.65), (3.4, .28, 4.6), m["livery"], root, .008,
        rotation=(0, math.radians(-12), 0))
    box("Stabilizer", (-14.3, 0, 2.95), (2.6, 7.0, .24), m["skin"], root, .008,
        rotation=(0, 0, math.radians(9)))
    for x in (-14.2, -13.8):
        box("FinFlash", (x, 0, 5.9), (.06, .30, 1.2), m["white"], root, 0)
    for x in (-8.5, 6.8):
        for side in (-1, 1):
            cylinder("GearLeg", (x, side * 1.25, 1.05), .09, .9, m["steel_dark"], root, sides=8)
            cylinder("GearWheel", (x, side * 1.38, .45), .45, .24, m["rubber"], root,
                     axis="Y", sides=12)


def _control_tower(root, m):
    box("Plinth", (0, 0, .30), (5.6, 5.6, .60), m["concrete"], root, .02)
    box("Shaft", (0, 0, 6.0), (3.1, 3.1, 11.0), m["white"], root, .02)
    for z in (3.0, 6.2, 9.4):
        box("Band", (0, 0, z), (3.14, 3.14, .16), m["concrete_dark"], root, .004)
    box("CabFloor", (0, 0, 11.75), (5.0, 5.0, .35), m["concrete"], root, .02)
    box("CabBody", (0, 0, 13.1), (4.4, 4.4, 2.4), m["glass"], root, .01)
    for side in (-1, 1):
        box("CabMullion", (side * 1.50, 0, 13.1), (.12, 4.46, 2.45), m["white"], root, .006)
        box("CabMullion", (0, side * 1.50, 13.1), (4.46, .12, 2.45), m["white"], root, .006)
    box("CabRoof", (0, 0, 14.55), (5.4, 5.4, .38), m["steel_dark"], root, .02)
    box("Greeble", (0, 0, 14.9), (2.6, 2.0, .50), m["concrete"], root, .01)
    cylinder("Antenna", (0, 0, 15.9), .05, 1.8, m["steel_dark"], root, sides=6)
    cylinder("Beacon", (0, 0, 16.85), .10, .14, m["yellow"], root, sides=8)
    box("ServiceDuct", (1.62, 0, 6.0), (.18, .22, 10.8), m["steel"], root, .004)
    for z in (3.0, 6.0, 9.0):
        box("DuctBracket", (1.50, 0, z), (.20, .30, .12), m["steel_dark"], root, .003)


def _background_hangar(root, m):
    box("Floor", (0, 0, .05), (26.0, 24.0, .10), m["concrete_dark"], root, .01)
    for y in (-12.0, 12.0):
        box("SideWall", (0, y, 3.3), (26.0, .35, 6.6), m["wall_light"], root, .008)
    box("BackWall", (-13.0, 0, 3.3), (.35, 24.0, 6.6), m["wall_light"], root, .008)
    box("FrontWall", (13.0, 0, 3.3), (.35, 24.0, 6.6), m["wall_light"], root, .008)
    for i in range(8):
        z = 6.6 + .17 + i * .34
        half = 12.0 * max(9.35 - z, 0.0) / 2.75 + .4
        box("GableStep", (13.0, 0, z), (.35, half * 2.0, .35), m["wall_light"], root, .006)
    pitch = math.atan2(2.8, 12.0)
    for side in (-1, 1):
        roof = empty("RoofSlope", (0, side * 6.0, 7.75), root)
        roof.rotation_euler.x = -side * pitch
        box("RoofPanel", (0, 0, 0), (26.0, 12.35, .22), m["roof_grey"], roof, .008)
    box("Ridge", (0, 0, 9.35), (26.0, .5, .28), m["steel_dark"], root)
    for y in (-12.0, 12.0):
        for x in (-12.9, -6.5, 0.0, 6.5, 12.9):
            box("WallRib", (x, y * 1.012, 3.3), (.18, .10, 6.6), m["steel"], root, .004)
    for y in (-12.0, 12.0):
        box("RoofShadow", (0, y * .98, 6.55), (26.0, .10, .18), m["steel"], root, .004)
    box("DoorLeaf", (13.22, 0, 2.70), (.12, 21.6, 5.20), m["wall_light"], root, .008)
    box("DoorHead", (13.28, 0, 5.45), (.30, 22.6, .55), m["steel_dark"], root, .008)
    for side in (-1, 1):
        box("DoorJamb", (13.28, side * 11.0, 2.7), (.30, .40, 5.4), m["steel_dark"], root, .008)
    for i in range(11):
        box("DoorRib", (13.29, 0, .35 + i * .45), (.12, 21.4, .07), m["steel"], root, .003)
    box("PersonDoor", (13.30, 8.6, 1.05), (.08, .9, 2.1), m["dark"], root, .008)
    box("VentBox", (0, 0, 9.62), (3.2, 3.2, .55), m["steel"], root, .012)


def _taxiway_sign(root, m):
    for x in (-.35, .35):
        cylinder("Post", (x, 0, .62), .035, 1.24, m["galvanized"], root, sides=8)
    box("SignFace", (0, 0, 1.32), (.94, .07, .56), m["dark"], root, .012)
    box("SignBorderTop", (0, 0, 1.595), (.90, .012, .035), m["yellow"], root, 0)
    box("SignBorderBottom", (0, 0, 1.045), (.90, .012, .035), m["yellow"], root, 0)
    box("SignBorderLeft", (-.44, 0, 1.32), (.035, .012, .52), m["yellow"], root, 0)
    box("SignBorderRight", (.44, 0, 1.32), (.035, .012, .52), m["yellow"], root, 0)
    box("SignLetterUp", (-.10, -.045, 1.32), (.10, .012, .34), m["yellow"], root, 0,
        rotation=(0, math.radians(24), 0))
    box("SignLetterUp2", (.10, -.045, 1.32), (.10, .012, .34), m["yellow"], root, 0,
        rotation=(0, math.radians(-24), 0))
    box("SignLetterBar", (0, -.045, 1.22), (.24, .012, .07), m["yellow"], root, 0)
    box("SignLetterBar2", (0, -.045, 1.42), (.24, .012, .07), m["yellow"], root, 0)


def _wooden_bench(root, m):
    for x in (-.72, .72):
        box("Leg", (x, 0, .23), (.07, .46, .46), m["steel_dark"], root, .006)
        box("Foot", (x, 0, .025), (.10, .58, .05), m["steel_dark"], root, .006)
        box("BackPost", (x, -.20, .62), (.07, .07, .70), m["steel_dark"], root, .004)
        box("Armrest", (x, 0, .58), (.06, .50, .06), m["steel_dark"], root, .004)
    for y in (-.16, -.02, .14):
        box("SeatSlat", (0, y, .44), (1.72, .11, .045), m["wood"], root, .006)
    for z in (.72, .86):
        box("BackSlat", (0, -.245, z), (1.72, .04, .10), m["wood"], root, .006)
    box("SeatRail", (0, 0, .40), (1.60, .46, .05), m["wood_dark"], root, .004)


def _hangar_vent_fan(root, m):
    box("FanBack", (0, .04, 0), (1.24, .08, 1.24), m["galvanized"], root, .012)
    cylinder("FanRing", (0, -.02, 0), .58, .10, m["steel_dark"], root, axis="Y", sides=20)
    cylinder("FanRecess", (0, -.055, 0), .52, .03, m["dark"], root, axis="Y", sides=20)
    cylinder("FanHub", (0, -.085, 0), .12, .07, m["galvanized"], root, axis="Y", sides=12)
    for i in range(5):
        blade = empty("Blade", (0, -.09, 0), root)
        blade.rotation_euler.y = i * math.tau / 5
        box("BladePanel", (.25, 0, 0), (.34, .018, .13), m["galvanized"], blade, .004,
            rotation=(0, math.radians(22), 0))
    for z in (-.34, 0.0, .34):
        box("GrilleBar", (0, -.135, z), (1.04, .022, .035), m["steel_dark"], root, .002)
    box("GrilleCross", (0, -.138, 0), (.05, .022, 1.04), m["steel_dark"], root, .002)
    for x in (-.56, .56):
        box("Hinge", (x, -.02, -.62), (.11, .14, .16), m["steel_dark"], root, .004)


def _hangar_trim(root, m):
    box("Fascia", (0, .02, 4.15), (4.0, .05, .34), m["galvanized"], root, .006)
    box("FasciaLip", (0, -.015, 3.99), (4.0, .07, .05), m["steel_dark"], root, .004)
    cylinder("Gutter", (0, .18, 3.96), .075, 3.98, m["galvanized"], root, axis="X", sides=10)
    for x in (-1.8, -.6, .6, 1.8):
        box("GutterBracket", (x, .12, 3.99), (.05, .18, .10), m["steel_dark"], root, .003)
        box("FasciaBolt", (x, .05, 4.15), (.06, .02, .06), m["steel_dark"], root, 0)
    tube("DownPipe", [(1.72, .18, 3.90), (1.72, .24, 3.78), (1.72, .24, .42),
                      (1.86, .36, .30), (1.94, .52, .12)],
         .055, m["galvanized"], root, sides=8)
    for z in (.7, 1.7, 2.7, 3.5):
        box("PipeClamp", (1.72, .19, z), (.11, .10, .05), m["steel_dark"], root, .003)
    box("PipeShoe", (1.94, .54, .06), (.24, .30, .12), m["concrete"], root, .008)


def _hangar_trim_mirror(root, m):
    box("Fascia", (0, .02, 4.15), (4.0, .05, .34), m["galvanized"], root, .006)
    box("FasciaLip", (0, -.015, 3.99), (4.0, .07, .05), m["steel_dark"], root, .004)
    cylinder("Gutter", (0, .18, 3.96), .075, 3.98, m["galvanized"], root, axis="X", sides=10)
    for x in (1.8, .6, -.6, -1.8):
        box("GutterBracket", (x, .12, 3.99), (.05, .18, .10), m["steel_dark"], root, .003)
        box("FasciaBolt", (x, .05, 4.15), (.06, .02, .06), m["steel_dark"], root, 0)
    tube("DownPipe", [(-1.72, .18, 3.90), (-1.72, .24, 3.78), (-1.72, .24, .42),
                      (-1.86, .36, .30), (-1.94, .52, .12)],
         .055, m["galvanized"], root, sides=8)
    for z in (.7, 1.7, 2.7, 3.5):
        box("PipeClamp", (-1.72, .19, z), (.11, .10, .05), m["steel_dark"], root, .003)
    box("PipeShoe", (-1.94, .54, .06), (.24, .30, .12), m["concrete"], root, .008)


def _hangar_roof_ladder(root, m):
    for x in (-.24, .24):
        tube("LadderRail", [(x, .16, .25), (x, .16, 4.85), (x, -.02, 5.18)],
             .028, m["galvanized"], root, sides=6)
    for i in range(11):
        z = .45 + i * .42
        tube("Rung", [(-.24, .16, z), (.24, .16, z)], .018, m["galvanized"], root, sides=6)
    for z in (1.1, 2.6, 4.2):
        for x in (-.24, .24):
            box("Standoff", (x, .08, z), (.045, .16, .045), m["steel_dark"], root, .003)


def _hangar_rolling_door(root, m):
    box("DoorLeaf", (0, .02, 2.10), (6.80, .07, 4.16), m["steel"], root, .006)
    for i in range(13):
        z = .18 + i * .315
        box("DoorRib", (0, -.035, z), (6.82, .035, .085), m["steel_dark"], root, .003)
    box("DoorTopRail", (0, -.04, 4.10), (6.86, .05, .16), m["steel_dark"], root, .004)
    box("DoorBottomSeal", (0, -.03, .05), (6.80, .10, .10), m["rubber"], root, .006)
    for x in (-3.44, 3.44):
        box("DoorEdge", (x, -.02, 2.10), (.10, .08, 4.16), m["steel_dark"], root, .004)
        box("Track", (x, -.16, 4.30), (.22, .30, .16), m["steel_dark"], root, .006)
    box("HeaderTrack", (0, -.16, 4.30), (7.1, .30, .16), m["steel_dark"], root, .006)
    box("GuideRail", (3.5, -.17, 2.10), (.12, .12, 4.16), m["galvanized"], root, .004)
    box("DoorHandle", (-2.95, -.09, 1.05), (.10, .05, .34), m["dark"], root, .004)
    box("WarningBoard", (2.55, -.075, 2.4), (.55, .02, .40), m["yellow"], root, .006)
    box("WarningStripe", (2.55, -.09, 2.55), (.42, .01, .05), m["dark"], root, 0,
        rotation=(0, 0, math.radians(-18)))
    box("WarningStripe", (2.55, -.09, 2.25), (.42, .01, .05), m["dark"], root, 0,
        rotation=(0, 0, math.radians(18)))


BUILDERS = {
    "chainlink_fence": _chainlink_fence,
    "chainlink_gate": _chainlink_gate,
    "baggage_tug": _baggage_tug,
    "floodlight_mast": _floodlight_mast,
    "airliner": _airliner,
    "control_tower": _control_tower,
    "background_hangar": _background_hangar,
    "taxiway_sign": _taxiway_sign,
    "wooden_bench": _wooden_bench,
    "hangar_vent_fan": _hangar_vent_fan,
    "hangar_trim": _hangar_trim,
    "hangar_trim_mirror": _hangar_trim_mirror,
    "hangar_roof_ladder": _hangar_roof_ladder,
    "hangar_rolling_door": _hangar_rolling_door,
}

ROUGHNESS = {
    "steel": .45, "steel_dark": .5, "galvanized": .42, "chain": .5,
    "concrete": .9, "concrete_dark": .92, "rubber": .92, "dark": .7,
    "yellow": .55, "yellow_dark": .6, "white": .5, "blue": .6, "blue_dark": .6,
    "glass": .18, "skin": .35, "livery": .4, "wall_light": .55, "roof_grey": .6,
    "wood": .78, "wood_dark": .82, "green": .65,
}
METALLIC = {
    "steel": .65, "steel_dark": .6, "galvanized": .7, "chain": .6,
    "glass": .4, "skin": .25, "livery": .2, "yellow": .15,
}


def build_airfield_model(root, kind):
    m = {}
    for key, hex_color in _colors().items():
        m[key] = material(key, hex_color, ROUGHNESS.get(key, .65), METALLIC.get(key, 0.0))
    BUILDERS[kind](root, m)
