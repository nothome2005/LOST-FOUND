"""Modular airport warehouse and baggage sorting equipment."""

import math

from find_mesh import lathe, loft, rounded_box, sweep_tube
from modeling import box, cylinder, empty, material, mesh, panel, sphere, tube


def _smooth_obj(obj):
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    return obj


BELT_TOP = .900
BELT_WIDTH = .760
MODULE_LENGTH = 2.0
HANGAR_PITCH = math.atan2(.92, 3.88)


def _table_frame(root, m, width, depth, height, finish):
    for x in (-width / 2 + .083, width / 2 - .083):
        for y in (-depth / 2 + .073, depth / 2 - .073):
            box("Upright", (x, y, height / 2), (.066, .066, height), finish, root)
            box("Foot", (x, y, .016), (.110, .098, .032), m["dark"], root, .006)
        box("SideBrace", (x, 0, .22), (.052, depth - .14, .054), finish, root)
    box("CrossBrace", (0, -depth / 2 + .073, .22), (width - .14, .055, .054), finish, root)


def _workbench(root, m):
    _table_frame(root, m, 1.80, .82, .86, m["wood_dark"])
    box("WorkbenchApron", (0, 0, .814), (1.68, .698, .132), m["wood_dark"], root)
    box("WorkSurface", (0, 0, .876), (1.80, .82, .064), m["wood"], root, .017)
    box("OpeningMat", (-.16, .057, .904), (1.14, .64, .015), m["blue_light"], root, .012)
    box("RearStop", (0, -.381, .943), (1.75, .038, .095), m["wood_dark"], root)
    tablet = empty("Tablet", (-.55, .02, .916), root)
    tablet.rotation_euler.z = .18
    box("TabletBody", (0, 0, 0), (.26, .18, .014), m["dark"], tablet, .006)
    box("TabletScreen", (0, 0, .008), (.225, .145, .004), m["tablet"], tablet, .002)
    drawer = empty("Drawer", (.547, .353, .746), root)
    box("DrawerFront", (0, .006, 0), (.49, .053, .140), m["steel"], drawer)
    box("DrawerBody", (0, -.160, -.037), (.46, .337, .062), m["steel"], drawer)
    tube("DrawerPull", [(-.07, .027, .014), (-.06, .056, .014), (.06, .056, .014),
                        (.07, .027, .014)], .011, m["dark"], drawer)
    for x in (-.62, .30):
        for y in (-.197, .309):
            box("MatCorner", (x, y, .913), (.050, .019, .003), m["cream"], root, 0)
    empty("CasePlace", (-.16, .057, .912), root)


def _floor_scale(root, m):
    box("Base", (0, 0, .044), (.875, .80, .088), m["dark"], root, .021)
    box("WeighPlate", (0, .046, .105), (.775, .616, .057), m["steel"], root, .014)
    for x in (-.25, 0, .25):
        box("GripPad", (x, .046, .136), (.09, .49, .009), m["rubber"], root, .004)
    box("Mast", (0, -.361, .467), (.070, .063, .845), m["dark"], root)
    display = empty("Readout", (0, -.324, .861), root)
    display.rotation_euler.x = .26
    box("ReadoutHousing", (0, 0, 0), (.293, .093, .147), m["blue"], display, .014)
    box("DisplayGlass", (0, .050, .013), (.238, .010, .085), m["screen"], display, .006)
    for x in (-.090, .090):
        box("Button", (x, .052, -.045), (.033, .012, .019), m["yellow"], display, .004)
    empty("CasePlace", (0, .046, .142), root)


def _baggage_cart(root, m):
    box("Deck", (0, 0, .175), (.66, .96, .063), m["blue"], root, .018)
    for i in range(5):
        x = (i - 2) * .102
        box("TractionStrip", (x, 0, .209), (.060, .79, .013), m["rubber"], root, .003)
    for x in (-.264, .264):
        for y in (-.318, .305):
            wheel = empty("Caster", (x, y, .069), root)
            box("WheelBracket", (0, 0, .053), (.082, .091, .055), m["steel"], wheel)
            cylinder("Wheel", (0, 0, 0), .069, .044, m["rubber"], wheel, axis="X")
            cylinder("Hub", (0, 0, 0), .030, .049, m["steel"], wheel, axis="X")
    path = [(-.265, .385, .203), (-.265, .385, .865), (-.244, .432, .972),
            (.244, .432, .972), (.265, .385, .865), (.265, .385, .203)]
    tube("PushHandle", path, .025, m["steel"], root, sides=8)
    tube("RubberGrip", [(-.178, .432, .972), (.178, .432, .972)], .029, m["rubber"], root, sides=8)
    box("FrontGuard", (0, .377, .48), (.533, .056, .049), m["blue"], root)
    for i, y in enumerate((-.215, .215), 1):
        empty(f"CasePlace{i:02}", (0, y, .217), root)


def _arrows(root, m, y_positions, branch=False):
    shape = [(-.041, -.088), (.041, -.088), (.041, .015), (.100, .015),
             (0, .120), (-.100, .015), (-.041, .015)]
    for y in y_positions:
        points = [(u, v + y) if not branch else (v + y, -u) for u, v in shape]
        panel("FlowArrow", points, BELT_TOP + .001, .002, m["yellow"] if not branch else m["blue_light"], root)


def _belt_frame(root, m, length, branch=False):
    _table_frame(root, m, .83, length - .10, .765, m["dark"])
    box("MotorTruss", (0, 0, .767), (.826, length, .172), m["steel_dark"], root, .012)
    box("Belt", (0, 0, BELT_TOP - .042), (BELT_WIDTH, length - .042, .084), m["rubber"], root, .016)
    for side in (-1, 1):
        x = side * .405
        if branch and side > 0:
            for y in (-.696, .696):
                box("SplitRail", (x, y, .905), (.054, .608, .084), m["steel"], root)
        else:
            box("SideRail", (x, 0, .905), (.054, length, .084), m["steel"], root, .007)
        for y in (-length / 2 + .115, length / 2 - .115):
            box("EndMarker", (x, y, .950), (.057, .131, .012), m["yellow"], root, .004)
    for y in (-length / 2 + .042, length / 2 - .042):
        cylinder("DriveRoller", (0, y, .846), .052, BELT_WIDTH, m["steel_dark"], root, axis="X")


def _conveyor_straight(root, m):
    _belt_frame(root, m, MODULE_LENGTH)
    _arrows(root, m, (-.64, 0, .64))
    for name, y in (("BeltIn", -MODULE_LENGTH / 2), ("BeltOut", MODULE_LENGTH / 2)):
        empty(name, (0, y, BELT_TOP), root)
    empty("Intercept", (0, 0, BELT_TOP), root)


def _baggage_scanner(root, m):
    for side in (-1, 1):
        x = .512 * side
        box("PortalUpright", (x, 0, .789), (.185, .65, 1.514), m["machine"], root, .023)
        box("FloorFlange", (x, 0, .041), (.235, .76, .082), m["dark"], root)
        box("SafetyBar", (x, .333, 1.132), (.09, .025, .38), m["yellow"], root, .005)
        for z in (1.00, 1.09, 1.18, 1.27):
            box("PaintStripe", (x, .348, z), (.105, .008, .027), m["dark"], root, .002,
                rotation=(0, -.42, 0))
    box("TunnelHood", (0, 0, 1.604), (1.228, .71, .309), m["machine"], root, .029)
    box("TunnelCeiling", (0, 0, 1.435), (.871, .675, .062), m["dark"], root, .006)
    for side in (-1, 1):
        for i in range(7):
            x = (i - 3) * .116
            length = .228 if i in (0, 1, 5, 6) else .168
            box("CurtainStrip", (x, side * .307, 1.408 - length / 2), (.110, .021, length),
                m["rubber"], root, .004)
    box("ControlHousing", (-.335, .362, 1.595), (.315, .063, .148), m["dark"], root, .011)
    box("ScreenBlank", (-.351, .399, 1.603), (.217, .015, .098), m["xray"], root, .005)
    for i, x in enumerate((.10, .17, .24, .31)):
        cylinder("StatusLamp", (x, .358, 1.60), .014, .014,
                 m["green_lit"] if i < 3 else m["red_lit"], root, axis="Y")
    cylinder("MonitorStand", (-.32, .05, 1.845), .030, .170, m["steel_dark"], root)
    monitor = empty("Monitor", (-.32, .10, 1.975), root)
    monitor.rotation_euler.x = .10
    box("MonitorHousing", (0, 0, 0), (.42, .06, .30), m["dark"], monitor, .012)
    box("MonitorScreen", (0, .031, 0), (.36, .012, .24), m["xray"], monitor, .004)
    outline_pts = [(-.10, -.075), (.10, -.075), (.10, .055), (-.10, .055)]
    tube("XrayCase", [(x, .040, z) for x, z in outline_pts], .004, m["xray_line"],
         monitor, sides=4, closed=True)
    tube("XrayHandle", [(-.035, .040, .055), (-.035, .040, .075), (.035, .040, .075),
                        (.035, .040, .055)], .004, m["xray_line"], monitor, sides=4)
    for z in (-.035, .005):
        box("XrayRib", (0, .040, z), (.19, .004, .006), m["xray_line"], monitor, 0)
    indicator = empty("StatusLight", (.379, 0, 1.786), root)
    cylinder("BeaconBase", (0, 0, 0), .052, .027, m["dark"], indicator)
    cylinder("Beacon", (0, 0, .037), .037, .063, m["green_lit"], indicator, upper=.027)
    empty("ScanPoint", (0, 0, BELT_TOP), root)


def _conveyor_diverter(root, m):
    _belt_frame(root, m, MODULE_LENGTH, branch=True)
    section = empty("Branch", (.61, 0, 0), root)
    box("BranchBelt", (.106, 0, BELT_TOP - .039), (.638, .674, .078), m["rubber"], section, .013)
    for y in (-.363, .363):
        box("BranchRail", (.107, y, .908), (.637, .051, .081), m["blue"], section)
        box("BranchLeg", (.360, y, .405), (.067, .067, .810), m["dark"], section)
        box("BranchFoot", (.360, y, .017), (.117, .103, .034), m["dark"], section)
    _arrows(section, m, (.163,), branch=True)
    _arrows(root, m, (-.70, .69))
    gate = empty("GatePivot", (-.376, .259, BELT_TOP), root)
    cylinder("GateAxle", (0, 0, .124), .040, .248, m["dark"], gate)
    box("SwingGate", (0, -.232, .123), (.048, .468, .128), m["blue"], gate, .013)
    box("GateTop", (0, -.232, .185), (.049, .459, .016), m["yellow"], gate, .005)
    empty("BeltIn", (0, -MODULE_LENGTH / 2, BELT_TOP), root)
    empty("BeltOut", (0, MODULE_LENGTH / 2, BELT_TOP), root)
    outlet = empty("BranchOut", (1.035, 0, BELT_TOP), root)
    outlet.rotation_euler.z = -math.pi / 2


def _sorting_robot(root, m):
    box("MountingPlate", (0, 0, .057), (.59, .55, .114), m["steel_dark"], root, .022)
    for x in (-.228, .228):
        for y in (-.213, .213):
            cylinder("AnchorBolt", (x, y, .121), .034, .033, m["steel"], root, sides=6)
    cylinder("Pedestal", (0, 0, .225), .196, .266, m["dark"], root, upper=.173)
    turret = empty("Turret", (0, 0, .339), root)
    cylinder("Turntable", (0, 0, .071), .206, .142, m["yellow"], turret)
    box("ShoulderHousing", (0, 0, .205), (.276, .265, .316), m["yellow"], turret, .040)
    shoulder = empty("Shoulder", (0, 0, .291), turret)
    elbow_at = (0, -.256, .557)
    tube("UpperLink", [(0, 0, 0), (0, -.092, .222), elbow_at], .122, m["yellow"], shoulder, sides=8)
    for x in (-.126, .126):
        cylinder("ShoulderHub", (x, 0, 0), .110, .038, m["steel_dark"], shoulder, axis="X")
    elbow = empty("Elbow", elbow_at, shoulder)
    wrist_at = (0, .680, -.135)
    tube("Forearm", [(0, 0, 0), (0, .335, .034), wrist_at], .096, m["yellow"], elbow, sides=8)
    cylinder("ElbowHub", (0, 0, 0), .120, .246, m["steel_dark"], elbow, axis="X")
    tube("Harness", [(.088, .028, .071), (.111, .176, .107), (.093, .482, .065), (.052, .614, -.044)],
         .019, m["rubber"], elbow)
    wrist = empty("Wrist", wrist_at, elbow)
    cylinder("WristCoupling", (0, 0, -.036), .067, .116, m["steel_dark"], wrist)
    grip = empty("Gripper", (0, 0, -.108), wrist)
    box("GripperBody", (0, 0, 0), (.219, .147, .063), m["dark"], grip, .012)
    for index, side in enumerate((-1, 1), 1):
        jaw = empty(f"Jaw{index}", (side * .099, 0, 0), grip)
        tube("JawFinger", [(0, 0, 0), (side * .033, 0, -.049), (side * .023, 0, -.122),
                           (-side * .025, 0, -.128)], .029, m["steel"], jaw, sides=4)
    empty("PickupPoint", (0, 0, -.153), grip)


def _intake_tray(root, m):
    _table_frame(root, m, .98, .70, .773, m["green"])
    box("TrayFrame", (0, 0, .769), (.98, .70, .090), m["green"], root)
    box("TrayLiner", (0, 0, .818), (.911, .639, .020), m["rubber"], root, .008)
    for x in (-.476, .476):
        box("RaisedSide", (x, 0, .901), (.048, .696, .172), m["green"], root)
    box("RearWall", (0, -.327, .901), (.940, .051, .172), m["green"], root)
    box("FrontLip", (0, .330, .857), (.944, .049, .082), m["green"], root)
    box("TrayLabel", (0, .360, .851), (.242, .015, .064), m["cream"], root, .005)
    for i, x in enumerate((-.29, 0, .29), 1):
        empty(f"IntakeSlot{i:02}", (x, 0, .831), root)


def _claims_board(root, m):
    for x in (-.526, .526):
        box("Stand", (x, -.056, .802), (.059, .057, 1.604), m["steel_dark"], root)
        box("BaseFoot", (x, -.015, .048), (.146, .627, .096), m["steel_dark"], root)
    box("Frame", (0, 0, 1.595), (1.35, .109, .807), m["steel_dark"], root, .019)
    box("CorkSurface", (0, .057, 1.576), (1.256, .018, .657), m["cork"], root, .005)
    box("HeaderStrip", (0, .066, 1.929), (1.256, .023, .105), m["blue"], root)
    box("CardLedge", (0, .090, 1.252), (1.26, .112, .038), m["steel_dark"], root)
    for i, (x, z, tilt) in enumerate(((-.40, 1.591, .043), (0, 1.578, -.043), (.40, 1.595, .025)), 1):
        card = empty(f"Claim{i:02}", (x, .073, z), root)
        card.rotation_euler.y = tilt
        box("Paper", (0, 0, 0), (.300, .006, .396), m["cream"], card, .002)
        box("Picture", (0, .004, .046), (.232, .003, .165), (m["blue"], m["green"], m["yellow"])[i - 1], card, .002)
        cylinder("Pin", (0, .009, .173), .011, .022, m["yellow"], card, axis="Y")


def _hangar_floor(root, m):
    box("ConcreteSlab", (0, 0, -.089), (4.0, 4.0, .174), m["concrete"], root, .007)
    for x in (-1.995, 1.995):
        box("ExpansionJoint", (x, 0, -.003), (.009, 4.0, .005), m["steel_dark"], root, 0)
    for x in (-1.65, 1.65):
        box("LaneMark", (x, 0, .0005), (.056, 4.0, .004), m["yellow"], root, 0)


def _hangar_wall(root, m):
    box("ConcreteKickwall", (0, -.005, .52), (4.0, .20, 1.04), m["concrete"], root, .012)
    box("PlinthCap", (0, -.105, 1.042), (4.0, .035, .042), m["concrete"], root, .006)
    box("ExteriorWall", (0, -.058, 2.59), (4.0, .032, 3.13), m["exterior_wall"], root, .004)
    box("WallCladding", (0, .016, 2.59), (4.0, .097, 3.13), m["wall"], root, .010)
    for i in range(20):
        x = -1.9 + .20 * i
        box("Corrugation", (x, .072, 2.59), (.067, .042, 3.13), m["wall"], root, .008)
    for z in (1.01, 2.09, 4.13):
        box("HorizontalRail", (0, .129, z), (4.0, .071, .088), m["steel_dark"], root, .004)
    for x in (-1.943, 1.943):
        box("WallPost", (x, .125, 2.08), (.114, .128, 4.16), m["steel_dark"], root, .009)


def _profile_prism(name, profile, y_min, y_max, mat, parent):
    """Extrude a counterclockwise XZ profile between two Y planes."""
    count = len(profile)
    vertices = [(x, y_min, z) for x, z in profile] + [(x, y_max, z) for x, z in profile]
    faces = [tuple(range(count)), tuple(reversed(range(count, count * 2)))]
    for i in range(count):
        j = (i + 1) % count
        faces.append((j, i, i + count, j + count))
    return mesh(name, vertices, faces, mat, (0, 0, 0), parent)


def _hangar_frame(root, m):
    pitch = math.atan2(.92, 3.88)
    for x in (-3.88, 3.88):
        side = -1 if x < 0 else 1
        box("PortalColumn", (x, 0, 2.075), (.237, .229, 4.15), m["steel_dark"], root, .010)
        box("ColumnFoot", (x, 0, .061), (.388, .363, .122), m["dark"], root, .011)
        box("KickGuard", (x, 0, .390), (.276, .269, .660), m["yellow"], root, .011)
        box("Rafter", (x / 2, 0, 4.595), (4.00, .222, .227), m["steel_dark"], root, .010,
            rotation=(0, side * pitch, 0))
        tube("KneeBrace", [(x, 0, 3.41), (x - side * .948, 0, 4.256)],
             .069, m["steel_dark"], root, sides=4)
    box("RidgePlate", (0, 0, 5.050), (.391, .245, .224), m["steel_dark"], root)


def _ceiling_bay_lamp(root, m):
    """Wide twin-tube industrial high-bay luminaire suspended cleanly below the central duct."""
    pitch = math.atan2(.92, 3.88)
    # Main reflector hood & end caps (1.76m wide x 0.34m deep, mounted at y=4.02 in hangar)
    box("ReflectorHood", (0, 0, .035), (1.76, .34, .075), m["steel_dark"], root, .008)
    box("BallastSpine", (0, 0, .085), (1.42, .12, .035), m["dark"], root, .005)
    # Twin emissive diffuser tubes
    for y_off in (-.075, .075):
        box("DiffuserTube", (0, y_off, -.012), (1.64, .095, .024), m["lamp"], root, .005)
    # Center baffle & end ribs
    box("CenterBaffle", (0, 0, -.006), (1.64, .025, .028), m["dark"], root, .002)
    for x in (-.82, 0.0, .82):
        box("GuardRib", (x, 0, -.016), (.024, .31, .022), m["steel_dark"], root, .003)
    # Suspension rods at x = +-0.55 (clearing the 0.62m central duct) up to roof slope
    rod_top = 5.0726 - math.tan(pitch) * .55 - 4.02 + .02
    for x in (-.55, .55):
        tube("HangerRod", [(x, 0, .072), (x, 0, rod_top)], .010, m["steel_dark"], root, sides=6)
        box("RoofClamp", (x, 0, rod_top), (.06, .06, .03), m["dark"], root, .003)


def _hangar_gable(root, m):
    slope = math.tan(HANGAR_PITCH)
    half_width = 4.03
    base = 3.90
    cladding_y = -.04

    def top_at(x):
        # Follows the underside of the roof cladding, tucked 25 mm into it.
        return 5.0726 - slope * abs(x) + .025

    profile = [(-half_width, base), (half_width, base),
               (half_width, top_at(half_width)), (0, top_at(0)),
               (-half_width, top_at(half_width))]
    _profile_prism("GableCladding", profile, cladding_y - .0645, cladding_y + .0645,
                   m["wall"], root)
    for i in range(40):
        x = -3.9 + .2 * i
        height = top_at(x) - base - .02
        box("GableRib", (x, cladding_y + .0855, base + height / 2), (.067, .042, height),
            m["wall"], root, .004)
    for side in (-1, 1):
        box("RakeBeam", (side * 2.01, cladding_y + .10, 4.586), (4.14, .07, .11),
            m["steel_dark"], root, .004, rotation=(0, side * HANGAR_PITCH, 0))


def _hangar_roof(root, m):
    pitch = math.atan2(.92, 3.88)
    for side in (-1, 1):
        roof = empty("Slope", (side * 2.02, 0, 4.665), root)
        roof.rotation_euler.y = side * pitch
        box("Cladding", (0, 0, 0), (4.17, 4.0, .139), m["roof"], roof, .008)
        for i in range(16):
            x = (-1.935 + i * .258)
            box("RoofRib", (x, 0, .087), (.078, 4.0, .068), m["roof"], roof, .006)
    box("RoofCap", (0, 0, 5.17), (.40, 4.0, .100), m["steel_dark"], root)
    box("RidgeVent", (0, 0, 5.28), (.46, 3.50, .22), m["roof"], root, .012)
    box("RidgeVentLip", (0, 0, 5.42), (.66, 3.66, .06), m["steel_dark"], root, .006)
    for side in (-1, 1):
        box("VentLouvre", (side * .245, 0, 5.30), (.02, 3.44, .06), m["steel_dark"], root, 0)
    for y in (-1.55, 0.0, 1.55):
        box("VentRib", (0, y, 5.30), (.50, .06, .20), m["steel_dark"], root, .002)
    for x in (-.30, .30):
        box("VentPost", (x, 0, 5.20), (.05, .05, .12), m["steel_dark"], root, .002)


def _hangar_window(root, m):
    box("ConcreteKickwall", (0, -.005, .52), (4.0, .20, 1.04), m["concrete"], root, .012)
    box("PlinthCap", (0, -.105, 1.042), (4.0, .035, .042), m["concrete"], root, .006)
    box("ExteriorWallBelow", (0, -.058, 1.56), (4.0, .032, 1.04), m["exterior_wall_sill"], root, .004)
    box("LowerCladding", (0, .016, 1.57), (4.0, .097, 1.06), m["wall"], root, .010)
    for i in range(20):
        x = -1.9 + .20 * i
        box("Corrugation", (x, .072, 1.57), (.067, .042, 1.06), m["wall"], root, .008)
    box("ExteriorSill", (0, -.092, 2.070), (4.0, .112, .062), m["exterior_wall"], root, .008)
    box("SillRail", (0, .02, 2.125), (4.0, .165, .075), m["window_steel"], root, .006)
    box("HeaderRail", (0, .02, 4.095), (4.0, .165, .11), m["window_steel"], root, .006)
    for x in (-1.945, 1.945):
        box("WindowPost", (x, .025, 3.11), (.11, .165, 2.05), m["window_steel"], root, .009)
    box("Glazing", (0, .004, 3.11), (3.78, .016, 1.90), m["glass_lit"], root, 0)
    for i in range(1, 6):
        box("Mullion", (-1.945 + 3.89 * i / 6.0, .005, 3.11), (.048, .105, 1.90), m["window_steel"], root, .003)
    box("Transom", (0, .005, 3.20), (3.78, .105, .052), m["window_steel"], root, .003)
    box("InteriorSill", (0, .135, 2.18), (3.9, .10, .05), m["steel"], root, .004)


_PIXEL_FONT = {
    "E": ("#####", "#....", "#....", "####.", "#....", "#....", "#####"),
    "X": ("#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"),
    "I": ("#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####"),
    "T": ("#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."),
}


def _pixel_text(root, text, center_x, center_z, pixel, y, mat, flip_x=False):
    width = (len(text) * 5 + (len(text) - 1) * 1.5) * pixel
    cursor = center_x - width / 2
    top = center_z + 3.5 * pixel
    for character in text:
        rows = _PIXEL_FONT[character]
        for row, line in enumerate(rows):
            for column, cell in enumerate(line):
                if cell == "#":
                    cell_x = cursor + (column + .5) * pixel
                    if flip_x:
                        cell_x = 2 * center_x - cell_x
                    box("SignPixel", (cell_x, y, top - (row + .5) * pixel),
                        (.9 * pixel, .006, .9 * pixel), mat, root, 0)
        cursor += 6.5 * pixel


def _hangar_door(root, m):
    # Wall module with a recessed exit doorway at its centre.
    for side in (-1, 1):
        x = side * 1.31
        box("ConcreteKickwall", (x, -.005, .52), (1.38, .20, 1.04), m["concrete"], root, .012)
        box("PlinthCap", (x, -.105, 1.042), (1.38, .035, .042), m["concrete"], root, .006)
        box("ExteriorWall", (x, -.058, 2.59), (1.38, .032, 3.13), m["exterior_wall"], root, .004)
        box("WallCladding", (x, .016, 2.59), (1.38, .097, 3.13), m["wall"], root, .010)
        for z in (1.01, 2.09):
            box("HorizontalRail", (x, .129, z), (1.38, .071, .088), m["steel_dark"], root, .004)
    box("ExteriorWall", (0, -.058, 3.2075), (1.24, .032, 1.895), m["exterior_wall"], root, .004)
    box("WallCladding", (0, .016, 3.2075), (1.24, .097, 1.895), m["wall"], root, .010)
    for i in range(20):
        x = -1.9 + .20 * i
        if abs(x) <= .5:
            box("Corrugation", (x, .072, 3.2075), (.067, .042, 1.895), m["wall"], root, .008)
        else:
            box("Corrugation", (x, .072, 2.59), (.067, .042, 3.13), m["wall"], root, .008)
    box("HorizontalRail", (0, .129, 4.13), (4.0, .071, .088), m["steel_dark"], root, .004)
    for x in (-1.943, 1.943):
        box("WallPost", (x, .125, 2.08), (.114, .128, 4.16), m["steel_dark"], root, .009)
    for x in (-.675, .675):
        box("DoorPost", (x, .125, 2.08), (.11, .128, 4.16), m["steel_dark"], root, .009)

    # Steel frame around the structural opening.
    for x in (-.575, .575):
        box("DoorJamb", (x, .012, 1.10), (.09, .22, 2.20), m["steel_dark"], root, .004)
    box("DoorHead", (0, .012, 2.205), (1.24, .22, .11), m["steel_dark"], root, .004)
    box("DoorThreshold", (0, .012, .02), (1.24, .22, .04), m["steel_dark"], root, .002)
    for x in (-.60, .60):
        box("OuterCasing", (x, -.092, 1.13), (.062, .036, 2.26), m["steel_dark"], root, .004)
    box("OuterCasingTop", (0, -.092, 2.245), (1.262, .036, .062), m["steel_dark"], root, .004)

    # Hinge barrels stay on the frame while the leaf swings out.
    for z in (.35, 1.10, 1.85):
        _smooth_obj(cylinder("HingeBarrel", (-.54, -.055, z), .028, .16, m["door_steel"], root, sides=14))
        _smooth_obj(cylinder("HingeCap", (-.54, -.055, z + .085), .034, .012, m["steel_dark"], root, sides=14))

    leaf = empty("DoorLeaf", (-.54, 0, 0), root)
    box("LeafBottom", (.53, .015, .66), (1.06, .06, 1.24), m["door_paint"], leaf, .005)
    box("LeafTop", (.53, .015, 1.97), (1.06, .06, .38), m["door_paint"], leaf, .005)
    box("LeafLeft", (.11, .015, 1.53), (.22, .06, .50), m["door_paint"], leaf, .005)
    box("LeafRight", (.89, .015, 1.53), (.34, .06, .50), m["door_paint"], leaf, .005)
    for z in (1.263, 1.797):
        box("VisionFrame", (.47, .015, z), (.58, .092, .048), m["door_steel"], leaf, .004)
    for x in (.203, .737):
        box("VisionFrame", (x, .015, 1.53), (.048, .092, .58), m["door_steel"], leaf, .004)
    for vx in (.205, .735):
        for vz in (1.265, 1.795):
            cylinder("FrameBolt", (vx, .063, vz), .007, .008, m["chrome"], leaf, axis="Y", sides=6)
    box("VisionGlass", (.47, .015, 1.53), (.56, .02, .54), m["door_glass"], leaf, 0)
    for z in (1.39, 1.53, 1.67):
        box("GlassWire", (.47, .027, z), (.49, .006, .009), m["steel_dark"], leaf, 0)
    for x in (.34, .47, .60):
        box("GlassWire", (x, .027, 1.53), (.009, .006, .49), m["steel_dark"], leaf, 0)
    for z in (.35, 1.10, 1.85):
        box("HingeStrap", (.075, -.037, z), (.15, .012, .09), m["door_steel"], leaf, .003)
    box("KickPlateIn", (.53, .050, .20), (1.00, .010, .32), m["door_steel"], leaf, .003)
    box("KickPlateOut", (.53, -.020, .20), (1.00, .010, .32), m["door_steel"], leaf, .003)
    for kx in (.06, .98):
        for kz in (.06, .34):
            cylinder("KickRivet", (kx, .057, kz), .006, .006, m["steel_dark"], leaf, axis="Y", sides=6)

    # Hydraulic door closer and articulated arm at top hinge corner (+Y side, visible when door opens).
    box("CloserPlate", (.21, .050, 2.02), (.28, .012, .085), m["door_steel"], leaf, .003)
    box("CloserBody", (.22, .078, 2.02), (.22, .048, .058), m["steel_dark"], leaf, .006)
    _smooth_obj(cylinder("CloserCap", (.12, .078, 2.02), .030, .022, m["door_steel"], leaf, axis="X", sides=14))
    _smooth_obj(cylinder("CloserPinion", (.14, .078, 2.06), .016, .036, m["chrome"], leaf, sides=12))
    _smooth_obj(tube("CloserArmA", [(.14, .078, 2.08), (.03, .145, 2.13)], .010, m["door_steel"], leaf, sides=8))
    _smooth_obj(tube("CloserArmB", [(.03, .145, 2.13), (.26, .052, 2.16)], .009, m["steel_dark"], leaf, sides=8))

    # Heavy industrial panic crash bar (+Y side, clearly silhouetted when open) and exterior lever.
    box("PanicChassis", (.53, .058, 1.00), (.86, .024, .082), m["steel_dark"], leaf, .004)
    box("PanicTouchBar", (.53, .084, 1.00), (.74, .034, .062), m["chrome"], leaf, .006)
    box("PanicLatchLeft", (.105, .068, 1.00), (.095, .054, .148), m["door_steel"], leaf, .006)
    box("PanicLatchRight", (.965, .068, 1.00), (.105, .060, .156), m["door_steel"], leaf, .006)
    box("PanicLatchNose", (1.022, .068, 1.00), (.028, .028, .046), m["dark"], leaf, .003)
    box("OutsidePlate", (.93, -.032, 1.02), (.11, .014, .24), m["door_steel"], leaf, .003)
    _smooth_obj(cylinder("LeverSpindle", (.93, -.063, 1.02), .014, .075, m["door_steel"], leaf, axis="Y", sides=12))
    _smooth_obj(tube("LeverHandle", [(.93, -.098, 1.02), (.86, -.098, 1.02), (.80, -.082, 1.02)],
         .016, m["door_steel"], leaf, sides=10))

    # Illuminated EXIT sign over the door on the interior face.
    box("ExitHousing", (0, .105, 2.52), (.62, .05, .24), m["exit_sign"], root, .004)
    _pixel_text(root, "EXIT", 0, 2.52, .0215, .134, m["exit_letters"], flip_x=True)

    # Industrial floodlight above exterior door + galvanized conduits, junction boxes, and wall switch.
    box("LampMount", (0, -.092, 2.58), (.28, .034, .12), m["dark"], root, .004)
    for sx in (-.13, .13):
        box("LampBracketArm", (sx, -.130, 2.58), (.022, .078, .045), m["steel_dark"], root, .003)
    box("LampHousing", (0, -.168, 2.58), (.35, .135, .125), m["dark"], root, .007,
        rotation=(math.radians(22), 0, 0))
    box("LampBezel", (0, -.212, 2.562), (.32, .025, .105), m["steel_dark"], root, .003,
        rotation=(math.radians(22), 0, 0))
    box("LampGlass", (0, -.222, 2.558), (.27, .018, .080), m["door_lamp"], root, .002,
        rotation=(math.radians(22), 0, 0))

    # Upper-left wall junction boxes (next to downspout corner).
    box("JunctionBoxA", (-1.62, -.096, 2.94), (.14, .048, .14), m["steel"], root, .005)
    box("JunctionCoverA", (-1.62, -.122, 2.94), (.125, .008, .125), m["door_steel"], root, .002)
    box("JunctionBoxB", (-1.38, -.094, 2.95), (.10, .042, .11), m["steel_dark"], root, .004)
    _smooth_obj(tube("ConduitCornerBridge", [(-1.95, -.088, 2.95), (-1.69, -.088, 2.95)], .012, m["steel"], root, sides=10))
    _smooth_obj(tube("ConduitBoxBridge", [(-1.55, -.088, 2.95), (-1.43, -.088, 2.95)], .012, m["steel"], root, sides=10))
    _smooth_obj(tube("ConduitDropLoop", [(-1.62, -.088, 2.87), (-1.62, -.098, 2.66), (-1.75, -.098, 2.56), (-1.94, -.092, 2.64)],
         .009, m["dark"], root, sides=8))
    _smooth_obj(tube("ConduitUpFeed", [(-1.38, -.088, 3.005), (-1.38, -.088, 3.98)],
         .012, m["steel"], root, sides=10))

    # Right conduit run from floodlight to wall light switch box beside the doorway.
    _smooth_obj(tube("DoorConduit", [(.16, -.090, 2.58), (.80, -.090, 2.58), (.85, -.090, 2.53), (.86, -.090, 1.38)],
         .016, m["steel"], root, sides=10))
    for cx, cz in ((.48, 2.58), (.86, 2.25), (.86, 1.75)):
        box("ConduitClamp", (cx, -.084, cz), (.042, .024, .024), m["steel_dark"], root, .002)
    box("WallSwitchBox", (.86, -.098, 1.32), (.098, .046, .148), m["camera_body"], root, .005)
    box("WallSwitchPlate", (.86, -.123, 1.32), (.078, .008, .122), m["steel"], root, .002)
    box("WallSwitchToggle", (.86, -.131, 1.32), (.024, .014, .038), m["dark"], root, .002)

    # Concrete stoop and safety-yellow guard rails outside the door.
    box("StoopSlab", (0, -.94, -.15), (2.10, 1.92, .30), m["stoop_concrete"], root, .006)
    box("StoopNosing", (0, -1.895, -.10), (2.10, .03, .20), m["steel_dark"], root, .002)
    box("HazardStripe", (0, -1.80, .0015), (2.04, .09, .003), m["stoop_paint"], root, 0)
    for x in (-.99, .99):
        for y in (-.22, -1.82):
            box("RailPost", (x, y, .51), (.06, .06, 1.02), m["safety_yellow"], root, .005)
            box("RailFoot", (x, y, .012), (.14, .14, .024), m["steel_dark"], root, .003)
            for bx in (-1, 1):
                for by in (-1, 1):
                    cylinder("RailBolt", (x + bx * .048, y + by * .048, .028), .008, .012, m["door_steel"], root, sides=6)
        box("RailTop", (x, -1.02, 1.00), (.055, 1.66, .055), m["safety_yellow"], root, .005)
        box("RailMid", (x, -1.02, .55), (.045, 1.66, .045), m["safety_yellow"], root, .005)
    box("StepNosing", (0, -1.86, -.02), (2.04, .10, .04), m["stoop_concrete"], root, .008)


def _wrench(root, m, x, z, length):
    tube("Shaft", [(x, .045, z - length / 2), (x, .045, z + length / 2)], .011, m["steel"], root, sides=6)
    cylinder("RingEnd", (x, .045, z - length / 2 - .012), .024, .018, m["steel"], root, axis="Y")
    for side in (-1, 1):
        box("Jaw", (x + side * .017, .045, z + length / 2 + .018), (.013, .018, .042), m["steel"], root, .003)


def _screwdriver(root, m, x, z, handle_mat):
    cylinder("Handle", (x, .048, z + .095), .016, .09, handle_mat, root)
    tube("Blade", [(x, .048, z + .05), (x, .048, z - .075)], .006, m["steel"], root, sides=6)
    box("Tip", (x, .048, z - .085), (.016, .008, .022), m["steel"], root, .002)


def _pegboard(root, m):
    box("Board", (0, 0, .5), (1.7, .03, 1.0), m["wood_dark"], root, .008)
    for z in (.02, .98):
        box("Trim", (0, .005, z), (1.7, .04, .04), m["wood"], root, .004)
    for ix in range(12):
        for iz in range(7):
            box("Hole", (-.75 + ix * .136, .017, .12 + iz * .126), (.014, .006, .014), m["dark"], root, 0)
    _wrench(root, m, -.62, .55, .20)
    _wrench(root, m, -.48, .50, .16)
    _screwdriver(root, m, -.25, .52, m["red"])
    _screwdriver(root, m, -.15, .52, m["yellow"])
    _screwdriver(root, m, -.05, .52, m["blue"])
    tube("HammerHandle", [(.18, .045, .36), (.18, .045, .62)], .012, m["wood"], root, sides=6)
    box("HammerHead", (.18, .045, .64), (.10, .035, .045), m["steel"], root, .006)
    for side in (-1, 1):
        tube("PlierJaw", [(.42 + side * .012, .045, .60), (.42 - side * .008, .045, .50)],
             .008, m["steel"], root, sides=4)
        tube("PlierGrip", [(.42 - side * .008, .045, .50), (.42 + side * .030, .045, .36)],
             .011, m["red"], root, sides=6)
    cylinder("TapeRoll", (.62, .05, .45), .040, .030, m["cream"], root, axis="Y")
    box("SquareBlade", (-.425, .045, .16), (.25, .008, .04), m["steel"], root, .002)
    box("SquareStock", (-.53, .045, .26), (.04, .008, .24), m["steel"], root, .002)
    tube("LevelBody", [(.05, .045, .20), (.55, .045, .20)], .018, m["yellow"], root, sides=4)
    box("LevelVial", (.30, .062, .20), (.06, .012, .024), m["glass_lit"], root, .003)


def _toolbox(root, m):
    box("Bottom", (0, 0, .011), (.50, .24, .022), m["red"], root, .006)
    box("FrontWall", (0, .109, .111), (.50, .022, .178), m["red"], root, .006)
    box("BackWall", (0, -.109, .111), (.50, .022, .178), m["red"], root, .006)
    for side in (-1, 1):
        box("SideWall", (side * .239, 0, .111), (.022, .196, .178), m["red"], root, .006)
        box("RimSide", (side * .246, 0, .196), (.028, .252, .020), m["red"], root, .004)
        box("LatchPlate", (side * .155, .127, .150), (.056, .014, .070), m["steel"], root, .003)
        box("LatchClasp", (side * .155, .1265, .104), (.032, .012, .026), m["steel_dark"], root, .002)
        tube("SideHandle", [(side * .252, -.040, .150), (side * .275, -.006, .150),
                            (side * .275, .006, .150), (side * .252, .040, .150)],
             .009, m["dark"], root, sides=6)
        cylinder("HingeKnuckle", (side * .155, -.121, .207), .012, .034,
                 m["steel_dark"], root, axis="X")
    box("RimFront", (0, .112, .196), (.464, .028, .020), m["red"], root, .004)
    box("RimBack", (0, -.112, .196), (.464, .028, .020), m["red"], root, .004)
    box("TrayFloor", (0, 0, .199), (.452, .194, .012), m["dark"], root, .003)
    for side in (-1, 1):
        box("TrayDivider", (side * .075, 0, .193), (.010, .192, .024), m["dark"], root, .002)
    box("LabelPlate", (0, .1215, .163), (.100, .004, .032), m["cream"], root, .001)
    box("LabelLine", (0, .1245, .163), (.072, .002, .006), m["dark"], root, 0)
    box("HingeStrip", (0, -.121, .209), (.340, .010, .012), m["steel_dark"], root, .002)
    tube("StandScrewdriverBlade", [(-.160, .058, .206), (-.146, .046, .284)], .005,
         m["steel"], root, sides=6)
    tube("StandScrewdriverHandle", [(-.146, .046, .284), (-.132, .034, .368)], .017,
         m["yellow"], root, sides=8)
    tube("StandScrewdriverBBlade", [(-.088, .068, .206), (-.080, .056, .272)], .004,
         m["steel"], root, sides=6)
    tube("StandScrewdriverBHandle", [(-.080, .056, .272), (-.072, .044, .342)], .014,
         m["blue"], root, sides=8)
    tube("WrenchBody", [(-.115, -.055, .213), (.105, -.055, .213)], .008, m["steel"], root, sides=6)
    for end, outward in ((-.115, -1), (.105, 1)):
        tube("WrenchJaw", [(end, -.055, .213), (end + outward * .028, -.072, .213)], .007,
             m["steel"], root, sides=5)
        tube("WrenchJaw", [(end, -.055, .213), (end + outward * .028, -.038, .213)], .007,
             m["steel"], root, sides=5)
    tube("PlierGrip", [(.125, -.040, .214), (.218, .030, .214)], .009, m["red"], root, sides=6)
    tube("PlierGrip", [(.125, .030, .214), (.218, -.040, .214)], .009, m["red"], root, sides=6)
    tube("PlierNose", [(.125, -.040, .214), (.078, -.068, .206)], .005, m["steel"], root, sides=5)
    tube("PlierNose", [(.125, .030, .214), (.078, .058, .206)], .005, m["steel"], root, sides=5)
    lid = empty("Lid", (0, -.118, .208), root)
    lid.rotation_euler.x = 1.95
    box("LidPanel", (0, .125, .011), (.52, .250, .022), m["red"], lid, .006)
    box("LidFront", (0, .244, -.020), (.496, .012, .040), m["red"], lid, .004)
    for side in (-1, 1):
        box("LidSide", (side * .254, .125, -.020), (.012, .250, .040), m["red"], lid, .004)
    tube("LidHandle", [(-.060, .262, -.015), (0, .272, -.008), (.060, .262, -.015)],
         .009, m["dark"], lid, sides=6)


def _notice_board(root, m):
    box("Frame", (0, 0, .5), (1.5, .04, 1.0), m["wood_dark"], root, .010)
    box("Cork", (0, .022, .5), (1.40, .012, .90), m["cork"], root, .004)
    papers = ((-.52, .62, .05), (-.20, .68, -.04), (.12, .60, .03), (.45, .66, -.06),
              (-.35, .28, .04), (.30, .25, -.05))
    for i, (x, z, tilt) in enumerate(papers, 1):
        paper = empty(f"Paper{i:02}", (x, .030, z), root)
        paper.rotation_euler.y = tilt
        box("Sheet", (0, 0, 0), (.21, .004, .28), m["paper"], paper, .001)
        cylinder("Pin", (0, .006, .12), .008, .014, m["red"] if i % 2 else m["yellow"], paper, axis="Y")
    stickies = ((-.05, .30, "sticky"), (.55, .35, "sticky"), (-.60, .30, "sticky_pink"),
                (.05, .86, "sticky_blue"), (.60, .86, "sticky"), (-.55, .86, "sticky"))
    for i, (x, z, key) in enumerate(stickies, 1):
        note = empty(f"Sticky{i:02}", (x, .031, z), root)
        note.rotation_euler.y = .12 * (i % 3 - 1)
        box("Note", (0, 0, 0), (.075, .005, .075), m[key], note, .001)
    for x, z in ((.18, .42), (-.12, .45)):
        box("PhotoBorder", (x, .031, z), (.16, .004, .13), m["paper"], root, .001)
        box("Photo", (x, .034, z + .008), (.13, .003, .095), m["screen"], root, 0)


def _terminal_pc(root, m):
    _table_frame(root, m, 1.10, .65, .74, m["wood_dark"])
    box("DeskTop", (0, 0, .748), (1.10, .65, .044), m["wood"], root, .012)
    box("DeskUnderboard", (0, -.12, .45), (1.00, .02, .40), m["wood_dark"], root)

    tower = empty("PCTower", (.36, 0, .21), root)
    box("TowerCase", (0, 0, 0), (.20, .44, .38), m["machine"], tower, .008)
    box("TowerBezel", (0, .221, 0), (.19, .012, .37), m["dark"], tower, .004)
    box("CDDrive", (0, .225, .12), (.14, .008, .035), m["machine"], tower, .002)
    cylinder("PowerButton", (.06, .226, .04), .010, .008, m["green_lit"], tower, axis="Y")

    mon = empty("Monitor", (-.08, 0, .77), root)
    cylinder("StandFoot", (0, 0, .012), .11, .024, m["machine"], mon)
    cylinder("StandNeck", (0, 0, .044), .038, .050, m["steel_dark"], mon)
    box("MonitorHousing", (0, 0, .205), (.42, .36, .34), m["machine"], mon, .020)
    box("MonitorBackSlope", (0, -.12, .205), (.32, .22, .26), m["machine"], mon, .028)
    box("MonitorBezel", (0, .175, .205), (.38, .022, .30), m["dark"], mon, .008)
    box("ScreenGlass", (0, .186, .205), (.33, .010, .25), m["screen"], mon, .004)

    kb = empty("Keyboard", (-.08, .20, .775), root)
    kb.rotation_euler.x = -.08
    box("KeyboardBase", (0, 0, 0), (.36, .14, .018), m["machine"], kb, .004)
    box("KeyBlock", (0, .008, .010), (.33, .11, .006), m["dark"], kb, .002)

    mouse = empty("Mouse", (.22, .18, .773), root)
    box("MouseBody", (0, 0, 0), (.065, .10, .024), m["machine"], mouse, .006)
    box("MouseButtons", (0, .025, .012), (.055, .035, .004), m["dark"], mouse, .002)

    empty("TerminalView", (-.08, .55, 1.05), root)


def _ceiling_duct(root, m):
    box("DuctBody", (0, 0, 0), (.62, 3.90, .52), m["steel"], root, .012)
    for y in (-1.925, 0.0, 1.925):
        box("DuctFlange", (0, y, 0), (.68, .055, .58), m["steel_dark"], root, .005)
    for y in (-1.30, 1.30):
        for x in (-.20, .20):
            tube("HangerRod", [(x, y, .26), (x, y, .62)], .011, m["steel_dark"], root, sides=6)
        box("HangerBracket", (0, y, .635), (.55, .05, .03), m["steel_dark"], root, .004)
    box("VentFrame", (.318, -.55, -.045), (.022, .80, .40), m["steel_dark"], root, .004)
    for i in range(6):
        box("VentSlat", (.332, -.55, -.205 + i * .064), (.014, .72, .02), m["dark"], root, .002)
    cylinder("BranchCollar", (-.335, .9, .02), .10, .06, m["steel_dark"], root, axis="X")
    cylinder("BranchBlind", (-.368, .9, .02), .082, .015, m["dark"], root, axis="X")
    box("StencilPlate", (.318, .95, .15), (.008, .28, .12), m["yellow"], root, .002)


def _wall_conduit(root, m):
    tube("MainConduit", [(-1.92, .075, 0), (1.92, .075, 0)], .032, m["steel_dark"], root, sides=8)
    tube("LowConduit", [(-1.92, .075, -.16), (1.92, .075, -.16)], .016, m["steel_dark"], root, sides=6)
    for x in (-1.5, -.2, 1.1):
        box("ClampPlate", (x, .032, -.075), (.05, .064, .25), m["steel_dark"], root, .003)
        box("StrapTop", (x, .075, 0), (.056, .036, .086), m["steel_dark"], root, .003)
        box("StrapLow", (x, .075, -.16), (.038, .034, .052), m["steel_dark"], root, .002)
    box("JunctionBox", (1.52, .058, .17), (.26, .10, .32), m["panel"], root, .008)
    box("JunctionDoor", (1.52, .112, .17), (.21, .012, .27), m["panel"], root, .004)
    box("PipeStub", (1.52, .075, .015), (.05, .05, .04), m["steel_dark"], root, .003)
    cylinder("Indicator", (1.44, .122, .24), .014, .012, m["green_lit"], root, axis="Y")


def _electrical_panel(root, m):
    box("Cabinet", (0, .065, .53), (.78, .13, 1.06), m["panel"], root, .010)
    box("Door", (0, .137, .53), (.69, .022, .93), m["panel"], root, .006)
    box("DoorInset", (0, .150, .53), (.60, .006, .84), m["steel_dark"], root, .003)
    box("Handle", (.27, .152, .46), (.035, .028, .16), m["dark"], root, .004)
    box("LabelPlate", (0, .157, .90), (.30, .006, .072), m["cream"], root, .002)
    box("WarningTag", (-.24, .157, .74), (.08, .006, .11), m["yellow"], root, .002)
    for side in (-1, 1):
        for z in (.42, .66):
            box("Hinge", (side * .335, .148, z), (.035, .022, .10), m["dark"], root, .002)
    for i in range(5):
        box("VentSlat", (0, .155, .155 + i * .03), (.44, .006, .013), m["dark"], root, .001)
    cylinder("Indicator", (.20, .155, .86), .013, .010, m["green_lit"], root, axis="Y")
    for x in (-.22, .22):
        cylinder("StubPipe", (x, .04, -.03), .026, .08, m["steel_dark"], root)


def _fire_extinguisher(root, m):
    # Wall mount bracket with retention strap
    box("Bracket", (0, .014, .02), (.18, .024, .34), m["steel_dark"], root, .004)
    for sx in (-.065, .065):
        for sz in (-.12, .15):
            cylinder("Bolt", (sx, .028, sz), .008, .008, m["chrome"], root, axis="Y", sides=8)
    box("BracketHook", (0, .052, .12), (.05, .055, .04), m["dark"], root, .003)
    cylinder("Strap", (0, .115, -.08), .082, .024, m["dark"], root, sides=20)
    # Glossy safety-red tank with foot ring and domed shoulder
    cylinder("FootRing", (0, .115, -.355), .079, .024, m["dark"], root, sides=24)
    cylinder("Body", (0, .115, -.105), .077, .48, m["red_gloss"], root, sides=24)
    cylinder("ShoulderLow", (0, .115, .152), .077, .036, m["red_gloss"], root, upper=.060, sides=24)
    cylinder("ShoulderTop", (0, .115, .184), .060, .028, m["red_gloss"], root, upper=.028, sides=24)
    # Front instruction decal band
    box("DecalPlate", (0, .191, -.05), (.088, .004, .18), m["cream"], root, .001)
    box("DecalHeader", (0, .194, .015), (.078, .003, .032), m["dark"], root, 0)
    for lz in (-.025, -.055, -.085, -.112):
        box("DecalLine", (0, .194, lz), (.068, .002, .010), m["dark"], root, 0)
    # Brass valve, pressure gauge, squeeze levers & yellow pull pin
    cylinder("Neck", (0, .115, .212), .024, .034, m["brass"], root, sides=14)
    box("ValveBody", (0, .115, .245), (.056, .044, .042), m["brass"], root, .004)
    cylinder("GaugeBezel", (0, .142, .245), .017, .014, m["chrome"], root, axis="Y", sides=14)
    cylinder("GaugeFace", (0, .150, .245), .013, .004, m["cream"], root, axis="Y", sides=12)
    box("GaugeGreen", (0, .153, .249), (.012, .002, .006), m["green_lit"], root, 0)
    box("CarryHandle", (0, .105, .268), (.022, .105, .014), m["dark"], root, .003, rotation=(math.radians(-8), 0, 0))
    box("SqueezeLever", (0, .100, .295), (.022, .115, .012), m["dark"], root, .003, rotation=(math.radians(-18), 0, 0))
    cylinder("PullPin", (-.038, .125, .258), .014, .005, m["yellow"], root, axis="X", sides=12)
    # Curved rubber hose clipped to side + flared conical horn nozzle
    tube("Hose", [(.028, .120, .242), (.092, .142, .210), (.115, .145, .06),
                  (.112, .140, -.12), (.105, .135, -.25)],
         .011, m["rubber"], root, sides=8)
    cylinder("NozzleCollar", (.105, .135, -.265), .016, .024, m["brass"], root, sides=12)
    cylinder("NozzleHorn", (.105, .135, -.315), .030, .085, m["dark"], root, upper=.015, sides=16)
    # Clean safety wall placard above
    box("Sign", (0, .010, .44), (.20, .012, .23), m["cream"], root, .002)
    box("SignBorder", (0, .017, .515), (.185, .004, .058), m["red_gloss"], root, .001)
    box("SignIcon", (0, .017, .425), (.052, .004, .092), m["red_gloss"], root, .001)
    box("SignText", (0, .017, .355), (.12, .004, .018), m["dark"], root, .001)


def _wall_clock(root, m):
    cylinder("Rim", (0, .035, 0), .235, .07, m["clock_rim"], root, axis="Y", sides=24)
    cylinder("Face", (0, .074, 0), .205, .014, m["clock_face"], root, axis="Y", sides=24)
    for i in range(12):
        angle = i * math.tau / 12
        length = .040 if i % 3 == 0 else .026
        box("Tick", (math.sin(angle) * .166, .084, math.cos(angle) * .166),
            (.016 if i % 3 == 0 else .011, .006, length), m["dark"], root, 0,
            rotation=(0, angle, 0))
    hour_hand = empty("HourHand", (0, .089, 0), root)
    hour_mesh = box("HourHandMesh", (0, 0, .054), (.020, .008, .108), m["dark"], hour_hand, .002)
    hour_mesh["merge_name"] = "HourHandMesh"
    minute_hand = empty("MinuteHand", (0, .089, 0), root)
    minute_mesh = box("MinuteHandMesh", (0, 0, .082), (.014, .008, .164), m["dark"], minute_hand, .002)
    minute_mesh["merge_name"] = "MinuteHandMesh"
    second_hand = empty("SecondHand", (0, .100, 0), root)
    second_mesh = box("SecondHandBlade", (0, 0, .072), (.009, .006, .160), m["red"], second_hand, .001)
    second_mesh["merge_name"] = "SecondHandMesh"
    second_tail = box("SecondHandTail", (0, 0, -.026), (.009, .006, .040), m["red"], second_hand, .001)
    second_tail["merge_name"] = "SecondHandMesh"
    cylinder("Hub", (0, .090, 0), .019, .014, m["yellow"], root, axis="Y", sides=10)


def _pendant_lamp(root, m):
    # Turned ceiling canopy rosette + strain-relief collar
    cylinder("CeilingRosette", (0, 0, -.016), .072, .032, m["dark"], root, upper=.055, sides=18)
    cylinder("StrainRelief", (0, 0, -.044), .018, .028, m["brass"], root, upper=.026, sides=12)
    tube("DropCable", [(0, 0, -.052), (0, 0, -1.01)], .008, m["rubber"], root, sides=8)
    # Stepped ventilated industrial socket neck
    cylinder("CordGrip", (0, 0, -1.03), .022, .042, m["brass"], root, upper=.014, sides=14)
    cylinder("SocketUpper", (0, 0, -1.085), .054, .078, m["dark"], root, upper=.046, sides=20)
    for i in range(6):
        ang = i * math.tau / 6
        box("VentFin", (math.cos(ang) * .053, math.sin(ang) * .053, -1.085),
            (.012, .016, .045), m["brass"], root, .001, rotation=(0, 0, ang))
    cylinder("ShadeCollar", (0, 0, -1.142), .078, .042, m["steel_dark"], root, upper=.056, sides=24)
    # Vintage stepped industrial enamel dome shade + bright cream inner reflector
    cylinder("ShadeUpper", (0, 0, -1.215), .215, .105, m["steel_dark"], root, upper=.078, sides=24)
    cylinder("ShadeFlare", (0, 0, -1.315), .305, .105, m["steel_dark"], root, upper=.215, sides=24)
    cylinder("ShadeRolledRim", (0, 0, -1.372), .312, .022, m["dark"], root, upper=.305, sides=24)
    cylinder("InnerReflector", (0, 0, -1.320), .292, .095, m["enamel_inner"], root, upper=.205, sides=24)
    # Brass lamp holder + rounded pear-shaped Edison bulb + protective wire guard
    cylinder("LampHolder", (0, 0, -1.335), .028, .052, m["brass"], root, sides=14)
    cylinder("BulbNeck", (0, 0, -1.378), .030, .036, m["bulb"], root, upper=.022, sides=16)
    sphere("BulbGlobe", (0, 0, -1.425), (.088, .088, .096), m["bulb"], root, segments=16, belts=10)
    # 4-rib wire bulb cage
    for i in range(4):
        ang = i * math.tau / 4
        ca, sa = math.cos(ang), math.sin(ang)
        tube("CageRib", [
            (ca * .085, sa * .085, -1.355),
            (ca * .092, sa * .092, -1.430),
            (ca * .060, sa * .060, -1.488),
            (0.0, 0.0, -1.502),
        ], .0038, m["dark"], root, sides=5)
    ring_pts = [(math.cos(i * math.tau / 16) * .090, math.sin(i * math.tau / 16) * .090, -1.425) for i in range(16)]
    tube("CageBand", ring_pts, .0038, m["dark"], root, sides=5, closed=True)


def _shelving_rack(root, m):
    for x in (-1.06, 1.06):
        for y in (-.255, .255):
            box("Post", (x, y, 1.10), (.055, .055, 2.20), m["steel_dark"], root, .004)
            box("FootPlate", (x, y, .015), (.16, .12, .03), m["dark"], root, .004)
    for z in (.22, .80, 1.38, 1.96):
        box("ShelfPanel", (0, 0, z), (2.12, .56, .032), m["steel"], root, .004)
        box("ShelfLip", (0, .288, z + .015), (2.12, .022, .058), m["steel_dark"], root, .003)
        for side in (-1, 1):
            box("ShelfBeam", (side * 1.03, 0, z - .043), (.056, .55, .068), m["steel_dark"], root, .003)
    tube("BackBraceA", [(-1.06, -.262, .30), (1.06, -.262, 1.90)], .012, m["steel_dark"], root, sides=4)
    tube("BackBraceB", [(1.06, -.262, .30), (-1.06, -.262, 1.90)], .012, m["steel_dark"], root, sides=4)
    box("TopCap", (0, .255, 2.205), (2.12, .03, .03), m["steel_dark"], root, .002)


def _cardboard_box(root, m):
    box("BoxBody", (0, 0, .17), (.52, .40, .34), m["cardboard"], root, .007)
    # Continuous packing tape across top and folded down both front & back ends
    box("TapeTop", (0, 0, .343), (.074, .406, .005), m["tape"], root, .001)
    for sy in (-.202, .202):
        box("TapeFold", (0, sy, .295), (.074, .005, .096), m["tape"], root, .001)
    # Top flap seam + subtle cross seam
    box("FlapSeam", (0, 0, .341), (.522, .005, .004), m["cardboard_dark"], root, 0)
    # Recessed side hand-hold slots (flush dark cutouts)
    for sx in (-.260, .260):
        box("HandSlot", (sx, 0, .245), (.003, .105, .032), m["cardboard_dark"], root, 0)
    # Shipping label with header + barcode stripes + red Fragile stamp
    box("Label", (.13, .203, .225), (.15, .004, .105), m["paper"], root, .001)
    box("LabelHead", (.13, .206, .258), (.13, .002, .016), m["dark"], root, 0)
    for bx in (.08, .10, .115, .135, .155, .175):
        box("Barcode", (bx, .206, .205), (.008, .002, .032), m["dark"], root, 0)
    box("FragileStamp", (-.15, .203, .255), (.085, .004, .038), m["red"], root, .001)
    box("SideMark", (-.261, .09, .15), (.004, .10, .055), m["cardboard_dark"], root, 0)


def _cardboard_box_open(root, m):
    # Real hollow 4-wall corrugated box + floor
    wall_t = .018
    box("BoxFloor", (0, 0, .013), (.484, .364, .022), m["cardboard_dark"], root, .003)
    box("WallFront", (0, .191, .17), (.52, wall_t, .34), m["cardboard"], root, .004)
    box("WallBack", (0, -.191, .17), (.52, wall_t, .34), m["cardboard"], root, .004)
    box("WallLeft", (-.251, 0, .17), (wall_t, .364, .34), m["cardboard"], root, .004)
    box("WallRight", (.251, 0, .17), (wall_t, .364, .34), m["cardboard"], root, .004)
    # Side hand-holds (flush dark cutouts)
    for sx in (-.260, .260):
        box("HandSlot", (sx, 0, .24), (.003, .10, .030), m["cardboard_dark"], root, 0)
    # Hinged open flaps pivoted cleanly from the top box rim (z = 0.34)
    z_hinge = .338
    half_fb = .085
    half_lr = .080
    a_front = math.radians(38)
    a_back = math.radians(46)
    a_left = math.radians(34)
    a_right = math.radians(42)
    box("FrontFlap", (0, .193 + half_fb * math.sin(a_front), z_hinge + half_fb * math.cos(a_front)),
        (.514, .012, half_fb * 2), m["cardboard"], root, .002, rotation=(-a_front, 0, 0))
    box("BackFlap", (0, -.193 - half_fb * math.sin(a_back), z_hinge + half_fb * math.cos(a_back)),
        (.514, .012, half_fb * 2), m["cardboard"], root, .002, rotation=(a_back, 0, 0))
    box("LeftFlap", (-.253 - half_lr * math.sin(a_left), 0, z_hinge + half_lr * math.cos(a_left)),
        (.012, .362, half_lr * 2), m["cardboard"], root, .002, rotation=(0, -a_left, 0))
    box("RightFlap", (.253 + half_lr * math.sin(a_right), 0, z_hinge + half_lr * math.cos(a_right)),
        (.012, .362, half_lr * 2), m["cardboard"], root, .002, rotation=(0, a_right, 0))
    # Torn packing tape glued flush to the outer face of FrontFlap
    tape_d = .115
    tape_off = .008
    box("TornTape", (
        .05,
        .193 + tape_d * math.sin(a_front) + tape_off * math.cos(a_front),
        z_hinge + tape_d * math.cos(a_front) - tape_off * math.sin(a_front),
    ), (.068, .004, .095), m["tape"], root, .001, rotation=(-a_front, 0, 0))
    # Contents inside: stacked archive folders + angled parcel + folded paper sheets (no egg sphere!)
    box("InnerParcel", (-.10, -.03, .13), (.22, .24, .20), m["cardboard_dark"], root, .004,
        rotation=(0, 0, math.radians(7)))
    box("InnerFolderA", (.11, .02, .16), (.16, .24, .032), m["cream"], root, .002,
        rotation=(math.radians(8), math.radians(-12), math.radians(-14)))
    box("InnerFolderB", (.10, -.01, .21), (.15, .23, .028), m["sticky"], root, .002,
        rotation=(math.radians(-6), math.radians(-16), math.radians(6)))
    box("PaperSheetA", (-.02, .05, .265), (.20, .15, .008), m["paper"], root, .001,
        rotation=(math.radians(18), math.radians(12), math.radians(-22)))
    box("PaperSheetB", (.06, -.04, .285), (.17, .14, .008), m["paper"], root, .001,
        rotation=(math.radians(-14), math.radians(-20), math.radians(16)))
    box("Label", (.14, .203, .21), (.13, .004, .09), m["paper"], root, .001)
    box("LabelBar", (.14, .206, .232), (.10, .002, .014), m["dark"], root, 0)


def _wooden_pallet(root, m):
    for x in (-.52, 0, .52):
        box("Stringer", (x, 0, .06), (.10, .80, .10), m["wood_dark"], root, .004)
    for y in (-.34, 0, .34):
        box("BottomBoard", (0, y, .011), (1.20, .13, .022), m["wood_dark"], root, .003)
    for y in (-.32, -.11, .11, .32):
        box("DeckBoard", (0, y, .121), (1.20, .145, .024), m["wood"], root, .003)
    for x in (-.52, .52):
        for y in (-.34, .34):
            cylinder("Nail", (x, y, .135), .007, .008, m["steel_dark"], root, sides=6)


def _steel_drum(root, m):
    # Two-tone painted 55-gallon industrial steel barrel (slate-teal + weathered cream belly band)
    cylinder("BodyLower", (0, 0, .15), .285, .30, m["drum"], root, sides=28)
    cylinder("BodyBand", (0, 0, .43), .287, .26, m["drum_band"], root, sides=28)
    cylinder("BodyUpper", (0, 0, .71), .285, .30, m["drum"], root, sides=28)
    # Bold swedged rolling hoops + rolled top/bottom chime rims
    for z in (.28, .58):
        cylinder("HoopCore", (0, 0, z), .302, .036, m["drum_dark"], root, sides=28)
        cylinder("HoopTop", (0, 0, z + .024), .302, .014, m["drum_dark"], root, upper=.286, sides=28)
        cylinder("HoopBot", (0, 0, z - .024), .286, .014, m["drum_dark"], root, upper=.302, sides=28)
    cylinder("BottomChime", (0, 0, .022), .298, .044, m["drum_dark"], root, sides=28)
    # Recessed top head with chime rim + 2" and 3/4" brass bung plugs
    cylinder("TopChime", (0, 0, .868), .298, .042, m["drum_dark"], root, sides=28)
    cylinder("RecessedHead", (0, 0, .852), .278, .016, m["drum"], root, sides=28)
    cylinder("MainBung", (-.135, .04, .868), .032, .020, m["brass"], root, sides=12)
    box("MainBungSlot", (-.135, .04, .879), (.044, .010, .006), m["dark"], root, .001)
    cylinder("VentBung", (.145, -.05, .868), .020, .018, m["brass"], root, sides=10)
    # Hazard diamond & stencil bars on front belly band
    box("HazardDiamond", (0, -.289, .43), (.11, .008, .11), m["yellow"], root, .002,
        rotation=(0, math.radians(45), 0))
    box("HazardInner", (0, -.294, .43), (.082, .004, .082), m["red_gloss"], root, .001,
        rotation=(0, math.radians(45), 0))
    for sx in (-.13, .13):
        box("StencilBar", (sx, -.289, .46), (.055, .004, .014), m["dark"], root, 0)
        box("StencilBarLow", (sx, -.289, .40), (.045, .004, .010), m["dark"], root, 0)


def _traffic_cone(root, m):
    box("Base", (0, 0, .012), (.36, .36, .024), m["rubber"], root, .006)
    box("BaseStep", (0, 0, .026), (.31, .31, .014), m["rubber"], root, .004)
    _smooth_obj(cylinder("ConeLower", (0, 0, .145), .145, .24, m["cone_pvc"], root, upper=.094, sides=28))
    _smooth_obj(cylinder("Band", (0, 0, .302), .095, .078, m["reflective"], root, upper=.077, sides=28))
    _smooth_obj(cylinder("ConeUpper", (0, 0, .438), .076, .195, m["cone_pvc"], root, upper=.024, sides=28))
    _smooth_obj(cylinder("Tip", (0, 0, .544), .024, .02, m["cone_pvc"], root, upper=.020, sides=24))


def _trash_bin(root, m):
    """Galvanized steel garbage can with stamped arched vertical flutes, D-ring drop handles, and low ribbed lid."""
    import bmesh
    import bpy
    from mathutils import Vector

    galv = m["bin_galv"]
    bin_grp = empty("GalvanizedBin", (0.0, 0.0, 0.0), root)

    # Unified continuous tapered galvanized body wall (z=0.002..0.564) with 24 stamped C1-smooth arched flutes
    n_flutes = 24
    u_samples = (-0.500, -0.390, -0.300, -0.215, -0.108, 0.000, 0.108, 0.215, 0.300, 0.390)
    n_u = len(u_samples)
    total_ang = n_flutes * n_u

    # Ring specs: (z, r_offset_ring, flute_on)
    # Tapered wall radius from bottom r=0.214 up to top rolled rim r=0.256
    z_rings = [
        (0.002,  0.000, False),  # Bottom fold inside
        (0.007,  0.005, False),  # Rolled bottom bead outer lower
        (0.013,  0.005, False),  # Rolled bottom bead outer upper
        (0.017,  0.000, False),  # Lower foot collar start
        (0.042,  0.000, False),  # Foot collar top
        (0.047,  0.005, False),  # Lower pressed swage bead
        (0.053,  0.000, False),
        (0.062,  0.000, True),   # Flute bottom arch base
        (0.067,  0.000, True),
        (0.074,  0.000, True),
        (0.082,  0.000, True),
        (0.090,  0.000, True),   # Straight fluted wall start
        (0.165,  0.000, True),
        (0.255,  0.000, True),
        (0.345,  0.000, True),
        (0.418,  0.000, True),   # Flute top arch start
        (0.426,  0.000, True),
        (0.434,  0.000, True),
        (0.441,  0.000, True),
        (0.447,  0.000, True),   # Flute top arch peak
        (0.455,  0.000, False),
        (0.461,  0.004, False),  # Pressed upper shoulder swage bead
        (0.467,  0.000, False),  # Upper smooth collar band (handle mount zone)
        (0.514,  0.000, False),
        (0.548,  0.003, False),  # Under-rim bead
        (0.556,  0.006, False),  # Top rolled mouth lip
        (0.564,  0.003, False),
        (0.562, -0.005, False),  # Inner mouth lip curl
        (0.530, -0.006, False),
    ]

    def _base_r(z):
        t = max(0.0, min(1.0, (z - 0.017) / (0.556 - 0.017)))
        return 0.214 + (0.256 - 0.214) * t

    def _flute_bulge(u, z):
        w_u = 0.300
        if abs(u) >= w_u:
            return 0.0
        if 0.090 <= z <= 0.418:
            v_end = 0.0
        elif 0.062 < z < 0.090:
            v_end = (0.090 - z) / (0.090 - 0.062)
        elif 0.418 < z < 0.447:
            v_end = (z - 0.418) / (0.447 - 0.418)
        else:
            return 0.0
        r_arch = math.sqrt((u / w_u) ** 2 + v_end ** 2)
        if r_arch >= 1.0:
            return 0.0
        return 0.0105 * 0.5 * (1.0 + math.cos(math.pi * r_arch))

    bm = bmesh.new()
    v_bot_center = bm.verts.new((0.0, 0.0, 0.002))
    ring_verts = []
    for z, r_ring_off, flute_on in z_rings:
        r0 = _base_r(z) + r_ring_off
        row = []
        for f_idx in range(n_flutes):
            for u in u_samples:
                ang = (f_idx + 0.5 + u) * (math.tau / n_flutes)
                bulge = _flute_bulge(u, z) if flute_on else 0.0
                r = r0 + bulge
                row.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        ring_verts.append(row)

    # Bottom closing disc
    bot_ring = ring_verts[0]
    for i in range(total_ang):
        j = (i + 1) % total_ang
        bm.faces.new((v_bot_center, bot_ring[j], bot_ring[i])).smooth = False

    # Outer & rim wall quads
    for r_idx in range(len(ring_verts) - 1):
        r0 = ring_verts[r_idx]
        r1 = ring_verts[r_idx + 1]
        for i in range(total_ang):
            j = (i + 1) % total_ang
            f = bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
            f.smooth = True

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    body_mesh = bpy.data.meshes.new("TrashBinBody")
    bm.to_mesh(body_mesh)
    bm.free()
    body_mesh.materials.append(galv)
    body_obj = bpy.data.objects.new("TrashBinBody", body_mesh)
    bpy.context.collection.objects.link(body_obj)
    body_obj.parent = bin_grp
    mod_split = body_obj.modifiers.new("EdgeSplit", "EDGE_SPLIT")
    mod_split.use_edge_angle = True
    mod_split.split_angle = math.radians(58.0)

    # Side riveted clip ears + hanging trapezoidal wire D-ring bail handles
    wall_tilt = math.atan2(0.256 - 0.214, 0.556 - 0.017)
    for sx in (-1.0, 1.0):
        # Riveted mounting bracket plate hugging smooth upper band at z=0.506
        r_clip = _base_r(0.506)
        rounded_box(
            "SideHandleClip",
            (sx * (r_clip + 0.002), 0.0, 0.506),
            (0.005, 0.048, 0.030),
            galv,
            bin_grp,
            bevel=0.0012,
            segments=2,
            rotation=(0.0, sx * wall_tilt, 0.0),
        )
        # Rolled horizontal knuckle strap holding upper bar of wire bail
        rounded_box(
            "SideHandleKnuckle",
            (sx * (r_clip + 0.007), 0.0, 0.514),
            (0.011, 0.038, 0.012),
            galv,
            bin_grp,
            bevel=0.0025,
            segments=2,
            rotation=(0.0, sx * wall_tilt, 0.0),
        )
        for sy in (-0.015, 0.015):
            cylinder(
                "HandleClipRivet",
                (sx * (r_clip + 0.0055), sy, 0.499),
                0.0032,
                0.004,
                m["steel"],
                bin_grp,
                axis="X",
                sides=10,
            )

        # Hanging wire D-ring bail angled naturally downward (~14 deg from wall)
        bail_pts = [
            (sx * 0.257, -0.025, 0.514),
            (sx * 0.262, -0.029, 0.510),
            (sx * 0.270, -0.034, 0.486),
            (sx * 0.278, -0.031, 0.448),
            (sx * 0.281, -0.023, 0.431),
            (sx * 0.281,  0.000, 0.429),
            (sx * 0.281,  0.023, 0.431),
            (sx * 0.278,  0.031, 0.448),
            (sx * 0.270,  0.034, 0.486),
            (sx * 0.262,  0.029, 0.510),
            (sx * 0.257,  0.025, 0.514),
        ]
        sweep_tube("SideBailRing", bail_pts, 0.0046, galv, bin_grp, sides=10, closed=True, smooth=True, split_angle=50.0)

    # Low-profile stamped galvanized lid with rolled skirt bead and two crisp concentric ribs
    lid_profile = [
        (0.257, 0.546),
        (0.266, 0.544),  # Rolled lower hem curl
        (0.271, 0.548),
        (0.269, 0.574),  # Lid outer vertical skirt
        (0.264, 0.583),  # Rolled lid outer shoulder rim
        (0.252, 0.586),
        (0.222, 0.594),
        (0.214, 0.595),
        (0.207, 0.604),  # Outer concentric stamped rib (bold ring catchlight)
        (0.197, 0.604),
        (0.189, 0.598),
        (0.162, 0.606),
        (0.155, 0.615),  # Inner concentric stamped rib
        (0.145, 0.615),
        (0.137, 0.611),
        (0.106, 0.619),
        (0.095, 0.628),  # Central crown platform
        (0.086, 0.630),
        (0.044, 0.632),
        (0.0005, 0.633),
    ]
    lathe("BinLid", lid_profile, galv, bin_grp, segments=48, split_angle=44.0, cap_bottom=False, cap_top=False)

    # Stamped flat steel top handle strap (beveled rectangular cross-section lofted along bent arch)
    strap_path = [
        (-0.082, 0.631),
        (-0.068, 0.631),
        (-0.056, 0.633),
        (-0.050, 0.648),
        (-0.044, 0.669),
        (-0.036, 0.674),
        ( 0.000, 0.675),
        ( 0.036, 0.674),
        ( 0.044, 0.669),
        ( 0.050, 0.648),
        ( 0.056, 0.633),
        ( 0.068, 0.631),
        ( 0.082, 0.631),
    ]
    half_w = 0.0115
    half_t = 0.0022
    cham = 0.0008
    sections = []
    for idx, (px, pz) in enumerate(strap_path):
        p_prev = strap_path[max(0, idx - 1)]
        p_next = strap_path[min(len(strap_path) - 1, idx + 1)]
        tx, tz = p_next[0] - p_prev[0], p_next[1] - p_prev[1]
        tlen = max(1e-6, math.hypot(tx, tz))
        nx, nz = -tz / tlen, tx / tlen  # normal vector in XZ plane
        cross_2d = [
            (-half_w + cham, -half_t),
            ( half_w - cham, -half_t),
            ( half_w,        -half_t + cham),
            ( half_w,         half_t - cham),
            ( half_w - cham,  half_t),
            (-half_w + cham,  half_t),
            (-half_w,         half_t - cham),
            (-half_w,        -half_t + cham),
        ]
        sections.append([(px + nx * ot, oy, pz + nz * ot) for oy, ot in cross_2d])
    loft("LidStrapHandle", sections, galv, bin_grp, cap_start=True, cap_end=True, split_angle=40.0)
    for rx in (-0.071, 0.071):
        cylinder("LidHandleRivet", (rx, 0.0, 0.633), 0.0042, 0.004, m["steel"], bin_grp, sides=10)


def _canvas_sack(root, m):
    sphere("SackBody", (0, 0, .30), (.58, .46, .60), m["sack"], root, segments=12, belts=6)
    sphere("SackLump", (-.16, .08, .42), (.26, .22, .24), m["sack"], root, segments=10, belts=5)
    cylinder("Neck", (0, .01, .60), .105, .10, m["sack"], root, sides=10, upper=.075)
    cylinder("Tie", (0, .01, .588), .112, .034, m["rope"], root, sides=10)
    cylinder("TopKnot", (0, .01, .662), .055, .06, m["sack"], root, sides=8, upper=.02)
    tube("TagCord", [(.06, .09, .588), (.092, .128, .565)], .004, m["rope"], root, sides=5)
    box("Tag", (.092, .128, .535), (.07, .006, .10), m["paper"], root, .001, rotation=(0, .25, 0))


def _fire_hose_reel(root, m):
    # Heavy wall mount bracket with bolts + vertical red water riser pipe + brass shutoff valve
    box("BracketPlate", (0, .016, 0), (.40, .030, .48), m["steel_dark"], root, .005)
    for sx in (-.16, .16):
        for sz in (-.20, .20):
            cylinder("MountBolt", (sx, .034, sz), .010, .010, m["chrome"], root, axis="Y", sides=8)
    box("SwingArmUpper", (0, .095, .06), (.07, .15, .04), m["dark"], root, .004)
    box("SwingArmLower", (0, .095, -.06), (.07, .15, .04), m["dark"], root, .004)
    # Water supply inlet pipe + brass gate valve wheel on the left
    tube("WaterPipe", [(-.25, .055, -.38), (-.25, .055, 0.0), (-.04, .10, 0.0)], .018, m["red_gloss"], root, sides=10)
    cylinder("ValveBody", (-.25, .065, -.16), .028, .055, m["brass"], root, sides=12)
    cylinder("ValveStem", (-.25, .105, -.16), .010, .045, m["brass"], root, axis="Y", sides=8)
    wheel_pts = [(-.25 + math.cos(i * math.tau / 12) * .055, .130, -.16 + math.sin(i * math.tau / 12) * .055) for i in range(12)]
    tube("ValveWheel", wheel_pts, .008, m["red_gloss"], root, sides=6, closed=True)
    # Open-spoked industrial red reel flanges so coiled rubber hose is clearly visible
    for y_flange in (.135, .305):
        rim_pts = [(math.cos(i * math.tau / 24) * .255, y_flange, math.sin(i * math.tau / 24) * .255) for i in range(24)]
        tube("ReelOuterRim", rim_pts, .018, m["red_gloss"], root, sides=8, closed=True)
        mid_pts = [(math.cos(i * math.tau / 18) * .135, y_flange, math.sin(i * math.tau / 18) * .135) for i in range(18)]
        tube("ReelInnerRing", mid_pts, .011, m["red_gloss"], root, sides=6, closed=True)
        for i in range(6):
            ang = i * math.tau / 6
            box("ReelSpoke", (math.cos(ang) * .14, y_flange, math.sin(ang) * .14),
                (.22, .016, .028), m["red_gloss"], root, .003, rotation=(0, -ang, 0))
    # Coiled ribbed rubber hose wrapped tightly between the two flanges
    cylinder("DrumCore", (0, .220, 0), .120, .165, m["dark"], root, axis="Y", sides=18)
    for layer_r in (.150, .185, .218):
        for y_turn in (.162, .196, .230, .264):
            coil_pts = [(math.cos(i * math.tau / 22) * layer_r, y_turn, math.sin(i * math.tau / 22) * layer_r) for i in range(22)]
            tube("HoseCoil", coil_pts, .017, m["rubber"], root, sides=6, closed=True)
    # Brass central rotary union hub + fold-out crank handle
    cylinder("RotaryHub", (0, .325, 0), .052, .042, m["brass"], root, axis="Y", sides=14)
    cylinder("HubCap", (0, .352, 0), .028, .018, m["chrome"], root, axis="Y", sides=12)
    box("CrankArm", (.08, .335, 0), (.16, .014, .024), m["dark"], root, .003)
    cylinder("CrankGrip", (.155, .375, 0), .014, .072, m["rubber"], root, axis="Y", sides=10)
    # Outlet hose hanging naturally downward into a side holster + brass jet nozzle
    tube("OutletHose", [(.19, .26, -.10), (.26, .24, -.24), (.28, .17, -.34), (.27, .09, -.26)],
         .018, m["rubber"], root, sides=8)
    box("NozzleClip", (.27, .055, -.22), (.055, .075, .045), m["steel_dark"], root, .003)
    cylinder("BrassCoupling", (.27, .09, -.21), .024, .036, m["brass"], root, sides=12)
    cylinder("BrassNozzle", (.27, .09, -.13), .022, .125, m["brass"], root, upper=.011, sides=14)
    # Top safety placard
    box("SignPlate", (0, .022, .31), (.24, .010, .085), m["red_gloss"], root, .002)
    box("SignText", (0, .029, .31), (.18, .004, .034), m["cream"], root, 0)


def _wall_speaker(root, m):
    box("MountPlate", (0, .012, 0), (.20, .024, .24), m["steel_dark"], root, .003)
    box("Bracket", (0, .045, 0), (.07, .06, .07), m["steel_dark"], root, .003)
    box("Body", (0, .115, 0), (.34, .14, .23), m["machine"], root, .010)
    box("Grille", (0, .190, 0), (.30, .012, .19), m["dark"], root, .003)
    for i in range(3):
        box("GrilleBar", (0, .198, -.06 + i * .06), (.30, .006, .012), m["steel_dark"], root, .001)
    cylinder("Driver", (0, .03, 0), .085, .05, m["steel_dark"], root, axis="Y", sides=10)
    box("Label", (-.10, .201, .075), (.06, .004, .05), m["yellow"], root, .001)


def _security_camera(root, m):
    box("MountPlate", (0, -.035, 0), (.135, .105, .165), m["steel_dark"], root, .004)
    for bx in (-.046, .046):
        for bz in (-.062, .062):
            cylinder("MountBolt", (bx, .022, bz), .006, .008, m["steel"], root, axis="Y", sides=6)
    _smooth_obj(tube("Arm", [(0, .015, -.01), (0, .155, .055)], .019, m["steel_dark"], root, sides=12))
    box("ArmYoke", (0, .165, .062), (.065, .045, .048), m["dark"], root, .004)
    _smooth_obj(tube("CoaxLoop", [(0, .02, -.045), (.038, .085, -.068), (.035, .145, -.015), (0, .145, .035)],
                     .0065, m["dark"], root, sides=8))
    camera = empty("Camera", (0, .205, .065), root)
    camera.rotation_euler.x = math.radians(-22)
    box("Housing", (0, 0, 0), (.13, .235, .115), m["camera_body"], camera, .010)
    box("Visor", (0, .030, .058), (.145, .265, .024), m["camera_body"], camera, .004)
    box("FrontFace", (0, .120, -.002), (.11, .014, .095), m["dark"], camera, .003)
    _smooth_obj(cylinder("LensBarrel", (0, .135, -.004), .036, .032, m["dark"], camera, axis="Y", sides=20))
    _smooth_obj(cylinder("LensGlass", (0, .152, -.004), .024, .008, m["screen"], camera, axis="Y", sides=18))
    box("StatusLED", (-.040, .128, .036), (.014, .005, .008), m["red_lit"], camera, .001)


BUILDERS = {
    "workbench": _workbench, "floor_scale": _floor_scale, "baggage_cart": _baggage_cart,
    "conveyor_straight": _conveyor_straight, "baggage_scanner": _baggage_scanner,
    "conveyor_diverter": _conveyor_diverter, "sorting_robot": _sorting_robot, "intake_tray": _intake_tray,
    "claims_board": _claims_board, "hangar_floor": _hangar_floor, "hangar_wall": _hangar_wall,
    "hangar_frame": _hangar_frame, "hangar_roof": _hangar_roof, "hangar_window": _hangar_window,
    "hangar_gable": _hangar_gable, "hangar_door": _hangar_door,
    "pegboard": _pegboard, "toolbox": _toolbox, "notice_board": _notice_board,
    "terminal_pc": _terminal_pc,
    "ceiling_duct": _ceiling_duct, "wall_conduit": _wall_conduit,
    "electrical_panel": _electrical_panel, "fire_extinguisher": _fire_extinguisher,
    "wall_clock": _wall_clock, "pendant_lamp": _pendant_lamp, "ceiling_bay_lamp": _ceiling_bay_lamp,
    "shelving_rack": _shelving_rack, "cardboard_box": _cardboard_box,
    "cardboard_box_open": _cardboard_box_open, "wooden_pallet": _wooden_pallet,
    "steel_drum": _steel_drum, "traffic_cone": _traffic_cone,
    "trash_bin": _trash_bin, "canvas_sack": _canvas_sack,
    "fire_hose_reel": _fire_hose_reel, "wall_speaker": _wall_speaker,
    "security_camera": _security_camera,
}


def build_warehouse_model(root, kind):
    materials = {
        "dark": material("Graphite frame", "2B2A26"), "rubber": material("Textured rubber", "3A3833", .88),
        "steel": material("Galvanized steel", "9C9A90", .45, .40),
        "steel_dark": material("Powder-coated steel", "565B52", .60, .26),
        "blue": material("Teal accent", "4E7D8C"), "blue_light": material("Worn leather mat", "6B4F35", .88),
        "green": material("Intake green", "5A6B54"), "green_lit": material("Ready light", "79C69B", emission=.32),
        "red_lit": material("Fault light", "E06A4A", emission=.8),
        "cream": material("Warm labels", "EEE1C3"), "yellow": material("Safety yellow", "E0A83C"),
        "concrete": material("Concrete", "8D8579", .91), "wall": material("Metal cladding", "716C5F", .74, .16),
        "roof": material("Rusted roof steel", "6B6053", .76, .18),
        "cork": material("Cork", "A3825F", .89), "screen": material("Screen glass", "365C6B", .25, .2),
        "lamp": material("Diffuser", "FFFCE6", .42, emission=3.2),
        "window_steel": material("Window steel", "464B4E", .55, .35),
        "wood": material("Worn wood top", "9C7A50", .78), "wood_dark": material("Stained wood", "6E5138", .80),
        "machine": material("Machine cream", "C7C0AE", .55, .10),
        "red": material("Toolbox red", "B03A2E", .62),
        "exterior_wall": material("Exterior wall", "DED6C6", .85, .0),
        "exterior_wall_sill": material("Exterior wall sill", "DED6C6", .85, .0),
        "stoop_concrete": material("Stoop concrete", "9B9589", .90, .0),
        "stoop_paint": material("Stoop hazard paint", "D69F34", .72, .0),
        "safety_yellow": material("Safety yellow steel", "DE9E2C", .52, .35),
        "bin_galv": material("Trash bin galvanized", "8E9296", .36, .76),
        "cone_pvc": material("Traffic cone PVC", "CC4E28", .58, .0),
        "camera_body": material("Camera housing", "D8D2C4", .52, .12),
        "red_gloss": material("Safety red enamel", "C42F25", .32, .12, coat=.35),
        "brass": material("Machined brass", "C89D46", .32, .85),
        "chrome": material("Brushed steel", "C8CDC9", .28, .88),
        "enamel_inner": material("Lamp enamel cream", "F6ECD4", .38, .04),
        "glass_lit": material("Sunlit glazing", "FFD9A0", .40, emission=.85),
        "xray": material("X-ray screen", "123C3C", .30, emission=.55),
        "xray_line": material("X-ray trace", "8FF2E0", .30, emission=1.6),
        "tablet": material("Tablet glow", "BFE3EE", .30, emission=.6),
        "paper": material("Office paper", "F2EAD6", .85),
        "sticky": material("Sticky yellow", "F2C94C", .85),
        "sticky_pink": material("Sticky pink", "E88BA0", .85),
        "sticky_blue": material("Sticky blue", "7FB6C9", .85),
        "cardboard": material("Cardboard", "B08A5E", .92),
        "cardboard_dark": material("Cardboard interior", "7A5C3C", .93),
        "tape": material("Packing tape", "C7B183", .48),
        "sack": material("Canvas sack", "6F654A", .95),
        "rope": material("Sack rope", "564B38", .90),
        "drum": material("Steel drum enamel", "4E666B", .55, .35),
        "drum_band": material("Steel drum band", "DDD2B8", .62, .12),
        "drum_dark": material("Steel drum rim", "36474A", .50, .45),
        "cone": material("Traffic cone", "C1522F", .72),
        "reflective": material("Reflective band", "E9E0C6", .35, .05, emission=.10),
        "bin": material("Bin enamel", "62726F", .50, .35),
        "liner": material("Trash liner", "2A2B28", .88),
        "clock_face": material("Clock face", "EFE8D5", .55),
        "clock_rim": material("Clock rim", "2E2F2A", .45, .30),
        "panel": material("Panel enamel", "8D938B", .50, .20),
        "bulb": material("Warm bulb", "FFE3A8", .35, 0, emission=1.2),
        "door_paint": material("Door paint", "5B6D61", .55, .10),
        "door_steel": material("Door steel", "6E7570", .40, .55),
        "door_glass": material("Door glass", "A9C4B8", .10, .05),
        "exit_sign": material("Exit sign", "1E5A32", .50, 0, emission=.8),
        "exit_letters": material("Exit letters", "F4FFF6", .40, 0, emission=1.8),
        "door_lamp": material("Door lamp", "FFE0A8", .35, 0, emission=1.4),
    }
    BUILDERS[kind](root, materials)
