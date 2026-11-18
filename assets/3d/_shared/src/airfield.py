"""Exterior airfield dressing: fence, yard props, hangar trim, background."""

import math

from airliner_model import build_airliner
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
        "door_paint": "4d7068",
        "gas_body": "8b9092",
        "brass": "a98a45",
        "scale_white": "dedbd0",
        "scale_slat": "c8a867",
        "screen": "2f4b40",
        "lamp_red": "e0462a",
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
        for side in (-1, 1):
            tube("BarbArm", [(x, 0, 2.19), (x, side * .24, 2.40)],
                 .014, m["galvanized"], root, sides=6)
    tube("TopRail", [(-1.5, 0, 2.09), (1.5, 0, 2.09)], .026, m["galvanized"], root, sides=8)
    tube("BottomWire", [(-1.5, 0, .13), (1.5, 0, .13)], .011, m["galvanized"], root, sides=6)
    _uv_plane("ChainMesh", 2.97, 1.96, m["chain"], root, pos=(0, 0, .10))
    for y, z in ((-.24, 2.40), (0, 2.50), (.24, 2.40)):
        tube("BarbWire", [(-1.5, y, z), (1.5, y, z)], .005, m["galvanized"], root, sides=4)
        for i in range(9):
            x = -1.36 + i * .34
            box("Barb", (x, y, z), (.030, .003, .030), m["galvanized"], root, 0,
                rotation=(0, math.radians(38), math.radians(20)))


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
    build_airliner(root, m)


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


def _fan_duct(name, pos, outer_back, outer_front, inner_back, inner_front, depth, sides, mat, parent):
    """Open-ended hollow duct along -Y with a closed lip at the mouth."""
    def ring(y, r_out, r_in):
        return ([(r_out * math.cos(k * math.tau / sides), y, r_out * math.sin(k * math.tau / sides))
                 for k in range(sides)]
                + [(r_in * math.cos(k * math.tau / sides), y, r_in * math.sin(k * math.tau / sides))
                   for k in range(sides)])
    vertices = ring(-depth, outer_front, inner_front) + ring(0.0, outer_back, inner_back)
    faces = []
    for k in range(sides):
        m = (k + 1) % sides
        f_out, f_in, b_out, b_in = k, sides + k, 2 * sides + k, 3 * sides + k
        g_out, g_in, e_out, e_in = m, sides + m, 2 * sides + m, 3 * sides + m
        faces.append((f_out, g_out, e_out, b_out))
        faces.append((g_in, f_in, b_in, e_in))
        faces.append((f_out, g_out, g_in, f_in))
        faces.append((b_in, e_in, e_out, b_out))
    return mesh(name, vertices, faces, mat, pos, parent)


def _hangar_vent_fan(root, m):
    # Wall-mounted axial fan: the wall plane is XZ, -Y is outdoors.
    box("FanFlange", (0, -.022, 0), (1.30, .055, 1.30), m["steel_dark"], root, .018)
    for x in (-.555, .555):
        for z in (-.555, .555):
            cylinder("FanBolt", (x, -.058, z), .024, .032, m["galvanized"], root,
                     axis="Y", sides=8)
    _fan_duct("FanShroud", (0, 0, 0), .575, .588, .548, .560, .195, 28,
              m["steel_dark"], root)
    _fan_duct("FanLip", (0, -.176, 0), .596, .592, .572, .566, .034, 28,
              m["galvanized"], root)
    cylinder("FanBack", (0, -.052, 0), .536, .014, m["dark"], root,
             axis="Y", sides=28)
    cylinder("FanHub", (0, -.108, 0), .128, .095, m["steel_dark"], root,
             axis="Y", sides=20)
    cylinder("FanNose", (0, -.168, 0), .020, .042, m["galvanized"], root,
             axis="Y", sides=16, upper=.104)
    for i in range(5):
        blade = empty("Blade", (0, -.112, 0), root)
        blade.rotation_euler.y = i * math.tau / 5
        box("BladeInner", (.180, 0, 0), (.170, .012, .150), m["galvanized"], blade, .004,
            rotation=(math.radians(36), 0, 0))
        box("BladeOuter", (.385, 0, 0), (.220, .012, .136), m["galvanized"], blade, .004,
            rotation=(math.radians(26), 0, 0))
    for radius in (.200, .400, .585):
        ring = [(radius * math.cos(k * math.tau / 32), -.218, radius * math.sin(k * math.tau / 32))
                for k in range(32)]
        tube("GuardRing", ring, .011, m["steel_dark"], root, sides=6, closed=True)
    for angle in (0.0, math.pi / 3, math.tau / 3):
        spoke = [(-.585 * math.cos(angle), -.223, -.585 * math.sin(angle)),
                 (.585 * math.cos(angle), -.223, .585 * math.sin(angle))]
        tube("GuardSpoke", spoke, .011, m["steel_dark"], root, sides=6)
    cylinder("GuardCap", (0, -.225, 0), .052, .020, m["steel_dark"], root,
             axis="Y", sides=12)
    # Rain hood: a sloped canopy that sits on the flange top and sheds outward.
    tilt = math.radians(12)
    box("FanHood", (0, -.112, .672), (1.30, .260, .024), m["steel_dark"], root, .005,
        rotation=(tilt, 0, 0))
    box("FanHoodFascia", (0, -.236, .644), (1.30, .020, .058), m["steel_dark"], root, .004)
    for x in (-.640, .640):
        box("HoodCheek", (x, -.112, .652), (.020, .255, .052), m["steel_dark"], root, .004,
            rotation=(tilt, 0, 0))
    for x in (-.500, .500):
        box("HoodStay", (x, -.040, .646), (.050, .070, .022), m["steel_dark"], root, .004)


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
    box("DoorLeaf", (0, .02, 2.10), (6.80, .07, 4.16), m["door_paint"], root, .006)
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


def _baggage_scale(root, m):
    box("BaseSkirt", (0, 0, .05), (1.30, .94, .10), m["steel_dark"], root, .008)
    for x in (-.56, .56):
        box("Foot", (x, 0, .035), (.20, .78, .07), m["rubber"], root, .004)
    box("Housing", (0, 0, .60), (1.24, .82, .94), m["scale_white"], root, .02)
    box("HousingSeam", (0, -.415, .60), (1.26, .02, .05), m["steel"], root, .002)
    box("FrontFrame", (0, -.44, .40), (1.06, .09, .62), m["steel_dark"], root, .006)
    for i in range(6):
        x = -.45 + i * .18
        box("FrontBar", (x, -.495, .40), (.045, .03, .54), m["steel_dark"], root, .002)
    for i in range(5):
        z = .18 + i * .11
        box("FrontSlat", (0, -.492, z), (.94, .018, .065), m["scale_slat"], root, .002)
    box("HazardPanel", (.628, .02, .58), (.02, .60, .46), m["dark"], root, 0)
    for i in range(4):
        box("HazardStripe", (.640, .02, .38 + i * .13), (.012, .58, .055), m["yellow"],
            root, 0, rotation=(math.radians(-32), 0, 0))
    console = empty("Console", (0, .02, 1.055), root)
    console.rotation_euler.x = math.radians(20)
    box("ConsoleDeck", (0, 0, 0), (1.24, .82, .11), m["scale_white"], console, .016)
    box("ConsoleTrim", (0, 0, -.045), (1.26, .84, .06), m["steel"], console, .006)
    box("DisplayBezel", (.24, -.20, .065), (.40, .28, .035), m["dark"], console, .004)
    box("DisplayScreen", (.24, -.20, .086), (.32, .20, .01), m["screen"], console, 0)
    box("DisplayBar", (.24, -.20, .094), (.22, .012, .012), m["green"], console, 0)
    box("BrandPlate", (-.36, -.24, .062), (.30, .10, .012), m["brass"], console, 0)
    box("GripRail", (0, -.455, .91), (1.10, .06, .06), m["galvanized"], root, .006)
    for x in (-.56, .56):
        box("Upright", (x, -.44, .95), (.08, .08, .30), m["galvanized"], root, .004)


def _runway_guard(root, m):
    for x in (-.86, .86):
        box("Foot", (x, 0, .05), (.30, .40, .10), m["concrete_dark"], root, .008)
        cylinder("Post", (x, 0, .52), .042, .90, m["galvanized"], root, sides=10)
        cylinder("PostCap", (x, 0, .985), .054, .06, m["steel_dark"], root, sides=10)
        tube("Brace", [(x, 0, .14), (x * .55, 0, .84)], .022, m["steel_dark"], root, sides=6)
    box("CrossBar", (0, 0, .88), (1.72, .07, .07), m["galvanized"], root, .006)
    box("HazardPlate", (0, -.012, .88), (1.20, .012, .10), m["yellow"], root, .002)
    for x in (-.54, -.18, .18, .54):
        cylinder("LampBase", (x, 0, .965), .055, .06, m["steel_dark"], root, sides=10)
        sphere("Lamp", (x, 0, 1.03), (.15, .15, .17), m["lamp_red"], root, segments=10, belts=6)
        cylinder("LampHood", (x, 0, 1.10), .10, .035, m["steel_dark"], root, sides=10)


def _runway_edge_light(root, m):
    box("Base", (0, 0, .10), (.24, .24, .20), m["concrete"], root, .006)
    cylinder("Stem", (0, 0, .28), .035, .18, m["galvanized"], root, sides=8)
    sphere("Lamp", (0, 0, .42), (.17, .17, .20), m["lamp_red"], root, segments=10, belts=6)
    cylinder("LampCap", (0, 0, .53), .06, .05, m["steel_dark"], root, sides=8)


def _gas_cylinder(root, m):
    box("BaseRing", (0, 0, .05), (.46, .46, .10), m["steel_dark"], root, .012)
    cylinder("Body", (0, 0, .55), .21, 1.00, m["gas_body"], root, sides=16)
    sphere("Shoulder", (0, 0, 1.04), (.42, .42, .30), m["gas_body"], root, segments=16, belts=5)
    cylinder("Neck", (0, 0, 1.18), .065, .12, m["steel"], root, sides=10)
    box("Valve", (0, 0, 1.28), (.13, .13, .10), m["brass"], root, .006)
    cylinder("ValveStem", (0, 0, 1.35), .022, .10, m["brass"], root, sides=6)
    tube("GuardRing", [(math.cos(a * math.tau / 12) * .12,
                        math.sin(a * math.tau / 12) * .12, 1.22)
                       for a in range(12)], .018, m["steel_dark"], root, sides=5,
         closed=True)
    for z in (.28, .90):
        cylinder("Band", (0, 0, z), .216, .035, m["steel"], root, sides=16)
    box("Label", (0, -.202, .70), (.20, .02, .26), m["white"], root, .002)


def _terminal_block(root, m):
    box("Plinth", (0, 0, .12), (18.0, 8.0, .24), m["concrete_dark"], root, .01)
    box("Body", (0, 0, 2.10), (17.6, 7.6, 3.9), m["wall_light"], root, .014)
    box("PlinthBand", (0, 0, .55), (17.66, 7.66, .55), m["concrete"], root, .006)
    for y in (-3.82, 3.82):
        for x in (-8.0, -4.0, 0.0, 4.0, 8.0):
            box("WallRib", (x, y, 2.1), (.16, .12, 3.9), m["steel"], root, .004)
    for y in (-3.84, 3.84):
        box("WindowBand", (0, y, 2.55), (16.4, .06, 1.10), m["glass"], root, .004)
        for x in (-7.0, -3.5, 0.0, 3.5, 7.0):
            box("WindowMullion", (x, y * 1.01, 2.55), (.09, .05, 1.16), m["white"], root, 0)
    box("Parapet", (0, 0, 4.12), (17.9, 7.9, .35), m["steel"], root, .008)
    box("RoofDeck", (0, 0, 3.94), (17.4, 7.4, .06), m["roof_grey"], root, .004)
    for x in (-5.5, 5.5):
        box("RoofUnit", (x, 0, 4.42), (2.6, 2.0, .62), m["galvanized"], root, .012)
        cylinder("RoofFan", (x, 0, 4.78), .55, .10, m["steel_dark"], root, sides=14)
    box("DoorCanopy", (0, -4.02, 2.55), (3.2, .55, .12), m["steel_dark"], root, .006)
    box("Door", (0, -3.86, 1.55), (1.6, .08, 2.2), m["glass"], root, .008)
    box("DoorFrame", (0, -3.90, 1.55), (1.76, .06, 2.32), m["steel"], root, .006)


BUILDERS = {
    "chainlink_fence": _chainlink_fence,
    "chainlink_gate": _chainlink_gate,
    "baggage_tug": _baggage_tug,
    "floodlight_mast": _floodlight_mast,
    "airliner": _airliner,
    "control_tower": _control_tower,
    "background_hangar": _background_hangar,
    "terminal_block": _terminal_block,
    "taxiway_sign": _taxiway_sign,
    "wooden_bench": _wooden_bench,
    "hangar_vent_fan": _hangar_vent_fan,
    "hangar_trim": _hangar_trim,
    "hangar_trim_mirror": _hangar_trim_mirror,
    "hangar_roof_ladder": _hangar_roof_ladder,
    "hangar_rolling_door": _hangar_rolling_door,
    "baggage_scale": _baggage_scale,
    "runway_guard": _runway_guard,
    "runway_edge_light": _runway_edge_light,
    "gas_cylinder": _gas_cylinder,
}

ROUGHNESS = {
    "steel": .45, "steel_dark": .5, "galvanized": .42, "chain": .5,
    "concrete": .9, "concrete_dark": .92, "rubber": .92, "dark": .7,
    "yellow": .55, "yellow_dark": .6, "white": .5, "blue": .6, "blue_dark": .6,
    "glass": .18, "skin": .35, "livery": .4, "wall_light": .55, "roof_grey": .6,
    "wood": .78, "wood_dark": .82, "green": .65, "door_paint": .62,
    "gas_body": .48, "brass": .38, "scale_white": .52, "scale_slat": .82,
    "screen": .22, "lamp_red": .3,
}
METALLIC = {
    "steel": .65, "steel_dark": .6, "galvanized": .7, "chain": .6,
    "glass": .4, "skin": .25, "livery": .2, "yellow": .15,
    "door_paint": .28, "gas_body": .62, "brass": .78, "scale_white": .05,
    "screen": .1,
}


def build_airfield_model(root, kind):
    m = {}
    for key, hex_color in _colors().items():
        if key == "lamp_red":
            continue
        m[key] = material(key, hex_color, ROUGHNESS.get(key, .65), METALLIC.get(key, 0.0))
    m["lamp_red"] = material("lamp_red", _colors()["lamp_red"], .3, 0.0, emission=3.0)
    variants = BUILDERS[kind](root, m) or {}
    if kind == "gas_cylinder":
        variants["red"] = (m["gas_body"], material("gas_body_red", "a63a2e", .48, .55))
    return variants
