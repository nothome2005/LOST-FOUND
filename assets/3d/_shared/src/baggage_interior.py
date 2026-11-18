"""Lining, dividers and opening motions for the five baggage bodies."""

import math
from mathutils import Matrix, Vector

from modeling import box, cylinder, empty, material, rings, tube


def _pad(name, parent, x, y, z, width, depth, accent, height=.011):
    radius = min(width, depth) * .14
    return rings(name, [(0, width, depth, radius),
                        (height, width - .009, depth - .009, radius * .83)],
                 accent, (x, y, z), parent)


def _seam(name, parent, a, b, ink):
    tube(name, [a, b], .00125, ink, parent, sides=5)


def _pocket(parent, x, y, z, w, d, body, rim, *, inside_lid=False):
    sign = -1 if inside_lid else 1
    pocket = rings("PocketPanel",
                   [(0, w, d, .018), (.012, w - .012, d - .010, .016)],
                   body, (x, y, z), parent, direction=sign)
    front = y + d * .30
    tube("PocketBinding", [(x - w * .447, front - .006, z + sign * .010),
                           (x - w * .37, front, z + sign * .013),
                           (x + w * .37, front, z + sign * .013),
                           (x + w * .447, front - .006, z + sign * .010)],
         .0026, rim, parent)
    return pocket


def _duck(interior, lid, w, d, h, lining, trim):
    quilt = material("Dusty rose padding", "A97084")
    seam = material("Pink lining thread", "DF9EAE")
    powder = material("Pink pocket binding", "D6A1AD")
    _pad("PaddedBase", interior, 0, 0, .001, w * .79, d * .69, quilt)
    for x in (-.102, -.051, 0, .051, .102):
        _seam("StitchedChannel", interior, (x, -d * .292, .0125),
              (x, d * .292, .0125), seam)
    for x in (-w * .31, w * .31):
        tube("ElasticLoop", [(x - .022, d * .275, .016), (x - .015, d * .251, .041),
                             (x + .018, d * .252, .041), (x + .022, d * .273, .016)],
             .0045, powder, interior, sides=5)
    _pocket(lid, 0, d * .45, h - .015, w * .68, d * .44, quilt, seam, inside_lid=True)
    lip = empty("SoftLip", (0, d * .66, h - .019), lid)
    _pad("FoldedPocketLip", lip, 0, .020, -.014, w * .67, .055, powder, .009)
    box("FabricLabel", (-w * .22, d * .40, h - .031), (.049, .028, .002), powder, lid, .002)
    return lip


def _duffel(interior, lid, front, w, d, h, lining, trim):
    canvas = material("Canvas lining", "668477")
    seams = material("Sage lining thread", "9BAE94")
    _pad("CanvasFloor", interior, 0, 0, .002, w * .76, d * .65, canvas, .009)
    for y in (-.069, 0, .069):
        _seam("LongitudinalSeam", interior, (-w * .345, y, .012),
              (w * .345, y, .012), seams)
    for side in (-1, 1):
        x = side * w * .336
        box("EndPocket", (x, 0, .065), (.081, d * .53, .130), lining, interior, .015)
        tube("ElasticPocketMouth", [(x - .041, -d * .23, .124),
                                   (x, -d * .26, .136), (x + .041, -d * .22, .124)],
             .004, seams, interior)
    for cover, y in ((lid, d * .25), (front, -d * .25)):
        _pocket(cover, 0, y, h - .015, w * .67, d * .28, canvas, seams, inside_lid=True)


def _metal(interior, lid, w, d, h, lining, trim):
    foam = material("Cut foam", "364552", .98)
    rails = material("Foam bevels", "52616D", .98)
    for y in (-d * .205, d * .205):
        _pad("FoamInsert", interior, 0, y, .001, w * .81, d * .38, foam, .012)
    for x in (-w * .355, w * .355):
        box("SideCushion", (x, 0, .031), (.044, d * .68, .049), rails, interior, .006)
    for x in (-w * .225, w * .225):
        box("DividerGroove", (x, 0, .014), (.007, d * .62, .002), rails, interior, .001)
    _pocket(lid, 0, d * .50, h - .013, w * .84, d * .75, foam, rails, inside_lid=True)
    for row in range(4):
        for col in range(8):
            x = (col - 3.5) * w * .093
            y = d * (.26 + row * .155)
            foam_tip = cylinder("CrushFoam", (x, y, h - .034), .019, .021, foam, lid, sides=6, upper=.007)
            foam_tip.rotation_euler.x = math.pi


def _quilt(parent, center, width, depth, z, mat):
    half_w, half_d = width / 2, depth / 2
    for step in (-3, -2, -1, 0, 1, 2, 3):
        m = step * .25
        spread = 1 - abs(m)
        x0, x1 = -(spread + m) * half_w + half_w * m, (spread + m) * half_w + half_w * m
        if m < 0:
            x0, x1 = -half_w, half_w * (1 + 2 * m)
        else:
            x0, x1 = half_w * (-1 + 2 * m), half_w
        v0, v1 = -half_d + max(-m, 0) * depth, half_d - max(m, 0) * depth
        _seam("QuiltStitch", parent, (x0, center + v0, z), (x1, center + v1, z), mat)
        _seam("QuiltStitch", parent, (-x0, center + v0, z), (-x1, center + v1, z), mat)


def _trunk(interior, lid, w, d, h, lining, trim):
    wool = material("Warm trunk felt", "9D805E")
    thread = material("Golden trunk thread", "BF9B70")
    brass = material("Brass lining fasteners", "CFA46C", .45, .52)
    _pad("FeltBase", interior, 0, 0, .001, w * .82, d * .71, wool)
    _quilt(interior, 0, w * .74, d * .61, .0128, thread)
    for side in (-1, 1):
        x = side * w * .395
        box("InteriorWoodRail", (x, 0, .042), (.025, d * .72, .061), trim, interior, .004)
        for y in (-d * .32, -d * .11, d * .11, d * .32):
            cylinder("LiningStud", (x - side * .014, y, .054), .0075, .004, brass, interior,
                     sides=8, axis="X")
    _pocket(lid, 0, d * .47, h - .016, w * .70, d * .49, wool, thread, inside_lid=True)
    box("PocketClosure", (0, d * .61, h - .033), (.049, .050, .005), trim, lid, .004)
    cylinder("PocketSnap", (0, d * .605, h - .037), .011, .004, brass, lid, sides=10)


def _spinner(interior, lid, w, d, h, lining, trim):
    nylon = material("Gray nylon", "768896")
    webbing = material("Gray pack belts", "5C7084")
    binding = material("Divider binding", "A6B5BA")
    _pad("PaddedTrolleyBase", interior, 0, 0, .001, w * .76, d * .78, nylon, .009)
    for x in (-.077, .077):
        box("InnerTrolleyChannel", (x, 0, .018), (.019, d * .74, .028), lining, interior, .004)
    for side in (-1, 1):
        tube("PackingStrap", [(-side * w * .33, -d * .31, .016),
                             (-side * w * .26, -d * .24, .029),
                             (side * w * .26, d * .24, .029),
                             (side * w * .33, d * .31, .016)], .0085,
             webbing, interior, sides=4)
    box("HarnessBuckle", (0, 0, .032), (.035, .048, .014), trim, interior, .004)
    divider = empty("PackingDivider", (-w * .325, d / 2, h * .29), lid)
    _pad("DividerPanel", divider, w * .325, 0, 0, w * .665, d * .76, nylon, .009)
    _pocket(divider, w * .325, 0, -.001, w * .475, d * .48, lining, binding, inside_lid=True)
    tube("DividerTape", [(w * .645, -d * .343, 0), (w * .656, d * .304, 0),
                         (w * .596, d * .369, 0)], .0032, binding, divider)
    return divider


def _bake_track(obj, keys, prop="rotation_euler"):
    for frame, value in keys:
        setattr(obj, prop, value)
        obj.keyframe_insert(data_path=prop, frame=frame)


def _rotations(obj, keys):
    _bake_track(obj, [(frame, tuple(math.radians(axis) for axis in euler)) for frame, euler in keys])


def _as_open_clip(*objects):
    for obj in objects:
        animation = obj.animation_data
        action = animation.action
        track = animation.nla_tracks.new()
        track.name = "Open"
        track.strips.new(action.name, 1, action)
        animation.action = None


def _support_arms(interior, kind, w, d, base, hinge, keys, trim):
    metal = kind == "metal_case"
    rod = material("Strut piston", "8DA6B2", .44, .51) if metal else trim
    arms = []
    for side in (-1, 1):
        x = w * .404 * side
        arm = empty(("GasStrut" if metal else "LidBrace") + ("Right" if side > 0 else ""),
                    (x, -d * .196, base * .43), interior)
        if metal:
            cylinder("Cylinder", (0, 0, .028), .0076, .056, trim, arm, sides=8)
            cylinder("Piston", (0, 0, .073), .0044, .054, rod, arm, sides=8)
        else:
            box("StayStrap", (0, 0, .051), (.019, .0045, .102), rod, arm, .002)
        rotations, lengths = [], []
        arm_base = interior.location + arm.location
        for frame, pose in keys:
            angle = math.radians(pose[0])
            target = hinge.location + Matrix.Rotation(angle, 3, "X") @ Vector((x, d * .37, .008))
            segment = target - arm_base
            rotations.append((frame, (math.atan2(-segment.y, segment.z), 0, 0)))
            lengths.append((frame, (1, 1, segment.length / .101)))
        _bake_track(arm, rotations)
        _bake_track(arm, lengths, "scale")
        arms.append(arm)
    return arms


def build_interior_and_open(kind, interior, hinge, lid, front, w, d, base, h, lining, trim):
    if kind == "duck_bag":
        lip = _duck(interior, lid, w, d, h, lining, trim)
        _rotations(hinge, [(1, (0, 0, 0)), (7, (12, 1, 0)), (15, (97, -2, 2)),
                           (23, (133, 2, -2)), (30, (124, 0, 0))])
        _rotations(lip, [(1, (0, 0, 0)), (12, (-21, 0, 0)), (23, (12, 0, 0)), (30, (-9, 0, 0))])
        _as_open_clip(hinge, lip)
        return 30
    if kind == "travel_duffel":
        _duffel(interior, lid, front, w, d, h, lining, trim)
        _rotations(hinge, [(1, (0, 0, 0)), (13, (8, 0, 0)), (30, (116, 0, 0)), (43, (126, 0, 0))])
        _rotations(front, [(1, (0, 0, 0)), (10, (-36, 0, 0)), (24, (-121, 0, 0)),
                           (34, (-128, 0, 0)), (43, (-117, 0, 0))])
        _as_open_clip(hinge, front)
        return 43
    if kind == "metal_case":
        _metal(interior, lid, w, d, h, lining, trim)
        keys = [(1, (0, 0, 0)), (7, (9, 0, 0)), (12, (9, 0, 0)),
                (28, (102, 0, 0)), (36, (98, 0, 0))]
        _rotations(hinge, keys)
        arms = _support_arms(interior, kind, w, d, base, hinge, keys, trim)
        _as_open_clip(hinge, *arms)
        return 36
    if kind == "leather_trunk":
        _trunk(interior, lid, w, d, h, lining, trim)
        keys = [(1, (0, 0, 0)), (12, (5, 0, 0)), (25, (33, 0, 0)),
                (41, (88, 0, 0)), (47, (101, 0, 0)), (55, (96, 0, 0))]
        _rotations(hinge, keys)
        arms = _support_arms(interior, kind, w, d, base, hinge, keys, trim)
        _as_open_clip(hinge, *arms)
        return 55
    divider = _spinner(interior, lid, w, d, h, lining, trim)
    _rotations(hinge, [(1, (0, 0, 0)), (12, (0, -27, 0)), (29, (0, -137, 0)),
                       (40, (0, -176, 0)), (51, (0, -176, 0))])
    _rotations(divider, [(1, (0, 0, 0)), (32, (0, 0, 0)), (51, (0, 54, 0))])
    _as_open_clip(hinge, divider)
    return 51
