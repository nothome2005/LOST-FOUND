"""Small, distinct silhouettes for the belongings found inside the baggage."""

import math

from modeling import box, cylinder, empty, material, outline, panel, rings, sphere, tube


def _toy_duck(root, m):
    sphere("Body", (0, 0, .030), (.092, .125, .060), m["yellow"], root)
    sphere("Head", (0, -.037, .061), (.059, .058, .060), m["yellow"], root)
    sphere("Bill", (0, -.070, .056), (.043, .033, .018), m["orange"], root)
    for side in (-1, 1):
        sphere("Eye", (.027 * side, -.046, .069), (.007, .008, .008), m["dark"], root)
        wing = sphere("Wing", (.036 * side, .012, .034), (.027, .063, .028), m["gold"], root)
        wing.rotation_euler.x = .16
    sphere("Tail", (0, .050, .043), (.055, .052, .026), m["yellow"], root)


def _sunglasses(root, m):
    for x in (-.036, .036):
        lens_shape = outline(.059, .038, .012)
        lens = panel("TintedLens", [(u + x, v) for u, v in lens_shape], .012, .003, m["glass"], root)
        lens.rotation_euler.x = -.10
        tube("Rim", [(u + x, v, .014 - v * .10) for u, v in lens_shape], .0035,
             m["dark"], root, closed=True)
    tube("Bridge", [(-.009, .001, .014), (0, .006, .018), (.009, .001, .014)], .003, m["brass"], root)
    for side in (-1, 1):
        tube("FoldedArm", [(.067 * side, 0, .014), (.067 * side, .018, .010),
                          (.042 * side, .027, .004), (-.017 * side, .022, .003)], .003,
             m["dark"], root, sides=5)
        box("TempleRivet", (.061 * side, .004, .017), (.006, .005, .002), m["brass"], root, .001)


def _ski_gloves(root, m):
    for side in (-1, 1):
        glove = empty("Glove", (side * .052, 0, 0), root)
        glove.rotation_euler.z = side * .13
        box("Cuff", (0, -.052, .021), (.072, .044, .042), m["dark"], glove, .010)
        sphere("Palm", (0, -.011, .025), (.088, .106, .049), m["blue"], glove)
        for x, length in ((-.027, .038), (-.009, .052), (.010, .055), (.028, .047)):
            sphere("Finger", (side * x, .031, .023), (.021, length, .038), m["blue"], glove, segments=8)
            sphere("Pad", (side * x, .033 + length * .27, .032), (.018, .014, .020),
                   m["dark"], glove, segments=8)
        thumb = sphere("Thumb", (.043 * side, -.010, .024), (.029, .058, .031), m["blue"], glove)
        thumb.rotation_euler.z = -.52 * side
        box("WarningStripe", (0, -.055, .043), (.058, .011, .006), m["orange"], glove, .002)


def _terminal_souvenir(root, m):
    cylinder("Base", (0, 0, .008), .045, .016, m["dark"], root, sides=12)
    cylinder("Plinth", (0, 0, .019), .034, .006, m["brass"], root)
    cylinder("Tower", (0, 0, .051), .014, .067, m["warm"], root, sides=8, upper=.011)
    cylinder("Cabin", (0, 0, .090), .023, .016, m["glass"], root, sides=8, upper=.027)
    cylinder("Roof", (0, 0, .102), .028, .008, m["brick"], root, sides=8, upper=.022)
    cylinder("Antenna", (0, 0, .113), .002, .015, m["steel"], root, sides=8)


def _toy_train(root, m):
    box("Chassis", (0, 0, .024), (.067, .152, .018), m["dark"], root, .004)
    cylinder("Boiler", (0, -.025, .057), .025, .090, m["brick"], root, axis="Y")
    box("Cab", (0, .047, .065), (.066, .048, .063), m["green"], root, .007)
    box("Roof", (0, .047, .100), (.076, .058, .011), m["dark"], root, .004)
    cylinder("Smokestack", (0, -.048, .092), .009, .028, m["dark"], root, upper=.014)
    cylinder("BoilerFace", (0, -.072, .057), .024, .008, m["dark"], root, axis="Y")
    cylinder("Headlamp", (0, -.075, .074), .009, .010, m["brass"], root, axis="Y")
    for side in (-1, 1):
        box("CabWindow", (side * .031, .046, .077), (.007, .027, .024), m["glass"], root, .003)
        for y in (-.05, 0, .05):
            cylinder("Wheel", (side * .030, y, .017), .017, .011, m["dark"], root, axis="X")
            cylinder("Hub", (side * .035, y, .017), .009, .004, m["cream"], root, axis="X")
        box("SideRod", (side * .0365, 0, .018), (.004, .105, .006), m["steel"], root, .002)


def _moon_lamp(root, m):
    cylinder("Pedestal", (0, 0, .010), .047, .020, m["warm"], root, sides=12, upper=.043)
    cylinder("Holder", (0, 0, .025), .027, .013, m["brass"], root)
    sphere("MoonGlobe", (0, 0, .088), (.126, .126, .126), m["glow"], root, segments=16, belts=10)
    for x, z, width in ((-.027, .100, .025), (.012, .125, .016), (.028, .084, .020),
                        (-.013, .061, .013), (.003, .097, .011)):
        y = math.sqrt(.062 ** 2 - x ** 2 - (z - .088) ** 2)
        crater = sphere("Crater", (x, y, z), (width, .003, width * .71), m["shade"], root, segments=8)
        crater.rotation_euler.z = -math.atan2(x, y)
        crater.rotation_euler.x = math.atan2(z - .088, y)
    box("Switch", (0, .041, .016), (.013, .010, .007), m["dark"], root, .002)


def _compass(root, m):
    cylinder("CompassCase", (0, 0, .008), .036, .016, m["brass"], root, sides=20)
    cylinder("DialFace", (0, 0, .016), .0305, .005, m["cream"], root, sides=20)
    for i in range(12):
        angle = i * math.tau / 12
        box("Tick", (.026 * math.sin(angle), .026 * math.cos(angle), .019),
            (.0018, .006 if i % 3 == 0 else .003, .001), m["dark"], root, 0,
            rotation=(0, 0, -angle))
    panel("North", [(-.006, 0), (.019, .015), (.006, .002)], .0182, .0015, m["brick"], root)
    panel("South", [(-.006, 0), (.006, .002), (-.019, -.014)], .0182, .0015, m["blue"], root)
    cylinder("Pin", (0, 0, .0195), .003, .005, m["dark"], root)
    tube("LanyardEye", [(.009 * math.cos(i * math.tau / 10), -.041 + .008 * math.sin(i * math.tau / 10), .010)
                       for i in range(10)], .0026, m["brass"], root, closed=True)


def _flashlight(root, m):
    cylinder("Barrel", (0, -.018, .025), .019, .101, m["dark"], root, axis="Y")
    for y in (-.058, -.045, -.032, -.019, -.006):
        cylinder("GripBand", (0, y, .025), .021, .006, m["blue"], root, axis="Y")
    cylinder("Head", (0, .040, .027), .019, .032, m["orange"], root, axis="Y", upper=.027)
    cylinder("LensBezel", (0, .058, .027), .027, .009, m["dark"], root, axis="Y")
    cylinder("Lens", (0, .064, .027), .021, .004, m["cream"], root, axis="Y")
    box("PowerButton", (0, .008, .046), (.016, .019, .007), m["brick"], root, .003)
    box("RollStop", (0, -.065, .005), (.033, .016, .010), m["dark"], root, .003)


def _travel_camera(root, m):
    box("Body", (0, 0, .038), (.143, .045, .076), m["dark"], root, .007)
    box("TopPlate", (0, 0, .070), (.142, .044, .016), m["steel"], root, .004)
    box("Grip", (-.054, .015, .036), (.031, .022, .062), m["warm"], root, .003)
    cylinder("LensBarrel", (.012, .031, .038), .029, .031, m["dark"], root, axis="Y", sides=16)
    cylinder("FocusRing", (.012, .049, .038), .030, .011, m["steel"], root, axis="Y", sides=16)
    cylinder("Lens", (.012, .055, .038), .023, .005, m["glass"], root, axis="Y", sides=16)
    box("Viewfinder", (.048, .023, .062), (.029, .005, .016), m["glass"], root, .002)
    cylinder("Shutter", (-.050, .003, .080), .012, .007, m["brick"], root)


def _headphones(root, m):
    arc = []
    for i in range(15):
        angle = i * math.pi / 14
        arc.append((.083 * math.cos(angle), .083 * math.sin(angle) - .025, .024))
    tube("Headband", arc, .0085, m["dark"], root, sides=8)
    tube("BandPad", [(x * .92, y * .91, z) for x, y, z in arc[3:-3]], .0065, m["blue"], root)
    for s in (-1, 1):
        tube("Yoke", [(s * .083, -.018, .025), (s * .083, -.047, .026),
                      (s * .061, -.053, .025)], .006, m["steel"], root)
        sphere("EarCup", (s * .063, -.054, .023), (.043, .067, .046), m["blue"], root)
        sphere("Cushion", (s * .048, -.053, .023), (.034, .061, .037), m["dark"], root)


def _water_bottle(root, m):
    cylinder("Bottle", (0, 0, .074), .034, .148, m["teal"], root, sides=12)
    cylinder("BaseRing", (0, 0, .010), .036, .020, m["dark"], root)
    cylinder("Shoulder", (0, 0, .157), .034, .021, m["teal"], root, upper=.025)
    cylinder("Cap", (0, 0, .182), .025, .030, m["dark"], root, sides=12, upper=.021)
    tube("CarryLoop", [(-.014, 0, .194), (-.012, 0, .217), (.011, 0, .217), (.017, 0, .193)],
         .0037, m["orange"], root)
    cylinder("PrintedBand", (0, 0, .093), .0345, .014, m["cream"], root)


def _travel_mug(root, m):
    cylinder("Cup", (0, 0, .059), .031, .118, m["brick"], root, upper=.042)
    cylinder("Foot", (0, 0, .006), .033, .012, m["dark"], root)
    cylinder("Sleeve", (0, 0, .062), .0375, .036, m["dark"], root, upper=.041)
    cylinder("Cap", (0, 0, .125), .043, .014, m["dark"], root, sides=16, upper=.039)
    box("Slider", (0, .010, .134), (.021, .039, .006), m["cream"], root, .003)


def _alarm_clock(root, m):
    for x in (-.039, .039):
        box("Foot", (x, .003, .009), (.024, .040, .018), m["dark"], root, .005)
    cylinder("Housing", (0, 0, .059), .054, .038, m["teal"], root, sides=20, axis="Y")
    cylinder("Face", (0, -.020, .059), .047, .004, m["cream"], root, sides=20, axis="Y")
    for i in range(12):
        angle = i * math.tau / 12
        box("HourMark", (.040 * math.sin(angle), -.0218, .059 + .040 * math.cos(angle)),
            (.003, .0018, .006), m["dark"], root, 0, rotation=(0, -angle, 0))
    box("HourHand", (0, -.0225, .049), (.004, .002, .024), m["dark"], root, .001)
    box("MinuteHand", (.016, -.0230, .059), (.003, .002, .034), m["brick"], root, .001,
        rotation=(0, math.pi / 2, 0))
    cylinder("CenterPin", (0, -.0225, .059), .003, .004, m["brass"], root, sides=10, axis="Y")
    for side in (-1, 1):
        bell = cylinder("Bell", (side * .039, 0, .108), .020, .012, m["steel"], root, upper=.015)
        bell.rotation_euler.y = side * .46
    tube("WireHandle", [(-.022, 0, .104), (-.018, 0, .124), (.018, 0, .124), (.022, 0, .104)],
         .003, m["steel"], root)


def _wristwatch(root, m):
    box("UpperStrap", (0, .059, .003), (.025, .066, .006), m["warm"], root, .002)
    box("LowerStrap", (0, -.062, .003), (.025, .071, .006), m["warm"], root, .002)
    for y in (-.043, -.058, -.073, -.087):
        cylinder("StrapHole", (0, y, .006), .002, .001, m["dark"], root, sides=8)
    cylinder("Case", (0, 0, .008), .029, .016, m["brass"], root, sides=20)
    cylinder("Face", (0, 0, .017), .024, .003, m["cream"], root, sides=20)
    for i in range(4):
        a = i * math.tau / 4
        box("Index", (.020 * math.sin(a), .020 * math.cos(a), .019),
            (.002, .004, .001), m["dark"], root, 0, rotation=(0, 0, -a))
    box("HourHand", (-.005, .003, .0188), (.002, .012, .002), m["dark"], root, .001, rotation=(0, 0, .95))
    box("MinuteHand", (.004, .006, .0192), (.002, .018, .002), m["brick"], root, .001, rotation=(0, 0, -.60))
    cylinder("CenterPin", (0, 0, .0192), .002, .003, m["brass"], root, sides=8)
    cylinder("Crown", (.031, 0, .010), .005, .008, m["brass"], root, axis="X")
    tube("Buckle", [(-.015, .080, .004), (-.015, .101, .004), (.015, .101, .004),
                    (.015, .080, .004)], .0028, m["steel"], root, closed=True)


def _pocket_notebook(root, m):
    box("Paper", (0, 0, .011), (.100, .146, .016), m["cream"], root, .004)
    for z in (.002, .021):
        box("Cover", (0, 0, z), (.107, .151, .004), m["teal"], root, .002)
    box("Spine", (-.051, 0, .011), (.010, .152, .023), m["dark"], root, .003)
    box("Elastic", (.030, 0, .023), (.010, .151, .004), m["dark"], root, .001)
    box("Label", (-.009, .028, .0232), (.040, .024, .001), m["cream"], root, .001)
    box("Bookmark", (.014, .077, .007), (.009, .020, .002), m["brick"], root, 0)


def _folded_scarf(root, m):
    for i, (angle, y) in enumerate(((.04, -.017), (-.08, .012), (.16, -.007))):
        layer = rings("Fold", [(0, .135, .105, .018), (.012, .144, .110, .022),
                              (.020, .128, .105, .018)], m["purple"], (0, y, .014 * i), root)
        layer.rotation_euler.z = angle
    for x in (-.041, -.024, .013, .027, .045):
        box("WovenStripe", (x, -.004, .049), (.005, .096, .003), m["cream"], root, .001,
            rotation=(0, 0, .16))
    for i in range(9):
        x = -.052 + i * .012
        tube("Fringe", [(x, .039, .039), (x - .003, .068, .028), (x + .001, .082, .021)],
             .0024, m["cream"], root, sides=5)


def _travel_umbrella(root, m):
    cylinder("Canopy", (0, -.014, .028), .025, .159, m["brick"], root, sides=8, axis="Y", upper=.033)
    cylinder("WrappedTip", (0, -.105, .028), .013, .030, m["brick"], root, sides=8, axis="Y", upper=.025)
    cylinder("Tie", (0, .013, .028), .032, .013, m["dark"], root, sides=8, axis="Y")
    cylinder("Ferrule", (0, .069, .028), .015, .022, m["steel"], root, axis="Y")
    tube("Handle", [(0, .073, .028), (0, .108, .028), (.006, .128, .024),
                    (.022, .128, .018), (.031, .114, .014), (.031, .101, .012)], .009,
         m["warm"], root, sides=8)


def _postcard_set(root, m):
    for i, angle in enumerate((-.18, .11, .0)):
        card = empty("Card", (.012 * i, -.005 * i, .002 * i), root)
        card.rotation_euler.z = angle
        box("Paper", (0, 0, .001), (.133, .089, .002), m["cream"], card, .001)
    box("Sky", (0, 0, .0020), (.117, .075, .0006), m["blue"], card, 0)
    panel("Mountains", [(-.058, -.037), (-.038, .010), (-.010, -.008), (.011, .027),
                        (.031, .005), (.058, -.019), (.058, -.037)], .0022, .0006, m["green"], card)
    cylinder("Sun", (.038, .020, .0025), .010, .0006, m["yellow"], card, sides=12)
    box("CaptionBand", (0, -.031, .0025), (.117, .013, .001), m["cream"], card, 0)


def _ceramic_cat(root, m):
    sphere("Body", (0, .010, .032), (.064, .072, .064), m["cream"], root)
    sphere("Head", (0, -.014, .066), (.056, .052, .048), m["cream"], root)
    for x in (-.016, .016):
        ear = cylinder("Ear", (x, -.010, .091), .013, .026, m["cream"], root, sides=3, upper=.002)
        ear.rotation_euler.y = x * 8
        sphere("Paw", (x * .95, -.022, .010), (.022, .032, .020), m["cream"], root)
        sphere("Eye", (x * .72, -.037, .072), (.006, .006, .007), m["dark"], root)
    sphere("Nose", (0, -.039, .064), (.008, .007, .006), m["brick"], root)
    tube("Tail", [(0, .038, .016), (.024, .036, .012), (.033, .016, .012),
                  (.026, -.004, .014)], .008, m["cream"], root, sides=8)


def _toiletry_pouch(root, m):
    rings("Pouch", [(0, .150, .085, .020), (.015, .169, .097, .024), (.070, .163, .084, .026),
                   (.086, .155, .059, .024)], m["purple"], (0, 0, 0), root)
    tube("TopZipper", [(-.068, 0, .080), (-.053, 0, .086), (.056, 0, .086), (.070, 0, .079)],
         .0035, m["dark"], root)
    box("Pull", (.043, -.011, .086), (.021, .008, .005), m["steel"], root, .002,
        rotation=(0, 0, .49))
    tube("CarryLoop", [(.076, -.018, .053), (.101, -.015, .046), (.106, .002, .046),
                       (.084, .017, .051)], .0045, m["dark"], root)
    box("Label", (-.039, .045, .041), (.040, .004, .021), m["cream"], root, .002)


BUILDERS = {
    "toy_duck": _toy_duck, "sunglasses": _sunglasses, "ski_gloves": _ski_gloves,
    "terminal_souvenir": _terminal_souvenir, "toy_train": _toy_train, "moon_lamp": _moon_lamp,
    "compass": _compass, "flashlight": _flashlight, "travel_camera": _travel_camera,
    "headphones": _headphones, "water_bottle": _water_bottle, "travel_mug": _travel_mug,
    "alarm_clock": _alarm_clock, "wristwatch": _wristwatch, "pocket_notebook": _pocket_notebook,
    "folded_scarf": _folded_scarf, "travel_umbrella": _travel_umbrella, "postcard_set": _postcard_set,
    "ceramic_cat": _ceramic_cat, "toiletry_pouch": _toiletry_pouch,
}


def build_find(root, kind):
    materials = {
        "dark": material("Graphite", "263742"), "steel": material("Satin aluminum", "A9BAC3", .38, .53),
        "blue": material("Denim blue", "54829B"), "glass": material("Tinted glass", "395769", .21, .28),
        "teal": material("Petrol enamel", "478E88", .47), "green": material("Sage", "54836C"),
        "brick": material("Brick red", "B95658"), "cream": material("Ivory", "F3E6CE"),
        "brass": material("Brass", "CCA75C", .39, .63), "warm": material("Caramel", "987359"),
        "orange": material("Orange", "E48345"), "yellow": material("Yellow", "F3CA51"),
        "gold": material("Golden yellow", "DFA339"), "purple": material("Plum", "846987"),
        "glow": material("Moon globe", "FFF1CA", .63, emission=.26),
        "shade": material("Moon craters", "CFAD8B"),
    }
    BUILDERS[kind](root, materials)
