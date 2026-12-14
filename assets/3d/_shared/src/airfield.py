"""Exterior airfield dressing: fence, yard props, hangar trim, background."""

import math

from airliner_model import build_airliner
from find_mesh import lathe, rounded_box, sweep_tube, torus
from modeling import box, cylinder, empty, material, mesh, panel, rings, sphere, tube


def _smooth_airfield(obj):
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    return obj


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
        "grass_blade": "6f7c3e",
        "grass_blade_dry": "9c9450",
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


def _tug_wheel(root, m, x, y):
    cylinder("Tire", (x, y, .30), .30, .20, m["rubber"], root, axis="Y", sides=18)
    cylinder("TireSidewall", (x, y * 1.04, .30), .24, .21, m["dark"], root, axis="Y", sides=18)
    cylinder("Hub", (x, y * 1.06, .30), .145, .225, m["steel"], root, axis="Y", sides=12)
    cylinder("HubCap", (x, y * 1.10, .30), .055, .24, m["steel_dark"], root, axis="Y", sides=10)
    for i in range(5):
        a = i * math.tau / 5
        cylinder("Lug", (x + math.cos(a) * .095, y * 1.09, .30 + math.sin(a) * .095),
                 .018, .235, m["steel_dark"], root, axis="Y", sides=6)


def _baggage_tug(root, m):
    box("Chassis", (.05, 0, .36), (2.30, .96, .14), m["steel_dark"], root, .02)
    box("BellyPan", (.05, 0, .29), (1.70, .80, .05), m["dark"], root, .01)

    hood = empty("HoodBody", (0, 0, .64), root)
    hood.rotation_euler = (math.radians(90), 0, math.radians(90))
    rings("HoodShell", [(.32, .94, .34, .10), (.62, .94, .36, .11),
                        (1.02, .90, .34, .11), (1.22, .80, .26, .09),
                        (1.30, .72, .18, .07)], m["yellow"], (0, 0, 0), hood)
    box("HoodStripe", (.80, 0, .825), (.80, .30, .015), m["yellow_dark"], root, .004)
    box("Grille", (1.315, 0, .56), (.03, .50, .15), m["dark"], root, .004)
    for y in (-.26, .26):
        cylinder("HeadlightBezel", (1.29, y, .68), .085, .05, m["steel_dark"], root,
                 axis="X", sides=12)
        cylinder("Headlight", (1.315, y, .68), .068, .05, m["white"], root,
                 axis="X", sides=12)
    box("Bumper", (1.30, 0, .44), (.12, .90, .15), m["rubber"], root, .03)
    box("TowHookFront", (1.35, 0, .34), (.08, .12, .06), m["steel_dark"], root, .008)

    tub = empty("RearTub", (0, 0, .55), root)
    tub.rotation_euler = (math.radians(90), 0, math.radians(90))
    rings("TubShell", [(-1.08, .90, .26, .08), (-1.00, .94, .30, .09),
                       (.28, .94, .30, .09), (.36, .90, .26, .08)],
          m["yellow"], (0, 0, 0), tub)
    box("FloorPan", (-.35, 0, .70), (1.20, .84, .04), m["dark"], root, .008)

    for x in (-.82, .82):
        for y in (-.52, .52):
            _tug_wheel(root, m, x, y)
            box("Fender", (x, y, .66), (.72, .24, .07), m["yellow_dark"], root, .03)
    for y in (-.52, .52):
        box("MudFlap", (-1.14, y, .48), (.03, .20, .34), m["rubber"], root, .004)
        box("StepPlate", (-.10, y * .96, .42), (.34, .14, .04), m["steel_dark"], root, .006)

    box("SeatBase", (-.42, 0, .76), (.50, .56, .14), m["dark"], root, .02)
    box("SeatCushion", (-.42, 0, .86), (.54, .60, .12), m["blue"], root, .045)
    box("SeatBack", (-.74, 0, 1.10), (.13, .58, .48), m["blue"], root, .045,
        rotation=(0, math.radians(-7), 0))
    box("SeatBackShell", (-.80, 0, 1.08), (.05, .60, .46), m["yellow_dark"], root, .02,
        rotation=(0, math.radians(-7), 0))

    dash = empty("DashBody", (0, 0, .82), root)
    dash.rotation_euler = (math.radians(90), 0, math.radians(90))
    rings("DashShell", [(.02, .74, .18, .06), (.20, .72, .24, .06),
                        (.30, .62, .18, .05)], m["yellow_dark"], (0, 0, 0), dash)
    for y in (-.15, .15):
        cylinder("Gauge", (.305, y, .93), .045, .02, m["glass"], root, axis="X", sides=10)
    tube("SteeringColumn", [(.16, 0, .86), (.34, 0, 1.05)], .022, m["steel_dark"], root, sides=8)
    wheel = empty("SteeringWheel", (.37, 0, 1.08), root)
    wheel.rotation_euler.y = math.radians(-58)
    tube("SteerRing", [(math.cos(a * math.tau / 16) * .15, math.sin(a * math.tau / 16) * .15, 0)
                       for a in range(16)], .018, m["dark"], wheel, sides=6, closed=True)
    for a in (0, 2.09, 4.19):
        box("SteerSpoke", (math.cos(a) * .075, math.sin(a) * .075, 0), (.13, .025, .02),
            m["dark"], wheel, .004, rotation=(0, 0, a))
    cylinder("SteerHub", (0, 0, 0), .035, .04, m["steel_dark"], wheel, sides=8)

    for x in (-.98, .28):
        for y in (-.46, .46):
            tube("CanopyPost", [(x, y, .55), (x, y, 1.74)], .028, m["steel_dark"], root, sides=8)
    box("CanopyRim", (-.35, 0, 1.755), (1.56, 1.10, .035), m["yellow_dark"], root, .012)
    box("CanopyRoof", (-.35, 0, 1.80), (1.52, 1.06, .06), m["yellow"], root, .028)
    for y in (-.46, .46):
        tube("MirrorArm", [(.28, y, 1.58), (.28, y * 1.32, 1.66)], .012, m["steel_dark"], root, sides=6)
        box("Mirror", (.28, y * 1.36, 1.66), (.025, .10, .17), m["dark"], root, .006)
        box("MirrorGlass", (.295, y * 1.36, 1.66), (.01, .08, .15), m["glass"], root, .003)

    tube("Exhaust", [(.02, -.42, .72), (.02, -.42, 1.30)], .034, m["steel_dark"], root, sides=8)
    cylinder("ExhaustCap", (.02, -.42, 1.31), .045, .04, m["dark"], root, sides=8)
    box("HeatShield", (.02, -.36, .95), (.09, .02, .30), m["galvanized"], root, .004)
    cylinder("FuelCap", (-.90, .30, .71), .05, .03, m["brass"], root, sides=10)

    box("HitchPlate", (-1.12, 0, .36), (.16, .42, .12), m["steel_dark"], root, .01)
    tube("TowBar", [(-1.18, 0, .34), (-1.55, 0, .30), (-1.55, 0, .20)],
         .034, m["steel_dark"], root, sides=8)
    cylinder("TowPin", (-1.55, 0, .26), .055, .10, m["steel"], root, sides=8)
    box("RearPlate", (-1.09, 0, .54), (.02, .30, .12), m["white"], root, .003)
    for y in (-.30, .30):
        box("TailLight", (-1.08, y, .60), (.03, .10, .07), m["lamp_red"], root, .006)
    box("WorkLight", (-1.06, 0, 1.70), (.09, .18, .11), m["steel_dark"], root, .008)
    box("WorkLightGlass", (-1.11, 0, 1.70), (.02, .15, .08), m["white"], root, .003)


def _catmull_rom_chain(controls, samples_per_seg=8):
    """Interpolate a smooth open spline through control points while keeping endpoints exact."""
    pts = [list(p) for p in controls]
    if len(pts) < 3:
        return [tuple(p) for p in pts]
    padded = [pts[0]] + pts + [pts[-1]]
    out = []
    for idx in range(len(pts) - 1):
        p0, p1, p2, p3 = padded[idx], padded[idx + 1], padded[idx + 2], padded[idx + 3]
        steps = samples_per_seg if idx < len(pts) - 2 else samples_per_seg + 1
        for s in range(steps):
            t = s / samples_per_seg
            t2 = t * t
            t3 = t2 * t
            pos = tuple(
                0.5 * (
                    2.0 * p1[k]
                    + (-p0[k] + p2[k]) * t
                    + (2.0 * p0[k] - 5.0 * p1[k] + 4.0 * p2[k] - p3[k]) * t2
                    + (-p0[k] + 3.0 * p1[k] - 3.0 * p2[k] + p3[k]) * t3
                )
                for k in range(3)
            )
            out.append(pos)
    return out


def _cable_reel_flange(cx, side_sign, mats, root):
    """Build one planked, chamfered wooden cable reel flange with steel hub and tie-rod hardware."""
    import bmesh
    import bpy

    wood_a, wood_b, wood_dark, steel, steel_dark, hazard = mats
    zc = 0.56

    # Smooth 48-seg chamfered wooden outer rim tire (r = 0.466..0.560, 7.0 cm thick with 8 mm edge bevels)
    rim_profile = [
        (0.466, -0.025),
        (0.474, -0.035),
        (0.550, -0.035),
        (0.560, -0.025),
        (0.560,  0.025),
        (0.550,  0.035),
        (0.474,  0.035),
        (0.466,  0.025),
        (0.466, -0.025),
    ]
    lathe(
        "ReelOuterRim",
        rim_profile,
        wood_a,
        root,
        pos=(cx, 0.0, zc),
        segments=48,
        axis="X",
        split_angle=35.0,
        cap_bottom=False,
        cap_top=False,
    )

    # Dark inner recessed core backing ring (bored at r=0.048 so center axle is genuinely see-through hollow)
    core_disc_profile = [
        (0.048, -0.019),
        (0.472, -0.019),
        (0.472,  0.019),
        (0.048,  0.019),
        (0.048, -0.019),
    ]
    lathe(
        "FlangeCore",
        core_disc_profile,
        wood_dark,
        root,
        pos=(cx, 0.0, zc),
        segments=40,
        axis="X",
        split_angle=35.0,
        cap_bottom=False,
        cap_top=False,
    )

    def _extrude_plank_poly(poly_yz, mat):
        bm = bmesh.new()
        bot_v = [bm.verts.new((cx - 0.031, y, z)) for y, z in poly_yz]
        top_v = [bm.verts.new((cx + 0.031, y, z)) for y, z in poly_yz]
        bm.faces.new(tuple(reversed(bot_v)))
        bm.faces.new(tuple(top_v))
        n_v = len(poly_yz)
        for v_i in range(n_v):
            v_j = (v_i + 1) % n_v
            bm.faces.new((bot_v[v_i], bot_v[v_j], top_v[v_j], top_v[v_i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mesh_data = bpy.data.meshes.new("FlangePlank")
        bm.to_mesh(mesh_data)
        bm.free()
        mesh_data.materials.append(mat)
        p_obj = bpy.data.objects.new("FlangePlank", mesh_data)
        bpy.context.collection.objects.link(p_obj)
        p_obj.parent = root
        mod = p_obj.modifiers.new("Bevel", "BEVEL")
        mod.width = 0.0040
        mod.segments = 2
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(32.0)

    # Seven vertical beveled timber planks trimmed inside outer rim (center plank split around hollow r=0.048 axle)
    r_clip = 0.474
    r_bore = 0.048
    plank_pitch = 0.132
    plank_w = 0.124
    for idx in range(-3, 4):
        yc = idx * plank_pitch
        y0 = max(-r_clip + 0.008, yc - plank_w * 0.5)
        y1 = min(r_clip - 0.008, yc + plank_w * 0.5)
        if y1 - y0 < 0.02:
            continue
        p_mat = wood_a if (idx % 2 == 0) else wood_b
        samples = 10
        arc_top = []
        arc_bot = []
        for s in range(samples + 1):
            yy = y0 + (y1 - y0) * (s / samples)
            zz = math.sqrt(max(0.0, r_clip * r_clip - yy * yy))
            arc_top.append((yy, zc + zz))
            arc_bot.append((yy, zc - zz))
        if idx == 0:
            bore_top = [(y1, zc + 0.001)]
            bore_bot = [(y0, zc - 0.001)]
            bore_arc_u = [
                (r_bore * math.cos(a), zc + r_bore * math.sin(a))
                for a in [math.pi * (s / 8.0) for s in range(9)]
            ]
            bore_arc_l = [
                (r_bore * math.cos(a), zc + r_bore * math.sin(a))
                for a in [math.pi + math.pi * (s / 8.0) for s in range(9)]
            ]
            _extrude_plank_poly(arc_top + bore_top + bore_arc_u + [(y0, zc + 0.001)], p_mat)
            _extrude_plank_poly(bore_bot + bore_arc_l + [(y1, zc - 0.001)] + list(reversed(arc_bot)), p_mat)
        else:
            _extrude_plank_poly(arc_top + list(reversed(arc_bot)), p_mat)

    # Stepped bolted steel center hub plate on the outer face
    hub_x = cx + side_sign * 0.031
    hub_profile = [
        (0.047, 0.0),
        (0.146, 0.0),
        (0.146, side_sign * 0.007),
        (0.138, side_sign * 0.012),
        (0.082, side_sign * 0.012),
        (0.075, side_sign * 0.022),
        (0.050, side_sign * 0.022),
        (0.047, 0.0),
    ]
    if side_sign < 0:
        hub_profile = list(reversed(hub_profile))
    lathe(
        "AxlePlate",
        hub_profile,
        steel_dark,
        root,
        pos=(hub_x, 0.0, zc),
        segments=28,
        axis="X",
        split_angle=35.0,
        cap_bottom=False,
        cap_top=False,
    )
    for b_idx in range(4):
        ang = b_idx * math.tau / 4.0 + math.pi * 0.25
        by = math.cos(ang) * 0.112
        bz = zc + math.sin(ang) * 0.112
        cylinder("HubBolt", (hub_x + side_sign * 0.014, by, bz), 0.011, 0.010, steel, root, axis="X", sides=6)

    # Six symmetrical tie-rod washers, hex nuts, and threaded rod stubs centered cleanly in planks
    for t_idx in range(6):
        ang = t_idx * math.tau / 6.0
        ty = math.cos(ang) * 0.295
        tz = zc + math.sin(ang) * 0.295
        cylinder("TieWasher", (hub_x + side_sign * 0.003, ty, tz), 0.026, 0.005, steel_dark, root, axis="X", sides=18)
        cylinder("TieNut", (hub_x + side_sign * 0.012, ty, tz), 0.017, 0.016, steel, root, axis="X", sides=6)
        cylinder("TieStud", (hub_x + side_sign * 0.022, ty, tz), 0.010, 0.010, steel_dark, root, axis="X", sides=12)

    # Riveted industrial spec/voltage identification placard on the outer flange face
    tag_x = cx + side_sign * 0.034
    rounded_box("SpecTagBase", (tag_x, 0.0, zc + 0.365), (0.006, 0.118, 0.056), steel_dark, root, bevel=0.0018, segments=2)
    rounded_box("SpecTagPlate", (tag_x + side_sign * 0.0025, 0.0, zc + 0.365), (0.003, 0.104, 0.042), hazard, root, bevel=0.001, segments=2)
    for sy in (-0.045, 0.045):
        for sz in (-0.015, 0.015):
            cylinder("SpecRivet", (tag_x + side_sign * 0.0045, sy, zc + 0.365 + sz), 0.0028, 0.003, steel, root, axis="X", sides=8)


def _cable_reel(root, m):
    wood_b = material("reel_wood_alt", "846239", 0.80, 0.0)
    rubber_jacket = material("reel_cable_jacket", "24272b", 0.54, 0.04)
    rubber_inner = material("reel_cable_core", "17191b", 0.82, 0.0)
    hazard_band = material("reel_cable_tape", "d99b26", 0.48, 0.05)
    copper_pin = material("reel_copper", "c4733c", 0.35, 0.86)
    zc = 0.56

    flange_mats = (m["wood"], wood_b, m["wood_dark"], m["steel"], m["steel_dark"], hazard_band)
    _cable_reel_flange(-0.305, -1.0, flange_mats, root)
    _cable_reel_flange(0.305, 1.0, flange_mats, root)

    # Hollow-bored inner wooden drum barrel & longitudinal stave ribs peeking near flanges
    barrel_profile = [
        (0.048, -0.280),
        (0.225, -0.280),
        (0.225,  0.280),
        (0.048,  0.280),
        (0.048, -0.280),
    ]
    lathe("ReelCore", barrel_profile, m["wood_dark"], root, pos=(0.0, 0.0, zc), segments=28, axis="X",
          split_angle=35.0, cap_bottom=False, cap_top=False)
    for s_idx in range(16):
        ang = s_idx * math.tau / 16.0
        ry = math.cos(ang) * 0.226
        rz = zc + math.sin(ang) * 0.226
        stave = rounded_box("DrumStave", (0.0, ry, rz), (0.556, 0.040, 0.014), m["wood"], root, bevel=0.003, segments=2)
        stave.rotation_euler.x = ang - math.pi * 0.5

    # Hollow flanged steel center axle tube & end retaining collars
    axle_profile = [
        (0.032, -0.394),
        (0.035, -0.397),
        (0.045, -0.397),
        (0.048, -0.394),
        (0.048,  0.394),
        (0.045,  0.397),
        (0.035,  0.397),
        (0.032,  0.394),
        (0.032, -0.394),
    ]
    lathe("AxlePipe", axle_profile, m["steel"], root, pos=(0.0, 0.0, zc), segments=28, axis="X",
          split_angle=35.0, cap_bottom=False, cap_top=False)
    for ax in (-0.378, 0.378):
        torus("AxleCollar", (ax, 0.0, zc), 0.050, 0.007, m["steel_dark"], root, major_seg=24, minor_seg=8, axis="X")

    # Inner coiled cable backing drum (prevents any light leaks between outer cable coils)
    core_profile = [
        (0.330, -0.264),
        (0.356, -0.258),
        (0.366, -0.240),
        (0.366,  0.240),
        (0.356,  0.258),
        (0.330,  0.264),
    ]
    lathe("CableCoreWrap", core_profile, rubber_inner, root, pos=(0.0, 0.0, zc), segments=36, axis="X", split_angle=45.0)

    # Layer 1: Full-width tightly wound thick rubber power cable coils (11.5 turns)
    r_cab = 0.0215
    pts_layer1 = []
    n1 = 276
    x1_start, x1_end = -0.244, 0.246
    turns1 = 11.5
    for idx in range(n1 + 1):
        u = idx / n1
        xx = x1_start + (x1_end - x1_start) * u
        th = u * turns1 * math.tau
        yy = 0.378 * math.cos(th)
        zz = zc + 0.378 * math.sin(th)
        pts_layer1.append((xx, yy, zz))
    sweep_tube("CableCoilsInner", pts_layer1, r_cab, rubber_jacket, root, sides=12, cap=True, smooth=True, split_angle=50.0)

    # Layer 2 + Unspooled Tail: Partial second coil layer peeling downward between flanges onto apron
    pts_layer2 = []
    n2 = 160
    x2_start, x2_end = -0.238, 0.090
    turns2 = 7.45  # ends near theta = 0.90*pi -> tangent heads forward-down (-Y, -Z) clear of drum & flange
    for idx in range(n2 + 1):
        u = idx / n2
        xx = x2_start + (x2_end - x2_start) * u
        th = u * turns2 * math.tau
        rad = 0.415 if u < 0.92 else 0.415 + 0.010 * ((u - 0.92) / 0.08)
        yy = rad * math.cos(th)
        zz = zc + rad * math.sin(th)
        pts_layer2.append((xx, yy, zz))

    # Catenary payout from inner drum gap down to concrete ground, curving gradually around front rim (zero flange clip)
    tail_ctrl = [
        pts_layer2[-1],
        (0.115, -0.460, 0.420),
        (0.148, -0.525, 0.175),
        (0.205, -0.585, 0.046),
        (0.300, -0.628, r_cab),
        (0.455, -0.618, r_cab),
        (0.645, -0.505, r_cab + 0.002),
        (0.795, -0.365, 0.035),
    ]
    tail_curve = _catmull_rom_chain(tail_ctrl, samples_per_seg=8)
    sweep_tube(
        "CableCoilsOuterAndTail",
        pts_layer2 + tail_curve[1:],
        r_cab,
        rubber_jacket,
        root,
        sides=12,
        cap=True,
        smooth=True,
        split_angle=50.0,
    )

    # Industrial heavy-duty booted shore-power plug cleanly capping the unspooled cable tail
    end_pos = tail_curve[-1]
    prev_pos = tail_curve[-4]
    dx = end_pos[0] - prev_pos[0]
    dy = end_pos[1] - prev_pos[1]
    plug_yaw = math.atan2(dy, dx)
    plug_axis = empty("CablePlug", end_pos, root)
    plug_axis.rotation_euler = (0.0, math.pi * 0.5, plug_yaw)
    # Tapered strain-relief rubber boot & collar
    boot_profile = [
        (0.0218, -0.020),
        (0.0230, -0.006),
        (0.0265,  0.008),
        (0.0320,  0.024),
        (0.0355,  0.034),
        (0.0355,  0.088),
        (0.0380,  0.094),
        (0.0380,  0.118),
        (0.0310,  0.118),
        (0.0300,  0.102),
        (0.0010,  0.102),
    ]
    lathe("CablePlugBody", boot_profile, m["rubber"], plug_axis, segments=20, split_angle=40.0)
    cylinder("PlugWarningBand", (0.0, 0.0, 0.044), 0.0365, 0.016, hazard_band, plug_axis, sides=20)
    cylinder("PlugBrassCollar", (0.0, 0.0, 0.072), 0.0365, 0.012, m["brass"], plug_axis, sides=20)
    for p_idx in range(3):
        ang = p_idx * math.tau / 3.0 + 0.35
        cylinder("PlugPin", (math.cos(ang) * 0.014, math.sin(ang) * 0.014, 0.116),
                 0.0042, 0.028, copper_pin, plug_axis, sides=10)


def _build_yard_tire(name, pos, yaw, mats, parent):
    """Build one smooth hollow utility tire with bulging sidewalls and staggered tread lugs."""
    import bmesh
    import bpy
    from mathutils import Vector

    tread_mat, sidewall_mat, groove_mat = mats
    bm = bmesh.new()

    # Closed CCW (r, z) carcass profile -> smooth hollow center, bulging sidewalls, rounded shoulders
    profile = [
        (0.176, -0.072, 2), (0.196, -0.088, 1), (0.258, -0.105, 1), (0.312, -0.106, 1),
        (0.331, -0.092, 0), (0.336, -0.066, 2), (0.337, 0.000, 2), (0.336, 0.066, 2),
        (0.331, 0.092, 0), (0.312, 0.106, 1), (0.258, 0.105, 1), (0.196, 0.088, 1),
        (0.176, 0.072, 2), (0.179, 0.036, 2), (0.180, 0.000, 2), (0.179, -0.036, 2),
    ]
    segs = 28
    n_prof = len(profile)
    rings_bm = [
        [bm.verts.new((r * math.cos(i * math.tau / segs), r * math.sin(i * math.tau / segs), z))
         for i in range(segs)]
        for r, z, _ in profile
    ]
    for p_idx in range(n_prof):
        r0 = rings_bm[p_idx]
        r1 = rings_bm[(p_idx + 1) % n_prof]
        mat_i = profile[p_idx][2]
        for i in range(segs):
            j = (i + 1) % segs
            f = bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
            f.material_index = mat_i
            f.smooth = True

    # Raised molded sidewall bead rings on upper & lower faces
    for z_sign in (-1.0, 1.0):
        maj_r, min_r = 0.236, 0.0075
        ring_segs, tube_segs = 24, 6
        t_rings = []
        for i in range(ring_segs):
            th = i * math.tau / ring_segs
            ct, st = math.cos(th), math.sin(th)
            t_rings.append([
                bm.verts.new(((maj_r + min_r * math.cos(j * math.tau / tube_segs)) * ct,
                              (maj_r + min_r * math.cos(j * math.tau / tube_segs)) * st,
                              z_sign * 0.103 + min_r * math.sin(j * math.tau / tube_segs)))
                for j in range(tube_segs)
            ])
        for i in range(ring_segs):
            r0, r1 = t_rings[i], t_rings[(i + 1) % ring_segs]
            for j in range(tube_segs):
                k = (j + 1) % tube_segs
                f = bm.faces.new((r0[j], r0[k], r1[k], r1[j]))
                f.material_index = 1
                f.smooth = True

    # Staggered 3-row chamfered industrial tread lugs (20 pitches around circumference)
    def add_lug(ang, z_off, skew, arc_len, width_z, proud=0.011):
        rad = Vector((math.cos(ang), math.sin(ang), 0.0))
        tan = Vector((-math.sin(ang), math.cos(ang), 0.0))
        side = Vector((0.0, 0.0, 1.0))
        cs, sn = math.cos(skew), math.sin(skew)
        u_dir = tan * cs + side * sn
        v_dir = -tan * sn + side * cs
        base_c = rad * 0.333 + side * z_off
        top_c = rad * (0.336 + proud) + side * z_off
        ht, hw = arc_len * 0.5, width_z * 0.5
        b_pts = [base_c - u_dir * ht - v_dir * hw, base_c + u_dir * ht - v_dir * hw,
                 base_c + u_dir * ht + v_dir * hw, base_c - u_dir * ht + v_dir * hw]
        t_pts = [top_c - u_dir * (ht * 0.78) - v_dir * (hw * 0.80),
                 top_c + u_dir * (ht * 0.78) - v_dir * (hw * 0.80),
                 top_c + u_dir * (ht * 0.78) + v_dir * (hw * 0.80),
                 top_c - u_dir * (ht * 0.78) + v_dir * (hw * 0.80)]
        bv = [bm.verts.new(p) for p in b_pts]
        tv = [bm.verts.new(p) for p in t_pts]
        bm.faces.new(tuple(tv)).material_index = 0
        for idx in range(4):
            nxt = (idx + 1) % 4
            bm.faces.new((bv[idx], bv[nxt], tv[nxt], tv[idx])).material_index = 0

    lug_pitches = 20
    for i in range(lug_pitches):
        a0 = i * math.tau / lug_pitches
        a1 = (i + 0.5) * math.tau / lug_pitches
        add_lug(a0, -0.056, -0.32, 0.068, 0.058, 0.011)
        add_lug(a1, 0.056, 0.32, 0.068, 0.058, 0.011)
        add_lug(a0 + math.tau / (lug_pitches * 4), 0.0, 0.0, 0.058, 0.036, 0.011)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    data = bpy.data.meshes.new(name)
    bm.to_mesh(data)
    bm.free()
    for mat in mats:
        data.materials.append(mat)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = pos
    obj.rotation_euler.z = yaw
    mod = obj.modifiers.new("EdgeSplit", "EDGE_SPLIT")
    mod.use_edge_angle = True
    mod.split_angle = math.radians(44.0)
    return obj


def _tyre_stack(root, m):
    tread_mat = material("TireTread", "222426", 0.88, 0.0)
    sidewall_mat = material("TireSidewall", "2c2f33", 0.72, 0.0)
    groove_mat = material("TireGroove", "141516", 0.96, 0.0)
    mats = (tread_mat, sidewall_mat, groove_mat)
    for i, (x, y, rot) in enumerate(((0.0, 0.0, 0.0), (0.028, -0.018, 0.42), (-0.018, 0.026, 1.05))):
        _build_yard_tire(f"Tire_{i}", (x, y, 0.106 + i * 0.211), rot, mats, root)


def _wheel_chocks(root, m):
    for y in (-.22, .22):
        points = [(-.16, 0), (.16, 0), (.16, .05), (-.10, .17), (-.16, .17)]
        chock = empty("Chock", (0, y, 0), root)
        chock.rotation_euler.x = math.radians(90)
        panel("ChockBody", points, -.09, .18, m["yellow"], chock)
        box("ChockBase", (0, .015, 0), (.34, .03, .20), m["rubber"], chock, .004)
        box("ChockGrip", (-.02, .10, 0), (.20, .02, .19), m["yellow_dark"], chock, .003,
            rotation=(0, 0, math.radians(-24)))
    tube("ChockRope", [(0, -.22, .14), (0, 0, .05), (0, .22, .14)], .012, m["rubber"], root, sides=6)


def _jersey_barrier(root, m):
    body = empty("BarrierBody", (0, 0, 0), root)
    rings("BarrierShell", [(0.0, .58, 2.0, .03), (.10, .58, 2.0, .03),
                           (.32, .30, 2.0, .03), (.82, .20, 2.0, .03)],
          m["concrete"], (0, 0, 0), body)
    for x in (-.128, .128):
        box("ReflectStrip", (x, 0, .55), (.015, 1.6, .10), m["white"], root, .002,
            rotation=(0, math.radians(6 if x > 0 else -6), 0))
    for y in (-.7, .7):
        box("LiftSlot", (0, y, .80), (.16, .18, .05), m["concrete_dark"], root, .004)


def _fence_sign_material():
    import bpy
    from pathlib import Path

    name = "FenceSignMat"
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")

    textures_dir = Path(__file__).resolve().parents[3] / "textures" / "world"
    albedo_p = textures_dir / "fence_sign_albedo.png"
    norm_p = textures_dir / "fence_sign_normal.png"
    orm_p = textures_dir / "fence_sign_orm.png"

    if albedo_p.exists():
        tex_a = nodes.new("ShaderNodeTexImage")
        tex_a.image = bpy.data.images.load(str(albedo_p))
        links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])

    if norm_p.exists():
        tex_n = nodes.new("ShaderNodeTexImage")
        tex_n.image = bpy.data.images.load(str(norm_p))
        tex_n.image.colorspace_settings.name = "Non-Color"
        node_n = nodes.new("ShaderNodeNormalMap")
        links.new(tex_n.outputs["Color"], node_n.inputs["Color"])
        links.new(node_n.outputs["Normal"], bsdf.inputs["Normal"])

    if orm_p.exists():
        tex_orm = nodes.new("ShaderNodeTexImage")
        tex_orm.image = bpy.data.images.load(str(orm_p))
        tex_orm.image.colorspace_settings.name = "Non-Color"
        sep = nodes.new("ShaderNodeSeparateColor")
        links.new(tex_orm.outputs["Color"], sep.inputs["Color"])
        links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    return mat


def _fence_sign(root, m):
    import bpy

    mat_sign = _fence_sign_material()
    mat_galv = m["galvanized"]
    mat_steel = m["steel_dark"]

    R = 0.30
    angles = [math.pi / 8 + i * math.pi / 4 for i in range(8)]
    verts = []
    # Front face at y = -0.008
    for a in angles:
        verts.append((R * math.cos(a), -0.008, R * math.sin(a)))
    # Back face at y = 0.002
    for a in angles:
        verts.append((R * math.cos(a), 0.002, R * math.sin(a)))

    faces = []
    # Front face at y = -0.008 (normals point -Y, forwards)
    faces.append(tuple(range(8)))
    # Back face at y = 0.002 (normals point +Y, backwards)
    faces.append(tuple(reversed(range(8, 16))))
    # 8 side quads (normals point outward)
    for i in range(8):
        nxt = (i + 1) % 8
        faces.append((i, nxt, 8 + nxt, 8 + i))

    mesh_data = bpy.data.meshes.new("SignPlate")
    mesh_data.from_pydata(verts, [], faces)
    mesh_data.update()

    mesh_data.materials.append(mat_sign)  # Slot 0
    mesh_data.materials.append(mat_galv)  # Slot 1

    for i, poly in enumerate(mesh_data.polygons):
        poly.material_index = 0 if i == 0 else 1

    # UV unwrap for the front face
    scale_uv = 0.95 / R
    uv_layer = mesh_data.uv_layers.new(name="UVMap")
    poly0 = mesh_data.polygons[0]
    for loop_idx in poly0.loop_indices:
        vert_idx = mesh_data.loops[loop_idx].vertex_index
        vx, vy, vz = verts[vert_idx]
        u = 0.5 + 0.5 * (vx * scale_uv)
        v = 0.5 + 0.5 * (vz * scale_uv)
        uv_layer.data[loop_idx].uv = (u, v)

    for poly in mesh_data.polygons[1:]:
        for loop_idx in poly.loop_indices:
            uv_layer.data[loop_idx].uv = (0.05, 0.05)

    obj_plate = bpy.data.objects.new("SignPlate", mesh_data)
    bpy.context.collection.objects.link(obj_plate)
    obj_plate.parent = root
    obj_plate["preserve_uvs"] = True

    # Carriage bolts on front face matching texture bolt locations
    for z in (0.17, -0.17):
        cylinder("CarriageBolt", (0, -0.009, z), 0.016, 0.004, mat_galv, root, axis="Y", sides=12)

    # Horizontal mounting channels on back (+Y)
    for z in (0.17, -0.17):
        box("MountChannel", (0, 0.010, z), (0.44, 0.018, 0.038), mat_galv, root, bevel=0.002)
        box("ClampBracket", (0, 0.028, z), (0.07, 0.022, 0.05), mat_steel, root, bevel=0.002)
        cylinder("ClampNut", (0, 0.042, z), 0.012, 0.016, mat_galv, root, axis="Y", sides=8)


def _grass_tuft(root, m):
    import random
    rng = random.Random(42)
    blade_mats = (m["grass_blade"], m["grass_blade"], m["grass_blade_dry"])
    for i in range(17):
        angle = rng.uniform(0, math.tau)
        lean = rng.uniform(.04, .20)
        height = rng.uniform(.14, .34) if i < 12 else rng.uniform(.08, .16)
        width = rng.uniform(.022, .038)
        base_r = rng.uniform(0, .05)
        bx, by = math.cos(angle) * base_r, math.sin(angle) * base_r
        dx, dy = math.cos(angle), math.sin(angle)
        px, py = -dy, dx
        twist = rng.uniform(-.4, .4)
        mat = blade_mats[i % 3]
        vertices, faces = [], []
        for s in range(4):
            t = s / 3
            z = height * t
            off = lean * t * t
            w = width * (1 - t * .85) / 2
            cx = bx + dx * off + px * twist * t * t
            cy = by + dy * off + py * twist * t * t
            vertices.append((cx - px * w, cy - py * w, z))
            vertices.append((cx + px * w, cy + py * w, z))
        for s in range(3):
            a = s * 2
            faces.append((a, a + 1, a + 3, a + 2))
        blade = mesh("Blade", vertices, faces, mat, (0, 0, 0), root)
        blade["merge_name"] = "Tuft"
    for mat in (m["grass_blade"], m["grass_blade_dry"]):
        mat.use_backface_culling = False


def _flagpole(root, m):
    box("Foundation", (0, 0, .11), (.86, .86, .22), m["concrete"], root, .014)
    box("FoundationCap", (0, 0, .245), (.64, .64, .05), m["concrete_dark"], root, .008)
    cylinder("BasePlate", (0, 0, .295), .235, .05, m["steel_dark"], root, sides=16)
    for x, y in ((-.17, -.17), (.17, -.17), (.17, .17), (-.17, .17)):
        cylinder("BaseBolt", (x, y, .330), .022, .030, m["steel"], root, sides=6)
    cylinder("Collar", (0, 0, .405), .125, .13, m["steel_dark"], root, sides=12)
    cylinder("Mast", (0, 0, 5.00), .085, 9.20, m["galvanized"], root, sides=12,
             upper=.045)
    cylinder("MastJoint", (0, 0, 4.55), .096, .10, m["steel_dark"], root, sides=12)
    cylinder("Truck", (0, 0, 9.66), .060, .11, m["steel_dark"], root, sides=10)
    cylinder("Pulley", (0, 0, 9.60), .045, .052, m["steel_dark"], root,
             axis="X", sides=12)
    cylinder("FinialNeck", (0, 0, 9.725), .030, .04, m["brass"], root, sides=8)
    sphere("Finial", (0, 0, 9.80), (.11, .11, .14), m["brass"], root,
           segments=12, belts=6)
    box("CleatMount", (0, .105, 1.33), (.075, .045, .16), m["steel_dark"], root, .004)
    for side in (-1, 1):
        box("CleatHorn", (side * .055, .135, 1.33), (.075, .045, .040),
            m["steel_dark"], root, .004, rotation=(0, 0, side * math.radians(22)))
    for y in (-.055, .055):
        tube("Halyard", [(0, y, 9.58), (0, y, 1.36)], .010, m["scale_white"],
             root, sides=5)
        for z in (7.52, 9.30):
            tube("HalyardSnap", [(math.cos(a * math.tau / 10) * .026,
                                  y + math.sin(a * math.tau / 10) * .026, z)
                                 for a in range(10)], .006, m["brass"], root,
                 sides=5, closed=True)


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
    bench_wood = material("Bench wood", "8F6A44", .72, 0.0)
    bench_iron = material("Bench cast iron", "2A2D2C", .56, .68)
    # Open cast-iron end frames with floor bolt plates and curved armrests.
    for x in (-.72, .72):
        # Floor runner with front/rear bolting pads leaving open air under seat.
        box("FootBar", (x, .01, .020), (.054, .46, .034), bench_iron, root, .005)
        for fy in (-.19, .20):
            box("FootPad", (x, fy, .014), (.092, .095, .026), bench_iron, root, .004)
            for bx in (-1, 1):
                cylinder("FootBolt", (x + bx * .028, fy, .030), .007, .009, m["steel"], root, sides=6)
        # Front vertical post & rear slightly angled leg + backrest spine.
        box("FrontPost", (x, .185, .285), (.046, .052, .51), bench_iron, root, .005)
        box("RearPostLower", (x, -.175, .218), (.046, .054, .40), bench_iron, root, .005)
        box("BackSpine", (x, -.215, .655), (.046, .052, .52), bench_iron, root, .005,
            rotation=(math.radians(8.5), 0, 0))
        # Open horizontal seat beam + under-seat gusset struts.
        box("SeatBeam", (x, .005, .395), (.050, .38, .042), bench_iron, root, .004)
        _smooth_airfield(tube("UnderStrutFront", [(x, .185, .28), (x, .08, .395)], .014, bench_iron, root, sides=8))
        _smooth_airfield(tube("UnderStrutRear", [(x, -.175, .28), (x, -.07, .395)], .014, bench_iron, root, sides=8))
        # Sloped cast-iron armrest sweeping smoothly from backrest post down to front post.
        _smooth_airfield(tube("Armrest", [
            (x, -.205, .605),
            (x, -.08, .585),
            (x, .10, .555),
            (x, .20, .540),
        ], .027, bench_iron, root, sides=10))
        box("ArmCap", (x, .195, .540), (.052, .058, .034), bench_iron, root, .006)
    # Cross stretcher tying the two iron end frames together behind the rear legs.
    _smooth_airfield(tube("CrossTie", [(-.72, -.175, .17), (.72, -.175, .17)], .013, bench_iron, root, sides=10))

    # Chamfered weathered oak seat & backrest planks with carriage bolts.
    for y in (-.135, .012, .162):
        box("SeatSlat", (0, y, .436), (1.72, .122, .040), bench_wood, root, .006)
        for bx in (-.72, .72):
            for by in (y - .03, y + .03):
                cylinder("CarriageBolt", (bx, by, .458), .007, .005, m["steel_dark"], root, sides=8)
    for z, y in ((.655, -.245), (.805, -.267)):
        box("BackSlat", (0, y, z), (1.72, .040, .118), bench_wood, root, .006,
            rotation=(math.radians(8.5), 0, 0))
        for bx in (-.72, .72):
            for bz in (z - .028, z + .028):
                cylinder("BackBolt", (bx, y - .022, bz), .007, .005, m["steel_dark"], root, axis="Y", sides=8)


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
    downpipe_mat = material("Downpipe metal", "9A9E9E", .42, .80)
    box("Fascia", (0, .02, 4.08), (4.0, .05, .24), downpipe_mat, root, .006)
    box("FasciaLip", (0, .02, 3.96), (4.0, .06, .04), m["steel_dark"], root, .004)
    _smooth_airfield(cylinder("Gutter", (0, .14, 3.98), .065, 3.98, downpipe_mat, root, axis="X", sides=18))
    for x in (-1.8, -.6, .6, 1.8):
        box("GutterBracket", (x, .095, 3.99), (.04, .12, .08), m["steel_dark"], root, .003)
        box("FasciaBolt", (x, .05, 4.08), (.06, .02, .06), m["steel_dark"], root, 0)
    return downpipe_mat


def _hangar_trim_mirror(root, m):
    downpipe_mat = _hangar_trim(root, m)
    _smooth_airfield(cylinder("HopperOutlet", (1.82, .14, 3.91), .088, .12, downpipe_mat, root, upper=.105, sides=18))
    _smooth_airfield(tube("DownPipe", [(1.82, .14, 3.86), (1.82, .16, 3.74), (1.82, .14, .42),
                                       (1.88, .26, .30), (1.94, .42, .12)],
                          .052, downpipe_mat, root, sides=20))
    for z in (.7, 1.7, 2.7, 3.5):
        _smooth_airfield(cylinder("PipeCollar", (1.82, .14, z), .058, .038, m["steel_dark"], root, sides=20))
        box("PipeStrap", (1.82, .082, z), (.125, .048, .036), m["steel_dark"], root, .003)
    box("PipeShoe", (1.94, .44, .06), (.24, .30, .12), m["concrete"], root, .010)


def _hangar_roof_ladder(root, m):
    for x in (-.24, .24):
        tube("LadderRail", [(x, .28, .20), (x, .28, 4.85), (x, .06, 5.18)],
             .028, m["galvanized"], root, sides=6)
    for i in range(11):
        z = .45 + i * .42
        tube("Rung", [(-.24, .28, z), (.24, .28, z)], .018, m["galvanized"], root, sides=6)
    for z in (.75, 2.25, 3.65):
        for x in (-.24, .24):
            box("Standoff", (x, .14, z), (.045, .28, .045), m["steel_dark"], root, .003)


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
    for x in (-3.5, 3.5):
        box("GuideRail", (x, -.17, 2.10), (.12, .12, 4.16), m["galvanized"], root, .004)
    box("DoorHandle", (-2.95, -.09, 1.05), (.10, .05, .34), m["dark"], root, .004)
    box("WarningBoard", (2.55, -.075, 2.4), (.55, .02, .40), m["yellow"], root, .006)
    box("WarningStripe", (2.55, -.09, 2.55), (.42, .01, .05), m["dark"], root, 0,
        rotation=(0, math.radians(-18), 0))
    box("WarningStripe", (2.55, -.09, 2.25), (.42, .01, .05), m["dark"], root, 0,
        rotation=(0, math.radians(18), 0))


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
    for x in (-.11, .11):
        cylinder("GuardPost", (x, 0, 1.16), .014, .13, m["steel_dark"], root, sides=8)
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
    "flagpole": _flagpole,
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
    "cable_reel": _cable_reel,
    "tyre_stack": _tyre_stack,
    "wheel_chocks": _wheel_chocks,
    "jersey_barrier": _jersey_barrier,
    "fence_sign": _fence_sign,
    "grass_tuft": _grass_tuft,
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
