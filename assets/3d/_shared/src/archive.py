"""Heavy transport and the old terminal's archive set."""

import math

from modeling import box, cylinder, empty, material, mesh, outline, paint_group, panel, tube


def _forklift(root, m):
    box("Chassis", (0, -.257, .349), (1.004, 1.65, .448), m["dark"], root, .083)
    box("Counterweight", (0, -.976, .548), (1.032, .437, .515), m["yellow"], root, .086)
    box("BatteryCover", (0, -.534, .685), (.938, .887, .274), m["yellow"], root, .041)
    box("Step", (.460, -.082, .336), (.204, .39, .096), m["steel"], root, .021)
    for i, (y, radius) in enumerate(((-.73, .175), (.42, .242))):
        for side in (-1, 1):
            wheel = empty(f"Wheel{'Front' if i else 'Rear'}{'L' if side < 0 else 'R'}",
                          (side * .457, y, radius), root)
            cylinder("Tire", (0, 0, 0), radius, .185, m["rubber"], wheel, sides=16, axis="X")
            cylinder("Hub", (0, 0, 0), radius * .53, .192, m["steel"], wheel, sides=12, axis="X")
    box("SeatCushion", (0, -.487, .865), (.475, .432, .155), m["rubber"], root, .036)
    box("SeatBack", (0, -.678, 1.096), (.463, .145, .381), m["rubber"], root, .041,
        rotation=(.15, 0, 0))
    box("Dashboard", (0, .251, .952), (.904, .235, .261), m["dark"], root, .027)
    tube("SteeringColumn", [(0, .232, .941), (0, .116, 1.133)], .036, m["steel"], root)
    wheel = [(0.121 * math.cos(i * math.tau / 16), .100 + .108 * math.sin(i * math.tau / 16),
              1.142 + .041 * math.sin(i * math.tau / 16)) for i in range(16)]
    tube("SteeringWheel", wheel, .013, m["rubber"], root, sides=8, closed=True)
    tube("WheelSpoke", [wheel[0], (0, .1, 1.142), wheel[8]], .012, m["steel"], root)
    for x in (-.416, .416):
        tube("GuardPost", [(x, -.901, .707), (x, -.734, 1.923), (x, -.647, 2.008),
                           (x, .216, 2.008), (x, .317, 1.898), (x, .36, .747)],
             .034, m["steel"], root, sides=4)
    for y in (-.538, -.29, -.041, .207):
        box("OverheadGuard", (0, y, 2.007), (.897, .079, .067), m["steel"], root)
    for x in (-.345, .345):
        box("MastRail", (x, .661, 1.020), (.127, .157, 1.944), m["steel"], root, .009)
        cylinder("LiftCylinder", (x * .625, .672, .782), .040, 1.188, m["dark"], root)
        cylinder("LiftRod", (x * .625, .672, 1.524), .026, .561, m["metal"], root)
    box("MastCrossbar", (0, .661, 1.987), (.767, .156, .087), m["steel"], root)
    lift = empty("LiftCarriage", (0, .767, .183), root)
    box("CarriagePlate", (0, 0, .135), (.815, .134, .319), m["dark"], lift, .012)
    for x in (-.263, .263):
        box("ForkBack", (x, .102, .119), (.132, .148, .322), m["steel"], lift, .008)
        box("ForkBlade", (x, .525, -.013), (.134, .900, .073), m["steel"], lift, .014)
        box("ForkTip", (x, .994, -.030), (.132, .128, .032), m["steel"], lift, .007)
    empty("LoadPoint", (0, .432, .027), lift)
    cylinder("Beacon", (.352, -.583, 2.074), .044, .124, m["yellow"], root, upper=.031)


def _mesh_panel(root, m, width, depth, height, posts=(True, True)):
    for x, is_present in zip((-width / 2, width / 2), posts):
        if is_present:
            box("PanelPost", (x, 0, height / 2), (.060, depth, height), m["steel"], root, .004)
    for z in (.055, height / 2, height - .055):
        box("PanelRail", (0, 0, z), (width - .060, depth, .056), m["steel"], root, .004)
    cells = round(width / .145)
    for i in range(1, cells):
        x = -width / 2 + width * i / cells
        cylinder("Wire", (x, 0, height / 2), .008, height - .13, m["metal"], root, sides=6)
    cells = round(height / .145)
    for i in range(1, cells):
        z = height * i / cells
        if abs(z - height / 2) > .028:
            cylinder("Wire", (0, 0, z), .008, width - .050, m["metal"], root, sides=6, axis="X")


def _gate_pull(door, m):
    # Fixed X across every ring keeps the section upright at both elbows.
    x = -1.646
    box("LatchBacking", (-1.679, .064, 1.047), (.227, .022, .355), m["dark"], door, .008)
    for z in (.921, 1.173):
        cylinder("PullFoot", (x, .084, z), .041, .019, m["steel"], door, sides=20, axis="Y")
        cylinder("Ferrule", (x, .102, z), .027, .019, m["metal"], door, sides=16, axis="Y")
        for bx in (-1.763, -1.588):
            cylinder("Bolt", (bx, .08, z), .012, .012, m["metal"], door, sides=6, axis="Y")
    rings = [(.098, .921, 0)]
    for center, start in ((.959, 0), (1.135, 5)):
        for step in range(6):
            a = math.pi * (start + step) / 10
            rings.append((.142 + .038 * math.sin(a), center - .038 * math.cos(a), a))
    rings.append((.098, 1.173, math.pi))
    vertices, faces = [], []
    sides = 16
    for i, (y, z, angle) in enumerate(rings):
        for j in range(sides):
            phi = math.tau * j / sides
            r = .018 * math.sin(phi)
            vertices.append((x + .018 * math.cos(phi), y + r * math.sin(angle),
                             z - r * math.cos(angle)))
            if i:
                p = (i-1)*sides + j
                q = (i-1)*sides + (j+1) % sides
                faces.append((p, q, q+sides, p+sides))
    faces.append(tuple(reversed(range(sides))))
    faces.append(tuple(range(len(vertices) - sides, len(vertices))))
    mesh("GatePull", vertices, faces, m["yellow"], (0, 0, 0), door)
    box("LatchPlate", (-1.737, .092, 1.047), (.086, .035, .17), m["steel"], door, .007)
    cylinder("Lock", (-1.737, .116, 1.047), .026, .016, m["metal"], door, sides=16, axis="Y")
    box("KeySlot", (-1.737, .125, 1.047), (.007, .003, .029), m["dark"], door, .001)


def _flying_case(root, m):
    # Enamel carrier with a die-cut winged suitcase in aviator goggles.
    for z in (1.67, 1.906):
        box("SignBracket", (-.916, .948, z), (.438, .024, .032), m["steel"], root, .003)
    box("SignRim", (-.916, .972, 1.788), (.475, .026, .31), m["dark"], root, .01)
    box("SignPlate", (-.916, .988, 1.788), (.46, .012, .295),
        material("Oxide enamel", "983F31", .36, .15), root, .005)
    for x in (-1.12, -.712):
        for z in (1.67, 1.906):
            cylinder("PlateRivet", (x, .996, z), .009, .008, m["metal"], root, axis="Y")

    cream, ink, gold, teal, orange = [material("Flight " + key, color) for key, color in (
        ("Ivory", "FFF0C7"), ("Ink", "172736"), ("Gold", "FFB526"),
        ("Lens", "43C4CA"), ("Trim", "CF5523"))]
    paint_group("Flying case vinyl", [cream, ink, gold, teal, orange], .52)

    def print_shape(name, points, layer, pigment):
        # Millimetres in the sign plane, with positive X to the viewer's right.
        area = sum(a*b2 - b*a2 for (a,b), (a2,b2) in zip(points, points[1:]+points[:1]))
        points = points if area > 0 else points[::-1]
        verts = [(-.916-u*.001, .995+layer*.00045, 1.788+v*.001) for u, v in points]
        mesh(name, verts, [tuple(range(len(verts)))], pigment, (0, 0, 0), root)

    def badge(x, z, width, height, radius, layer, pigment):
        print_shape("Decal", [(x+a, z+b) for a, b in outline(width, height, radius, 5)], layer, pigment)

    for sign in (-1, 1):
        wing = [(60, 39), (205, 85), (199, 50), (180, 34), (183, 21),
                (157, 4), (155, -9), (124, -29), (64, -44)]
        print_shape("Wing", [(sign*u, v) for u, v in wing], 0, cream)
        for i in range(3):
            tip = 192 - 23*i
            top = 70 - 36*i
            print_shape("Pinion", [(sign*u, v) for u, v in
                        [(77, 27-23*i), (tip, top), (tip-6, top-14),
                         (tip-21, top-23), (77, 10-23*i)]], 1, ink)
        badge(sign*54, -84, 38, 46, 15, 1, cream)
        badge(sign*54, -84, 26, 34, 11, 2, ink)
    badge(0, 86, 89, 66, 19, 0, cream)
    badge(0, 85, 74, 54, 13, 1, ink)
    badge(0, 83, 43, 27, 6, 2, cream)
    badge(0, -4, 180, 167, 31, 3, cream)
    badge(0, -4, 166, 153, 26, 4, ink)
    badge(0, -4, 145, 133, 18, 5, orange)
    badge(0, 1, 145, 120, 18, 6, gold)
    badge(0, 16, 158, 19, 4, 7, ink)
    for sign in (-1, 1):
        cx = sign*34
        badge(cx, 13, 67, 64, 29, 8, ink)
        badge(cx, 13, 48, 45, 21, 9, teal)
        print_shape("Glint", [(cx-19, 14), (cx-8, 29), (cx+5, 29), (cx-14, 5)], 10, cream)
    print_shape("Grin", [(-34,-25), (-5,-32), (34,-22), (23,-47), (5,-55), (-13,-52)], 7, ink)
    print_shape("Tooth", [(-18,-31), (-4,-34), (20,-29), (15,-37), (-10,-40)], 8, cream)


def _archive_cage(root, m):
    width, depth, total_height = 2.40, 1.86, 2.20
    base_height = 0.12
    panel_height = total_height - base_height

    # --- Industrial Pallet Platform with Forklift Pockets ---
    # Keep the tread at the same pitch along both axes, including the edges.
    tread = material("archive_hatch_steel", "64696A", roughness=.58, metallic=.65)
    deck = box("FloorDeck", (0, 0, .111), (width, depth, .018), tread, root, .004)
    deck["preserve_uvs"] = True
    uv = deck.data.uv_layers.new()
    for face in deck.data.polygons:
        axes = [i for i in range(3) if abs(face.normal[i]) < .5]
        for loop in face.loop_indices:
            co = deck.data.vertices[deck.data.loops[loop].vertex_index].co
            uv.data[loop].uv = tuple(.5 + co[i] / 1.5 for i in axes)

    # Outer and center longitudinal skids (support rails)
    box("SkidL", (-1.16, 0, .051), (.08, depth, .102), m["steel"], root, .004)
    box("SkidR", (1.16, 0, .051), (.08, depth, .102), m["steel"], root, .004)
    box("SkidC", (0, 0, .051), (.12, depth, .102), m["steel"], root, .004)

    # Cross sills at front and rear (between outer skids and fork pockets)
    for y in (-.91, .91):
        box(f"BaseSillL_{y > 0}", (-.75, y, .051), (.74, .04, .102), m["steel"], root, .004)
        box(f"BaseSillR_{y > 0}", (.75, y, .051), (.74, .04, .102), m["steel"], root, .004)

    # Forklift pockets (aligned with forklift forks spacing at x = +-0.27)
    for x, side in ((-.27, "L"), (.27, "R")):
        box(f"ForkPocketBottom_{side}", (x, 0, .012), (.18, depth - .032, .024), m["steel"], root, .004)
        box(f"ForkPocketWall1_{side}", (x - .10, 0, .062), (.02, depth, .076), m["steel"], root, .002)
        box(f"ForkPocketWall2_{side}", (x + .10, 0, .062), (.02, depth, .076), m["steel"], root, .002)
        # High-visibility yellow safety entry collars for forklift forks
        box(f"PocketRimF_{side}", (x, .928, .062), (.24, .014, .092), m["yellow"], root, .002)
        box(f"PocketRimR_{side}", (x, -.928, .062), (.24, .014, .092), m["yellow"], root, .002)

    # Protective kick plates along floor perimeter
    box("KickboardRear", (0, -.898, .153), (2.316, .036, .074), m["dark"], root, .004)
    box("KickboardLeft", (-1.174, 0, .153), (.032, depth, .074), m["dark"], root, .004)
    box("KickboardRight", (1.174, 0, .153), (.032, depth, .074), m["dark"], root, .004)
    box("KickboardFrontInfill", (-.888, .898, .153), (.54, .036, .074), m["dark"], root, .004)
    box("ThresholdFront", (.285, .92, .124), (1.79, .03, .012), m["steel"], root, .002)

    # --- Wire Mesh Panels on Base ---
    for name, at, span, angle, posts in (
        ("RearPanel", (0, -.93, base_height), width, 0.0, (True, True)),
        ("LeftPanel", (-1.2, 0, base_height), depth, math.pi / 2, (False, True)),
        ("RightPanel", (1.2, 0, base_height), depth, math.pi / 2, (False, True)),
        ("FrontInfill", (-.91675, .93, base_height), .5665, 0.0, (False, True)),
    ):
        frame = empty(name, at, root)
        frame.rotation_euler.z = angle
        _mesh_panel(frame, m, span, .060, panel_height, posts)

    # --- Gate and Door Hardware ---
    door_clearance = 0.015
    door_z = base_height + door_clearance
    door = empty("DoorPivot", (1.166, .964, door_z), root)
    leaf = empty("Gate", (-.885, .030, 0), door)
    gate_height = panel_height - door_clearance - 0.025
    _mesh_panel(leaf, m, 1.77, .062, gate_height)
    for z in (.25, 1.75):
        cylinder("Hinge", (0, 0, z), .035, .158, m["dark"], door)
    _gate_pull(door, m)
    empty("SealMount", (-1.741, .075, 1.025), door)

    # --- Roof & Signage ---
    box("RoofRail", (0, 0, 2.19), (.081, depth, .087), m["steel"], root, .006)
    _flying_case(root, m)

    # Case placement marker resting directly on the steel deck
    empty("CasePlace", (0, -.20, base_height + 0.002), root)


def _archive_tag(root, m):
    face = material("Archive tag enamel", "A26860")
    points = [(-.035, -.075), (.035, -.075), (.035, .066), (.021, .088),
              (-.021, .088), (-.035, .066)]
    panel("TamperTag", points, .002, .008, face, root)
    cylinder("Eyelet", (0, .066, .009), .014, .006, m["metal"], root)
    tube("SealWire", [(0, .067, .012), (.015, .102, .005), (.010, .133, .002),
                     (-.016, .134, .002), (-.017, .102, .005), (0, .067, .012)],
         .002, m["steel"], root, sides=6)
    box("PrintedPatch", (0, -.019, .010), (.055, .079, .002), m["paper"], root, .002)
    for i, x in enumerate((-.017, -.012, -.006, .002, .009, .016)):
        box("Barcode", (x, -.021, .012), (.003 if i % 2 else .0018, .025, .001), m["steel"], root, 0)
    box("ArchiveStripe", (0, .010, .012), (.045, .008, .0011), face, root, 0)
    alternatives = {}
    for i, color in enumerate(("577A84", "996C49"), 2):
        variant = material(f"Archive tag {i}", color)
        variant.use_fake_user = True
        alternatives[f"color_{i:02}"] = (face, variant)
    return alternatives


def _flight_log(root, m):
    cover = material("Worn archive cloth", "5E6663")
    cloth = material("Binding cloth", "3F4A4D")
    box("PaperBlock", (0, 0, .024), (.215, .306, .038), m["paper"], root, .004)
    for z in (.004, .051):
        box("Cover", (0, 0, z), (.231, .320, .008), cover, root, .004)
        box("CornerGuard", (.102, .142, z), (.039, .038, .009), m["metal"], root, .002)
        box("CornerGuard", (.102, -.142, z), (.039, .038, .009), m["metal"], root, .002)
    box("Spine", (-.109, 0, .028), (.029, .325, .056), cloth, root, .008)
    box("LedgerPlate", (.017, .061, .058), (.132, .098, .006), m["metal"], root, .004)
    box("LedgerLabel", (.017, .061, .062), (.114, .080, .002), m["paper"], root, .003)
    for i in range(3):
        box("TitleRule", (.017, .080 - i * .017, .064), (.081 - .010 * i, .006, .002), cloth, root, 0)
    box("Ribbon", (.046, .167, .025), (.012, .041, .002), material("Ribbon", "A65954"), root, 0,
        rotation=(0, 0, -.26))


def _display_shelf(root, m):
    blue = material("Exhibit frame", "426677")
    box("Plinth", (0, 0, .122), (1.42, .51, .244), m["dark"], root, .016)
    for x in (-.681, .681):
        box("SideJamb", (x, -.016, .988), (.055, .48, 1.92), blue, root, .009)
    box("Backing", (0, -.228, 1.082), (1.32, .040, 1.67), blue, root)
    box("Canopy", (0, 0, 1.940), (1.42, .51, .064), m["dark"], root)
    light = material("Light strips", "F2E9CD", emission=.28)
    for row, z in enumerate((.532, 1.037, 1.542), 1):
        box("Shelf", (0, 0, z), (1.33, .452, .055), m["steel"], root, .009)
        box("Lighting", (0, .13, z - .031), (1.21, .060, .019), light, root, .004)
        for column, x in enumerate((-.414, 0, .414), 1):
            box("CaptionPlate", (x, .193, z + .035), (.212, .045, .007), m["paper"], root, .002)
            empty(f"Exhibit{row}{column}", (x, -.023, z + .030), root)


def _flight_board(root, m):
    box("Frame", (0, 0, .553), (2.20, .190, 1.106), m["steel"], root, .019)
    box("BoardFace", (0, .103, .546), (2.08, .032, .975), m["dark"], root, .009)
    for x in (-.936, .936):
        box("Mount", (x, -.114, .548), (.142, .108, .913), m["steel"], root, .009)
    amber = material("Split-flap lettering", "DFB866")
    for row in range(4):
        row_node = empty(f"FlightRow{row + 1:02}", (0, .136, .757 - row * .153), root)
        for i in range(13):
            x = (i - 6) * .137
            for side in (-1, 1):
                box("Flap", (x, 0, side * .030), (.123, .029, .055), m["rubber"], row_node, .004)
    box("Header", (0, .127, .947), (2.037, .043, .091), amber, root, .005)


BUILDERS = {
    "forklift": _forklift, "archive_cage": _archive_cage, "archive_tag": _archive_tag,
    "flight_log": _flight_log, "display_shelf": _display_shelf, "flight_board": _flight_board,
}


def build_archive_model(root, kind):
    materials = {
        "dark": material("Graphite frame", "25343D"), "rubber": material("Rubber", "394045"),
        "steel": material("Slate steel", "51666F", .58, .28),
        "metal": material("Satin metal", "9C9B89", .43, .50),
        "yellow": material("Safety yellow", "EAC45F"), "paper": material("Warm paper", "EBDBB8"),
    }
    return BUILDERS[kind](root, materials)
