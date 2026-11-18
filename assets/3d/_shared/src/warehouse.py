"""Modular airport warehouse and baggage sorting equipment."""

import math

from modeling import box, cylinder, empty, material, panel, tube


BELT_TOP = .900
BELT_WIDTH = .760
MODULE_LENGTH = 2.0


def _table_frame(root, m, width, depth, height, finish):
    for x in (-width / 2 + .083, width / 2 - .083):
        for y in (-depth / 2 + .073, depth / 2 - .073):
            box("Upright", (x, y, height / 2), (.066, .066, height), finish, root)
            box("Foot", (x, y, .016), (.110, .098, .032), m["dark"], root, .006)
        box("SideBrace", (x, 0, .22), (.052, depth - .14, .054), finish, root)
    box("CrossBrace", (0, -depth / 2 + .073, .22), (width - .14, .055, .054), finish, root)


def _workbench(root, m):
    _table_frame(root, m, 1.80, .82, .86, m["blue"])
    box("WorkbenchApron", (0, 0, .814), (1.68, .698, .132), m["blue"], root)
    box("WorkSurface", (0, 0, .876), (1.80, .82, .064), m["dark"], root, .017)
    box("OpeningMat", (-.16, .057, .904), (1.14, .64, .015), m["blue_light"], root, .012)
    box("RearStop", (0, -.381, .943), (1.75, .038, .095), m["blue"], root)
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
        box("PortalUpright", (x, 0, .789), (.185, .65, 1.514), m["steel_dark"], root, .023)
        box("FloorFlange", (x, 0, .041), (.235, .76, .082), m["dark"], root)
        box("SafetyBar", (x, .333, 1.132), (.09, .025, .38), m["yellow"], root, .005)
        for z in (1.00, 1.09, 1.18, 1.27):
            box("PaintStripe", (x, .348, z), (.105, .008, .027), m["dark"], root, .002,
                rotation=(0, -.42, 0))
    box("TunnelHood", (0, 0, 1.604), (1.228, .71, .309), m["blue"], root, .029)
    box("TunnelCeiling", (0, 0, 1.435), (.871, .675, .062), m["dark"], root, .006)
    for side in (-1, 1):
        for i in range(7):
            x = (i - 3) * .116
            length = .228 if i in (0, 1, 5, 6) else .168
            box("CurtainStrip", (x, side * .307, 1.408 - length / 2), (.110, .021, length),
                m["rubber"], root, .004)
    box("ControlHousing", (-.335, .362, 1.595), (.315, .063, .148), m["dark"], root, .011)
    box("ScreenBlank", (-.351, .399, 1.603), (.217, .015, .098), m["screen"], root, .005)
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
        for row in range(3):
            box("PrintedLine", (-.019 * row, .004, -.067 - row * .031),
                (.206 - row * .038, .003, .008), m["steel_dark"], card, .001)
        cylinder("Pin", (0, .009, .173), .011, .022, m["yellow"], card, axis="Y")


def _hangar_floor(root, m):
    box("ConcreteSlab", (0, 0, -.089), (4.0, 4.0, .174), m["concrete"], root, .007)
    for x in (-1.995, 1.995):
        box("ExpansionJoint", (x, 0, -.003), (.009, 4.0, .005), m["steel_dark"], root, 0)
    for x in (-1.65, 1.65):
        box("LaneMark", (x, 0, .0005), (.056, 4.0, .004), m["yellow"], root, 0)
    for y in (-1.83, 1.83):
        box("PaintDash", (0, y, .0005), (.16, .164, .004), m["cream"], root, 0)


def _hangar_wall(root, m):
    box("ConcreteKickwall", (0, 0, .52), (4.0, .22, 1.04), m["concrete"], root, .012)
    box("WallCladding", (0, 0, 2.59), (4.0, .129, 3.13), m["wall"], root, .010)
    for i in range(20):
        x = -1.9 + .20 * i
        box("Corrugation", (x, .072, 2.59), (.067, .042, 3.13), m["wall"], root, .008)
    for z in (1.01, 2.09, 4.13):
        box("HorizontalRail", (0, .129, z), (4.0, .071, .088), m["steel_dark"], root, .004)
    for x in (-1.943, 1.943):
        box("WallPost", (x, .112, 2.08), (.114, .154, 4.16), m["steel_dark"], root, .009)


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
    for x in (-2.0, 2.0):
        box("Luminaire", (x, 0, 4.420), (.757, .215, .090), m["dark"], root)
        box("Diffuser", (x, 0, 4.371), (.666, .145, .019), m["lamp"], root, .004)


def _hangar_roof(root, m):
    pitch = math.atan2(.92, 3.88)
    for side in (-1, 1):
        roof = empty("Slope", (side * 2.02, 0, 4.665), root)
        roof.rotation_euler.y = side * pitch
        box("Cladding", (0, 0, 0), (4.17, 4.0, .139), m["wall"], roof, .008)
        for i in range(16):
            x = (-1.935 + i * .258)
            box("RoofRib", (x, 0, .087), (.078, 4.0, .068), m["wall"], roof, .006)
    box("RoofCap", (0, 0, 5.17), (.40, 4.0, .100), m["steel_dark"], root)


BUILDERS = {
    "workbench": _workbench, "floor_scale": _floor_scale, "baggage_cart": _baggage_cart,
    "conveyor_straight": _conveyor_straight, "baggage_scanner": _baggage_scanner,
    "conveyor_diverter": _conveyor_diverter, "sorting_robot": _sorting_robot, "intake_tray": _intake_tray,
    "claims_board": _claims_board, "hangar_floor": _hangar_floor, "hangar_wall": _hangar_wall,
    "hangar_frame": _hangar_frame, "hangar_roof": _hangar_roof,
}


def build_warehouse_model(root, kind):
    materials = {
        "dark": material("Graphite frame", "25343D"), "rubber": material("Textured rubber", "353D43", .88),
        "steel": material("Galvanized steel", "8597A2", .45, .40),
        "steel_dark": material("Powder-coated steel", "4B616C", .60, .26),
        "blue": material("Workbench blue", "467B94"), "blue_light": material("Blue rubber mat", "6AA0B4", .88),
        "green": material("Intake green", "4E7F69"), "green_lit": material("Ready light", "79C69B", emission=.32),
        "cream": material("Warm labels", "EEE1C3"), "yellow": material("Safety yellow", "EAC45F"),
        "concrete": material("Concrete", "78888F", .91), "wall": material("Metal cladding", "637780", .74, .16),
        "cork": material("Cork", "A3825F", .89), "screen": material("Screen glass", "365C6B", .25, .2),
        "lamp": material("Diffuser", "E8EEDE", .64, emission=.32),
    }
    BUILDERS[kind](root, materials)
