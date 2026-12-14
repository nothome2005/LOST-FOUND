"""Terminal 04 modular baggage platform. Dimensions in mm, rear at -Y."""
from pathlib import Path
from math import pi, sin, cos
from random import Random
import sys
import bpy

source = Path(__file__).resolve()
sys.dont_write_bytecode = True
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
from modeling import build_asset, material, box, cylinder, outline, mesh, tube, paint_group, empty

Q = pi / 2
signs = (-1, 1)
BAY_HALF = 324.0  # 648 mm modular center bay (18 * 36 mm checker pitch)


def m(p):
    return tuple(v / 1000 for v in p)


def build(root):
    gold = material("Apron enamel", "E7A232", .48, .19)
    amber = material("Ochre primer", "AD5B20", .58, .2)
    iron = material("Gunmetal", "505858", .46, .58)
    alloy = material("Zinc", "A7A795", .37, .63)
    steel = material("Pressed steel", "767974", .51, .48)
    black = material("Graphite", "252624", .68)
    rubber = material("Tire", "363432", .83)
    cream = material("Ivory", "F6E3B1")
    red = material("Vermilion", "C04022")
    green = material("Dispatch green", "254945")
    board = material("Hardboard", "74452C")
    paint_group("Dispatch ink", [black, rubber, cream, red, green, board], .73)
    paint_group("Worn metal", [iron, alloy, steel], .45)
    bpy.data.materials["Worn metal"].node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .54
    paint_group("Safety enamel", [gold, amber], .48)

    rear_sec = empty("RearSection", (0, 0, 0), root)
    mid_bay = empty("MidBay", (0, 0, 0), root)
    front_sec = empty("FrontSection", (0, 0, 0), root)

    def block(name, p, dims, mat, parent, bevel=1, rot=(0, 0, 0)):
        return box(name, m(p), m(dims), mat, parent, bevel / 1000, rot)

    def rod(name, p, r, length, mat, parent, axis="Z", n=12):
        o = cylinder(name, m(p), r / 1000, length / 1000, mat, parent, sides=n, axis=axis)
        if n >= 10:
            for f in list(o.data.polygons)[2:]:
                f.use_smooth = True
        return o

    def print_line(text, p, w, h, mat, parent, angle=0):
        font = bpy.data.curves.new(text, "FONT")
        font.body = text
        font.align_x = font.align_y = "CENTER"
        font.resolution_u = 3
        bold = Path("C:/Windows/Fonts/ARIALNB.TTF")
        if bold.exists():
            font.font = bpy.data.fonts.load(str(bold), check_existing=True)
        o = bpy.data.objects.new(text, font)
        bpy.context.collection.objects.link(o)
        bpy.context.view_layer.update()
        data = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        bpy.data.objects.remove(o, do_unlink=True)
        o = bpy.data.objects.new(text, data)
        bpy.context.collection.objects.link(o)
        data.materials.append(mat)
        o.parent = parent
        for dim, size in enumerate((w, h)):
            coords = [v.co[dim] for v in data.vertices]
            mid = (max(coords) + min(coords)) / 2
            for v in data.vertices:
                v.co[dim] = (v.co[dim] - mid) * size / 1000 / (max(coords) - min(coords))
        o.location = m(p)
        o.rotation_euler = (Q, 0, angle)

    def patch(name, points, mat, parent):
        mesh(name, [m(p) for p in points], [tuple(range(len(points)))], mat, (0, 0, 0), parent)

    def bent(name, path, radius, mat, rotation, pos, parent, loop=False):
        if loop:
            points = []
            for a, b in zip(path, path[1:] + path[:1]):
                points.append(a)
                if max(abs(x - y) for x, y in zip(a, b)) > 60:
                    for dist in (8, -8):
                        points.append(tuple(v + dist * (y - x) / max(abs(y - x), 1)
                                            for v, x, y in zip(a if dist > 0 else b, a, b)))
            path = points
        o = tube(name, [m((x, y, 0)) for x, y in path], radius / 1000, mat, parent, sides=12, closed=loop)
        o.rotation_euler = rotation
        o.location = m(pos)
        for f in o.data.polygons:
            f.use_smooth = len(f.vertices) == 4

    def arch(width, base, top, r):
        half = [(-width, base), (-width, top - r - 12)]
        half += [(-width + r - r * cos(i * Q / 6), top - r + r * sin(i * Q / 6)) for i in range(7)]
        half.append((-width + r + 12, top))
        return half + [(-x, z) for x, z in reversed(half)]

    def chassis_profile(w, y0, y1, r_neg, r_pos, steps=3):
        hw = w / 2
        pts = []
        # +X/+Y quadrant (corner 0)
        if r_pos > 0:
            for step in range(steps + 1):
                a = step / steps * Q
                pts.append((hw - r_pos + cos(a) * r_pos, y1 - r_pos + sin(a) * r_pos))
        else:
            pts.append((hw, y1))
        # -X/+Y quadrant (corner 1)
        if r_pos > 0:
            for step in range(steps + 1):
                a = Q + step / steps * Q
                pts.append((-hw + r_pos + cos(a) * r_pos, y1 - r_pos + sin(a) * r_pos))
        else:
            pts.append((-hw, y1))
        # -X/-Y quadrant (corner 2)
        if r_neg > 0:
            for step in range(steps + 1):
                a = 2 * Q + step / steps * Q
                pts.append((-hw + r_neg + cos(a) * r_neg, y0 + r_neg + sin(a) * r_neg))
        else:
            pts.append((-hw, y0))
        # +X/-Y quadrant (corner 3)
        if r_neg > 0:
            for step in range(steps + 1):
                a = 3 * Q + step / steps * Q
                pts.append((hw - r_neg + cos(a) * r_neg, y0 + r_neg + sin(a) * r_neg))
        else:
            pts.append((hw, y0))
        return pts

    def chassis_segment(name, y0, y1, r_neg, r_pos, mat, parent):
        rings_def = [
            (161, 748, y0 + 6, y1 - 6, max(0, r_neg - 6), max(0, r_pos - 6)),
            (167, 760, y0, y1, r_neg, r_pos),
            (215, 760, y0, y1, r_neg, r_pos),
            (221, 748, y0 + 6, y1 - 6, max(0, r_neg - 6), max(0, r_pos - 6)),
        ]
        # Keep splice ends perfectly flush at ±BAY_HALF.
        fixed = []
        for z, w, ry0, ry1, rn, rp in rings_def:
            fy0 = y0 if r_neg == 0 else ry0
            fy1 = y1 if r_pos == 0 else ry1
            fixed.append((z, w, fy0, fy1, rn, rp))
        verts = []
        counts = []
        for z, w, fy0, fy1, rn, rp in fixed:
            prof = chassis_profile(w, fy0, fy1, rn, rp)
            counts.append(len(prof))
            verts.extend(m((x, y, z)) for x, y in prof)
        c = counts[0]
        faces = [tuple(reversed(range(c)))]
        for start in range(0, len(verts) - c, c):
            for i in range(c):
                a, b = start + i, start + (i + 1) % c
                faces.append((a, b, b + c, a + c))
        faces.append(tuple(range(len(verts) - c, len(verts))))
        mesh(name, verts, faces, mat, (0, 0, 0), parent)

    def add_checker(j_indices, parent):
        verts, faces = [], []
        for i in range(-8, 9):
            for j_raw in j_indices:
                j = j_raw + 0.5
                a = (-1) ** (i + j_raw) * Q / 2
                k = len(verts)
                for u, v, z in [(-18, 0, 227.9), (0, -4, 227.9), (18, 0, 227.9), (0, 4, 227.9), (-9, 0, 230), (9, 0, 230)]:
                    verts.append(m((i * 36 + u * cos(a) - v * sin(a), j * 36 + v * cos(a) + u * sin(a), z)))
                faces.extend(tuple(k + t for t in f) for f in [(0, 1, 4), (4, 1, 5), (1, 2, 5), (5, 2, 3), (4, 5, 3), (0, 4, 3)])
        mesh("Checker plate", verts, faces, steel, (0, 0, 0), parent)

    def add_gate_panel(y_start, y_end, parent, hinge_ys, wire_ys):
        mid_y = (y_start + y_end) / 2
        length = y_end - y_start
        for s in signs:
            bent("Gate", [(u * 1000, v * 1000) for u, v in outline(length / 1000, .221, .023, 5)], 10, steel,
                 (Q, 0, Q), (s * 347, mid_y, 349), parent)
            for wy in wire_ys:
                rod("Wire", (s * 347, wy, 349), 3, 218, iron, parent, n=6)
            for z in (294, 349, 404):
                rod("Wire", (s * 351, mid_y, z), 3, length - 5, iron, parent, "Y", 6)
            for hy in hinge_ys:
                block("Hinge", (s * 347, hy, 235), (31, 56, 30), gold, parent, 3)

    def add_caster(s, t, parent, wheel_name):
        x, y = s * 272, t * 524
        rod("Swivel", (x, y, 143), 43, 16, steel, parent, n=20)
        rod("Race", (x, y, 134), 37, 8, black, parent, n=20)
        block("Crown", (x, y, 131), (80, 78, 9), alloy, parent, 2)
        cy = y - 24
        for d in signs:
            block("Fork", (x + d * 30, cy + 13, 96), (9, 43, 80), steel, parent, 4, (-.38, 0, 0))
        if t < 0:
            block("Brake arm", (x, cy - 44, 126), (76, 67, 8), iron, parent, 2, (.14, 0, 0))
            block("Pedal", (x, cy - 87, 120), (74, 36, 9), red, parent, 2)
            for j in range(3):
                block("Tread", (x, cy - 95 + j * 8, 125), (62, 4, 2), black, parent, .5)

        # Separate wheel node centered on its axle for spinning in Godot.
        wheel_empty = empty(wheel_name, m((x, cy, 64)), parent)
        for r, w, mat in [(64, 32, rubber), (61, 40, black), (48, 42, steel), (41, 44, iron),
                          (36, 46, alloy), (21, 48, iron), (14, 69, black), (10, 80, alloy)]:
            rod("Wheel", (0, 0, 0), r, w, mat, wheel_empty, "X", 32 if r > 21 else 6)
        for d in signs:
            for j in range(6):
                rod("Hub bolt", (d * 24, 29 * cos(j * pi / 3), 29 * sin(j * pi / 3)),
                    3, 3, iron, wheel_empty, "X", 6)

    rng = Random(407)

    # =========================================================================
    # 1. MID BAY (y = -324 .. +324 mm, 648 mm long)
    # =========================================================================
    chassis_segment("ChassisMid", -BAY_HALF, BAY_HALF, 0, 0, gold, mid_bay)
    block("SealMid", (0, 0, 221), (662, 648, 6), black, mid_bay, 2)
    block("BedMid", (0, 0, 225), (650, 648, 6), iron, mid_bay, 2)
    add_checker(range(-9, 9), mid_bay)
    block("CrossmemberMid", (0, 0, 154), (495, 45, 18), iron, mid_bay, 3)

    for s in signs:
        block("LongeronMid", (s * 272, 0, 154), (54, 648, 18), iron, mid_bay, 3)
        print_line("MAX 250 KG", (381 * s, 0, 191), 213, 27, black, mid_bay, s * Q)
        # Splice brackets at modular joints on both ends of MidBay.
        for ty in (-312, 312):
            block("SplicePlate", (s * 375, ty, 191), (10, 24, 42), alloy, mid_bay, 2)
        for t in signs:
            for j in range(3):
                y = t * (195 + j * 48)
                patch("ChevronMid", [(380.5 * s, y + s * u, z) for u, z in [(-22, 171), (2, 171), (22, 211), (-2, 211)]],
                      black, mid_bay)
        for j in range(26):
            y = rng.uniform(-300, 300)
            z = rng.choice([169, 213]) + rng.uniform(-2, 2)
            w = rng.uniform(2, 18)
            patch("ScuffMid", [(380.25 * s, y + s * u, z + v) for u, v in [(-w, 0), (w * .2, -1.6), (w, 0), (0, 2.1)]],
                  rng.choice([amber, steel, amber]), mid_bay)
        for j in range(22):
            y = rng.uniform(-310, 310)
            w = rng.uniform(3, 22)
            patch("LipWearMid", [(s * (369 + u), y + s * v, 221.25) for u, v in
                                 [(-4, 0), (1, -w), (4, 0), (2, w * .7), (0, w)]],
                  rng.choice([amber, steel]), mid_bay)

    add_gate_panel(-312, 312, mid_bay, (-180, 180), [j * 60 for j in range(-4, 5)])

    # =========================================================================
    # 2. REAR SECTION (y = -660 .. -324 mm + push handle to -758 mm)
    # =========================================================================
    chassis_segment("ChassisRear", -660, -BAY_HALF, 33, 0, gold, rear_sec)
    block("SealRear", (0, -467, 221), (662, 286, 6), black, rear_sec, 2)
    block("BedRear", (0, -464, 225), (650, 280, 6), iron, rear_sec, 2)
    add_checker(range(-16, -9), rear_sec)
    block("CrossmemberRear", (0, -340, 154), (495, 45, 18), iron, rear_sec, 3)
    print_line("BAGGAGE   /   T04", (0, -661, 191), 337, 31, black, rear_sec, 0)

    for s in signs:
        block("LongeronRear", (s * 272, -452, 154), (54, 256, 18), iron, rear_sec, 3)
        block("RubRailRear", (s * 378, -567, 191), (20, 135, 46), black, rear_sec, 6)
        block("EndPadRear", (s * 280, -658, 191), (138, 20, 46), black, rear_sec, 6)
        for d in signs:
            rod("RivetR1", (s * 388, -567 + d * 48, 191), 6, 3, steel, rear_sec, "X", 8)
            rod("RivetR2", (s * 280 + d * 48, -668, 191), 6, 3, steel, rear_sec, "Y", 8)
        block("ReflectorRear", (s * 280, -669, 191), (67, 3, 19), red, rear_sec, 1)
        for j in range(2):
            y = -(400 + j * 53)
            patch("ChevronRear", [(380.5 * s, y + s * u, z) for u, z in [(-25, 171), (2, 171), (25, 211), (-2, 211)]],
                  black, rear_sec)
        for j in range(14):
            y = rng.uniform(-490, -335)
            z = rng.choice([169, 213]) + rng.uniform(-2, 2)
            w = rng.uniform(2, 16)
            patch("ScuffRear", [(380.25 * s, y + s * u, z + v) for u, v in [(-w, 0), (w * .2, -1.6), (w, 0), (0, 2.1)]],
                  rng.choice([amber, steel, amber]), rear_sec)

        # Corner socket & keeper
        x, y = s * 347, -625
        block("KeeperRear", (s * 347, -606, 437), (41, 64, 39), gold, rear_sec, 4)
        rod("CatchRear", (s * 369, -590, 437), 7, 6, iron, rear_sec, "X", 6)
        rod("FootRear", (x, y, 226), 25, 12, amber, rear_sec)
        rod("SocketRear", (x, y, 251), 20, 43, iron, rear_sec)
        rod("CollarRear", (x, y, 271), 22, 9, alloy, rear_sec)
        rod("TapeRear", (x, y, 592), 17.6, 88, cream, rear_sec)
        for z in (558, 626):
            rod("BandRear", (x, y, z), 18, 10, red, rear_sec)

        # Rear push grips & welds
        rod("Grip", (s * 170, -758, 908), 22, 142, rubber, rear_sec, "X", 20)
        for j in range(-5, 6):
            rod("Knurl", (s * 170 + j * 12, -758, 908), 23, 5, black, rear_sec, "X", 16)
        for t in signs:
            rod("Ferrule", (s * 170 + t * 70, -758, 908), 25, 10, black, rear_sec, "X", 16)
        rod("Weld", (s * 347, -639, 908), 20, 17, amber, rear_sec, "Y")
        for j in range(40):
            z = rng.choice((rng.uniform(275, 346), rng.uniform(740, 818), rng.uniform(451, 538)))
            a = rng.uniform(0, pi * 2)
            h = rng.uniform(2, 11)
            points = [(s * 347 + 17.7 * cos(a + u), -625 + 17.7 * sin(a + u), z + v)
                      for u, v in [(0, -h), (.16, -h * .3), (.08, h), (-.13, h * .35), (-.19, 0)]]
            patch("PaintChip", points, rng.choice([amber, steel, iron]), rear_sec)

        add_caster(s, -1, rear_sec, "WheelRL" if s < 0 else "WheelRR")

    add_gate_panel(-600, -334, rear_sec, (-465,), [-549, -488, -427, -366])

    # Rear headboard & push bar
    bent("HeadboardRear", arch(347, 222, 995, 75), 17, gold, (Q, 0, 0), (0, -625, 0), rear_sec)
    for z in (318, 995 - 171):
        rod("CrossrailRear", (0, -625, z), 14, 694, gold, rear_sec, "X")
    for x in (-170, 0, 170):
        rod("StayRear", (x, -625, (995 + 147) / 2), 11, 995 - 489, gold, rear_sec)
    bent("PushBar", arch(347, 625, 758, 79), 17, gold, (pi, 0, 0), (0, 0, 908), rear_sec)
    rod("Sleeve", (0, -758, 908), 18, 200, iron, rear_sec, "X")

    # Rear manifest clipboard
    block("Clipboard", (69, -652, 735), (202, 10, 243), board, rear_sec, 4)
    block("CarbonCopy", (71, -659, 731), (180, 3, 211), cream, rear_sec, 1, (0, .044, 0))
    block("Manifest", (69, -662, 731), (181, 2, 211), cream, rear_sec, .6)
    block("Header", (69, -664, 784), (165, 1, 36), green, rear_sec, 0)
    print_line("TERMINAL 04", (69, -665, 784), 134, 21, cream, rear_sec)
    print_line("BAGGAGE   CONTROL", (69, -664, 752), 139, 10, black, rear_sec)
    for j in range(7):
        block("Rule", (69, -664, 737 - j * 15), (160, 1, 1), iron, rear_sec, 0)
        if j < 5:
            block("Record", (26, -664, 730 - j * 15), (rng.randint(28, 70), 1, 3), iron, rear_sec, 0)
    for x in (73, 116):
        block("Column", (x, -664, 692), (1, 1, 90), iron, rear_sec, 0)
    block("Stamp", (112, -666, 661), (63, 2, 30), red, rear_sec, 0)
    print_line("04-17", (112, -668, 661), 52, 17, cream, rear_sec)
    block("Clip", (69, -669, 831), (97, 13, 34), alloy, rear_sec, 3)
    rod("Spring", (69, -674, 848), 8, 94, iron, rear_sec, "X")
    for x in (36, 102):
        rod("Stud", (x, -676, 829), 4, 3, iron, rear_sec, "Y", 8)
        block("Bracket", (x, -641, 822), (13, 28, 12), steel, rear_sec, 1)

    # =========================================================================
    # 3. FRONT SECTION (y = +324 .. +660 mm)
    # =========================================================================
    chassis_segment("ChassisFront", BAY_HALF, 660, 0, 33, gold, front_sec)
    block("SealFront", (0, 467, 221), (662, 286, 6), black, front_sec, 2)
    block("BedFront", (0, 464, 225), (650, 280, 6), iron, front_sec, 2)
    add_checker(range(9, 16), front_sec)
    block("CrossmemberFront", (0, 340, 154), (495, 45, 18), iron, front_sec, 3)
    print_line("BAGGAGE   /   T04", (0, 661, 191), 337, 31, black, front_sec, 2 * Q)

    for s in signs:
        block("LongeronFront", (s * 272, 452, 154), (54, 256, 18), iron, front_sec, 3)
        block("RubRailFront", (s * 378, 567, 191), (20, 135, 46), black, front_sec, 6)
        block("EndPadFront", (s * 280, 658, 191), (138, 20, 46), black, front_sec, 6)
        for d in signs:
            rod("RivetF1", (s * 388, 567 + d * 48, 191), 6, 3, steel, front_sec, "X", 8)
            rod("RivetF2", (s * 280 + d * 48, 668, 191), 6, 3, steel, front_sec, "Y", 8)
        block("ReflectorFront", (s * 280, 669, 191), (67, 3, 19), cream, front_sec, 1)
        for j in range(2):
            y = 400 + j * 53
            patch("ChevronFront", [(380.5 * s, y + s * u, z) for u, z in [(-25, 171), (2, 171), (25, 211), (-2, 211)]],
                  black, front_sec)
        for j in range(14):
            y = rng.uniform(335, 490)
            z = rng.choice([169, 213]) + rng.uniform(-2, 2)
            w = rng.uniform(2, 16)
            patch("ScuffFront", [(380.25 * s, y + s * u, z + v) for u, v in [(-w, 0), (w * .2, -1.6), (w, 0), (0, 2.1)]],
                  rng.choice([amber, steel, amber]), front_sec)

        x, y = s * 347, 625
        block("KeeperFront", (s * 347, 606, 437), (41, 64, 39), gold, front_sec, 4)
        rod("CatchFront", (s * 369, 590, 437), 7, 6, iron, front_sec, "X", 6)
        rod("FootFront", (x, y, 226), 25, 12, amber, front_sec)
        rod("SocketFront", (x, y, 251), 20, 43, iron, front_sec)
        rod("CollarFront", (x, y, 271), 22, 9, alloy, front_sec)
        rod("TapeFront", (x, y, 592), 17.6, 88, gold, front_sec)
        for z in (558, 626):
            rod("BandFront", (x, y, z), 18, 10, black, front_sec)

        rod("IDBand", (s * 189, 625, 910), 17.6, 103, gold, front_sec, "X")
        for j in (-1, 0, 1):
            rod("BlackStripe", (s * 189 + j * 32, 625, 910), 18, 14, black, front_sec, "X")

        add_caster(s, 1, front_sec, "WheelFL" if s < 0 else "WheelFR")

    add_gate_panel(334, 600, front_sec, (465,), [366, 427, 488, 549])

    # Front headboard
    bent("HeadboardFront", arch(347, 222, 910, 75), 17, iron, (Q, 0, 0), (0, 625, 0), front_sec)
    for z in (318, 910 - 171):
        rod("CrossrailFront", (0, 625, z), 14, 694, iron, front_sec, "X")
    for x in (-170, 0, 170):
        rod("StayFront", (x, 625, (910 + 147) / 2), 11, 910 - 489, iron, front_sec)


build_asset(source, build)
