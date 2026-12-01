"""Build the modular shaft receiver and smooth tangent-continuous approach conveyors."""

import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "_source"))

from equipment_models import apply_finish, box, drum, floor_leg, gauge_dial, label, materials, pivot

# Cross-section shared identically with sorting_conveyor, bench_opener_inline, and archive_chute
CHANNEL_MID = 0.475
CHANNEL_HALF_W = 0.036
RAIL_INNER = 0.452
RAIL_OUTER = 0.498
CAP_INNER = 0.449
CAP_OUTER = 0.501
TRAY_HALF = 0.455
ROLLER_TOP = 0.770
ROLLER_R = 0.017  # 34mm diameter -> zero overlap even on R = 0.72m inner curve at 0.11m spacing
ROLLER_WIDTH = 0.78


def fp(pt):
    return Vector((pt[0], -pt[1]))


def left_normal(delta):
    return Vector((-delta.y, delta.x)).normalized()


def arc_pts(center, radius, a0, a1, steps=16):
    return [
        Vector((center.x + radius * math.cos(a0 + (a1 - a0) * (i / steps)),
                center.y + radius * math.sin(a0 + (a1 - a0) * (i / steps))))
        for i in range(steps + 1)
    ]


def offset_polyline(path, offset):
    out = []
    for i, p in enumerate(path):
        before = left_normal(p - path[i - 1]) if i else left_normal(path[1] - p)
        after = left_normal(path[i + 1] - p) if i < len(path) - 1 else before
        bis = before + after
        bis = after if bis.length < 1e-4 else bis.normalized()
        denom = max(abs(bis.dot(after)), 0.45)
        out.append(p + bis * (offset / denom))
    return out


def resample_polyline(pts, min_step=0.03):
    cleaned = [pts[0]]
    for p in pts[1:]:
        if (p - cleaned[-1]).length >= min_step:
            cleaned.append(p)
    if (pts[-1] - cleaned[-1]).length > 1e-4:
        cleaned.append(pts[-1])
    return cleaned


def sheet(name, vertices, faces, material, bevel=0.002):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    uv_map = mesh.uv_layers.new(name="UVMap")
    for polygon in mesh.polygons:
        projection = max(range(3), key=lambda axis: abs(polygon.normal[axis]))
        axes = [axis for axis in range(3) if axis != projection]
        for loop_index in polygon.loop_indices:
            point = vertices[mesh.loops[loop_index].vertex_index]
            uv_map.data[loop_index].uv = (point[axes[0]], point[axes[1]])
    part = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(part)
    apply_finish(part, name, material, bevel, 1)
    return part


def swept_strip(name, path, inner, outer, bottom, top, material, bevel=0.002):
    vertices = []
    n_pts = len(path)
    for index, point in enumerate(path):
        before = left_normal(point - path[index - 1]) if index else left_normal(path[1] - point)
        after = left_normal(path[index + 1] - point) if index < n_pts - 1 else before
        # Use clean perpendicular endcaps on start/end so junction terminals never form miter horns
        if index == 0:
            miter = after
        elif index == n_pts - 1:
            miter = before
        else:
            bisector = before + after
            bisector = after if bisector.length < 1e-4 else bisector.normalized()
            denom = max(abs(bisector.dot(after)), 0.45)
            miter = bisector / denom
        for offset, height in ((inner, bottom), (outer, bottom), (outer, top), (inner, top)):
            pos = point + miter * offset
            vertices.append((*pos, height))
    faces = [(0, 3, 2, 1)]
    for start in range(0, len(vertices) - 4, 4):
        for side in range(4):
            ns = (side + 1) % 4
            faces.append((start + side, start + ns, start + ns + 4, start + side + 4))
    n = len(vertices)
    faces.append((n - 4, n - 3, n - 2, n - 1))
    return sheet(name, vertices, faces, material, bevel)


def ribbon_strip(name, left_pts, right_pts, bottom, top, material):
    count = len(left_pts)
    vertices = []
    for lp, rp in zip(left_pts, right_pts):
        vertices.extend([(*lp, bottom), (*rp, bottom), (*rp, top), (*lp, top)])
    faces = [(0, 3, 2, 1)]
    for i in range(count - 1):
        s = i * 4
        for side in range(4):
            ns = (side + 1) % 4
            faces.append((s + side, s + ns, s + ns + 4, s + side + 4))
    n = len(vertices)
    faces.append((n - 4, n - 3, n - 2, n - 1))
    return sheet(name, vertices, faces, material, 0.002)


def _dist_to_polyline(pt, poly):
    best = 1e9
    for a, b in zip(poly, poly[1:]):
        ab = b - a
        l2 = ab.length_squared
        t = 0.0 if l2 < 1e-8 else max(0.0, min(1.0, (pt - a).dot(ab) / l2))
        d = (pt - (a + ab * t)).length
        if d < best:
            best = d
    return best


def sample_arc_frames(path, spacing=0.11, trim_start=0.06, trim_end=0.06):
    cum = [0.0]
    for a, b in zip(path, path[1:]):
        cum.append(cum[-1] + (b - a).length)
    total = cum[-1]
    span = total - trim_start - trim_end
    if span <= 0.02:
        return []
    count = max(1, round(span / spacing))
    frames = []
    for i in range(count + 1):
        s = trim_start + span * (i / max(count, 1))
        seg = 0
        while seg < len(cum) - 2 and cum[seg + 1] < s:
            seg += 1
        d = max(cum[seg + 1] - cum[seg], 1e-5)
        t = (s - cum[seg]) / d
        pos = path[seg].lerp(path[seg + 1], t)
        tang = (path[seg + 1] - path[seg]).normalized()
        frames.append((pos, tang, left_normal(tang)))
    return frames


def smooth_rollers(path, spacing=0.11, width=ROLLER_WIDTH, trim_start=0.06, trim_end=0.06, radius=ROLLER_R, clear_of=None, keep_inside=False):
    for pos, tang, norm in sample_arc_frames(path, spacing, trim_start, trim_end):
        if clear_of is not None:
            # Skip rollers whose endpoints would collide with Main's roller corridor
            p_a = pos + norm * (width * 0.5)
            p_b = pos - norm * (width * 0.5)
            inside = min(_dist_to_polyline(pos, clear_of), _dist_to_polyline(p_a, clear_of), _dist_to_polyline(p_b, clear_of)) < 0.49
            if keep_inside != inside:
                continue
        angle = math.atan2(tang.y, tang.x)
        roller = drum("TransferRoller", (*pos, ROLLER_TOP - radius), radius, width, "steel", "Y", 14, 0.0015)
        roller.rotation_euler.z = angle


def support_bents(path, fractions):
    cum = [0.0]
    for a, b in zip(path, path[1:]):
        cum.append(cum[-1] + (b - a).length)
    total = cum[-1]
    for f in fractions:
        s = total * f
        seg = 0
        while seg < len(cum) - 2 and cum[seg + 1] < s:
            seg += 1
        d = max(cum[seg + 1] - cum[seg], 1e-5)
        t = (s - cum[seg]) / d
        pos = path[seg].lerp(path[seg + 1], t)
        tang = (path[seg + 1] - path[seg]).normalized()
        norm = left_normal(tang)
        angle = math.atan2(tang.y, tang.x)
        for side in (-1, 1):
            foot = pos + norm * (CHANNEL_MID * side)
            floor_leg((*foot,), 0.60, 0.068, 0.16, "enamel")
            box("LegGusset", (*(pos + norm * (CHANNEL_MID * 0.88 * side)), 0.50), (0.07, 0.12, 0.16), "steel", 0.003, (0, 0, angle))
        box("CrossTie", (*pos, 0.22), (0.056, 0.90, 0.056), "steel", 0.003, (0, 0, angle))
        box("BedCrossMember", (*pos, 0.63), (0.068, 0.90, 0.072), "steel", 0.003, (0, 0, angle))


def _channel_and_tray(name_prefix, path, side_left=True, side_right=True, tray_mat="enamel", top_z=0.705):
    swept_strip(f"{name_prefix}TrayBed", path, -TRAY_HALF, TRAY_HALF, 0.640, top_z, tray_mat)
    if side_left:
        swept_strip(f"{name_prefix}LeftChannel", path, CHANNEL_MID - CHANNEL_HALF_W, CHANNEL_MID + CHANNEL_HALF_W, 0.585, 0.755, "enamel")
        swept_strip(f"{name_prefix}LeftFlange", path, CHANNEL_MID - 0.048, CHANNEL_MID + 0.045, 0.572, 0.598, "steel")
    if side_right:
        swept_strip(f"{name_prefix}RightChannel", path, -CHANNEL_MID - CHANNEL_HALF_W, -CHANNEL_MID + CHANNEL_HALF_W, 0.585, 0.755, "enamel")
        swept_strip(f"{name_prefix}RightFlange", path, -CHANNEL_MID - 0.045, -CHANNEL_MID + 0.048, 0.572, 0.598, "steel")


def _rail_pair(path, side):
    if side > 0:
        swept_strip("SideRail", path, RAIL_INNER, RAIL_OUTER, 0.755, 0.828, "steel")
        swept_strip("RailCap", path, CAP_INNER, CAP_OUTER, 0.828, 0.848, "ochre")
    else:
        swept_strip("SideRail", path, -RAIL_OUTER, -RAIL_INNER, 0.755, 0.828, "steel")
        swept_strip("RailCap", path, -CAP_OUTER, -CAP_INNER, 0.828, 0.848, "ochre")


def _s_bend_pts(p0, p1, radius=0.74, steps_per_arc=16):
    dx = p1.x - p0.x
    dy = p1.y - p0.y
    sgn = 1.0 if dx >= 0 else -1.0
    adx = abs(dx)
    ady = abs(dy)
    lo, hi = 0.001, math.pi * 0.49
    for _ in range(40):
        mid = 0.5 * (lo + hi)
        rx = adx - 2.0 * radius * (1.0 - math.cos(mid))
        ry = ady - 2.0 * radius * math.sin(mid)
        if rx < 0 or ry < 0:
            hi = mid
            continue
        ang = math.atan2(rx, max(ry, 1e-6))
        if ang > mid:
            lo = mid
        else:
            hi = mid
    phi = 0.5 * (lo + hi)
    if 2.0 * radius * (1.0 - math.cos(phi)) >= adx - 1e-4:
        phi = 2.0 * math.atan2(adx, ady)
        r = ady / (2.0 * math.sin(phi))
    else:
        r = radius
    c1 = Vector((p0.x + sgn * r, p0.y))
    c2 = Vector((p1.x - sgn * r, p1.y))
    a1_0 = math.pi if sgn > 0 else 0.0
    a1_1 = a1_0 + sgn * phi
    a2_0 = (0.0 if sgn > 0 else math.pi) + sgn * phi
    a2_1 = 0.0 if sgn > 0 else math.pi
    return resample_polyline(arc_pts(c1, r, a1_0, a1_1, steps_per_arc) + arc_pts(c2, r, a2_0, a2_1, steps_per_arc), 0.025)


def _intersect_segments(a1, a2, b1, b2):
    da = a2 - a1
    db = b2 - b1
    denom = da.x * db.y - da.y * db.x
    if abs(denom) < 1e-7:
        return None
    diff = b1 - a1
    t = (diff.x * db.y - diff.y * db.x) / denom
    u = (diff.x * da.y - diff.y * da.x) / denom
    if 0.0 <= t <= 1.0 and 0.0 <= u <= 1.0:
        return a1 + da * t, t, u
    return None


def _find_rail_intersection(rail_a, rail_b):
    for ia in range(len(rail_a) - 1):
        for ib in range(len(rail_b) - 1):
            hit = _intersect_segments(rail_a[ia], rail_a[ia + 1], rail_b[ib], rail_b[ib + 1])
            if hit is not None:
                pt, _, _ = hit
                return pt, ia, ib
    raise RuntimeError("Main East rail and Workshop South rail did not intersect cleanly")


THROAT_PATH = [fp((0.0, -0.96)), fp((0.0, 0.38))]

# Main: (-0.87, -2.34) -> straight stub -> R=0.72m smooth S-bend to (0, -0.96)
MAIN_PATH = resample_polyline(
    [fp((-0.87, -2.34)), fp((-0.87, -2.26))] + _s_bend_pts(fp((-0.87, -2.26)), fp((0.0, -0.96)), radius=0.72, steps_per_arc=16),
    0.03,
)


def _workshop_curve_path(start_x_local):
    # Straight horizontal outfeed along z_local = -3.51 -> R=0.85m 90deg turn North at x=-2.30 (clears DiverterBay!) -> R=0.82m smooth S-bend
    p_start = fp((start_x_local, -3.51))
    p_elbow_in = fp((-3.15, -3.51))
    elbow_1 = arc_pts(fp((-3.15, -2.66)), 0.85, +math.pi * 0.5, 0.0, 16)
    p_sbend_in = fp((-2.30, -2.30))
    sbend = _s_bend_pts(p_sbend_in, fp((0.0, -0.96)), radius=0.82, steps_per_arc=16)
    return resample_polyline([p_start, p_elbow_in] + elbow_1 + [p_sbend_in] + sbend, 0.03)


WORKSHOP_PRESS_PATH = _workshop_curve_path(-3.55)
WORKSHOP_FULL_PATH = _workshop_curve_path(-4.675)

_MAIN_EAST_CL = offset_polyline(MAIN_PATH, -CHANNEL_MID)
_WK_SOUTH_CL = offset_polyline(WORKSHOP_PRESS_PATH, +CHANNEL_MID)
P_NOSE, _IDX_MAIN_NOSE, _IDX_WK_NOSE = _find_rail_intersection(_MAIN_EAST_CL, _WK_SOUTH_CL)


def _trim_before_nose_recessed(path, side, idx_cut, nose_pt, recess=0.025):
    offset_pts = offset_polyline(path, side * CHANNEL_MID)
    pts = offset_pts[:idx_cut + 1]
    tang = (nose_pt - pts[-1])
    if tang.length > recess + 0.01:
        pts.append(nose_pt - tang.normalized() * recess)
    return pts


def _trim_after_nose_recessed(path, side, idx_cut, nose_pt, recess=0.025):
    offset_pts = offset_polyline(path, side * CHANNEL_MID)
    pts = offset_pts[idx_cut + 1:]
    tang = pts[0] - nose_pt
    if tang.length > recess + 0.01:
        pts = [nose_pt + tang.normalized() * recess] + pts
    return pts


def create_receiver_core():
    for x in (-0.69, 0.69):
        box("ShaftSill", (x, 0.08, 0.075), (0.30, 2.22, 0.15), "steel", 0.006)
        box("SideWall", (x, -0.04, 0.90), (0.17, 2.04, 1.66), "enamel", 0.008)
        box("AccessPanel", (x * 1.13, -0.22, 0.92), (0.024, 1.12, 0.96), "ochre", 0.004)
        box("PanelLatch", (x * 1.15, 0.06, 0.93), (0.036, 0.16, 0.030), "steel", 0.003)
        box("FacePost", (x, 0.94, 0.94), (0.16, 0.10, 1.68), "ochre", 0.005)
        for y in (0.55, 0.65, 0.75, 0.85, 0.95):
            box("VentLouver", (x * 1.15, -0.55, y), (0.026, 0.24, 0.022), "rubber", 0.002)

    box("RearWall", (0, -1.07, 0.94), (1.42, 0.12, 1.68), "enamel", 0.006)
    box("TopBonnet", (0, -0.06, 1.75), (1.52, 2.12, 0.14), "enamel", 0.008)
    box("InputHeader", (0, 0.945, 1.55), (1.38, 0.14, 0.30), "ochre", 0.006)
    box("RubberCurtain", (0, -0.88, 1.05), (1.20, 0.028, 1.16), "rubber", 0.003)
    box("Nameplate", (0, 1.020, 1.57), (0.70, 0.020, 0.120), "enamel", 0.003)
    stencil = label("ARCHIVE  /  A01", (0, 1.034, 1.547), 0.076, True)
    stencil.rotation_euler.z = math.pi
    drum("StatusBezel", (-0.49, 1.028, 1.57), 0.046, 0.028, "steel", "Y", 18)
    drum("StatusLamp", (-0.49, 1.048, 1.57), 0.032, 0.020, "green", "Y", 16)
    gauge_dial((0.49, 1.028, 1.57), 0.038, "Y")

    swept_strip("ThroatTray", THROAT_PATH, -TRAY_HALF, TRAY_HALF, 0.640, 0.705, "enamel")
    smooth_rollers(THROAT_PATH, spacing=0.105, width=0.84, trim_start=0.05, trim_end=0.08, radius=0.026)
    _rail_pair(THROAT_PATH, +1)
    _rail_pair(THROAT_PATH, -1)

    drive = drum("ShaftFeedDrum", (0, 1.06, 0.721), 0.048, 1.08, "rubber", "X", 22)
    stripe = box("DrumGrip", (0, 1.06, 0.768), (1.00, 0.015, 0.012), "steel", 0.002)
    pivot("DriveRoller", (0, 1.06, 0.721), [drive, stripe])

    for x in (-0.52, 0.52):
        box("DropLiner", (x, -0.68, 0.31), (0.055, 0.45, 0.70), "steel", 0.004)
    box("ShaftShadow", (0, -0.68, -0.04), (1.08, 0.52, 0.09), "rubber", 0.004)


def create_main_branch():
    # Smooth S-bend keeping ALL non-overlapping curved rollers all the way to ARCHIVE / A01!
    _channel_and_tray("Main", MAIN_PATH, side_left=True, side_right=False)
    smooth_rollers(MAIN_PATH, spacing=0.11, width=ROLLER_WIDTH, trim_start=0.06, trim_end=0.06, radius=ROLLER_R)
    support_bents(MAIN_PATH, (0.48,))

    _rail_pair(MAIN_PATH, +1)

    east_pts = _trim_before_nose_recessed(MAIN_PATH, -1, _IDX_MAIN_NOSE, P_NOSE, 0.025)
    if len(east_pts) >= 2:
        swept_strip("MainEastChannel", east_pts, -CHANNEL_HALF_W, CHANNEL_HALF_W, 0.585, 0.755, "enamel")
        swept_strip("MainEastFlange", east_pts, -0.045, 0.048, 0.572, 0.598, "steel")
        swept_strip("MainEastRail", east_pts, -0.023, 0.023, 0.755, 0.828, "steel")
        swept_strip("MainEastCap", east_pts, -0.026, 0.026, 0.828, 0.848, "ochre")

    drum("MergeNosePost", (*P_NOSE, 0.58), 0.052, 0.54, "steel", "Z", 16)
    drum("MergeNoseCap", (*P_NOSE, 0.838), 0.048, 0.026, "ochre", "Z", 16)
    box("ConveyorCouplingFlange", (-0.87, 2.34, 0.67), (0.98, 0.036, 0.16), "steel", 0.003)


def _build_workshop_branch(path, flange_x, idx_nose, nose_pt):
    _channel_and_tray("Workshop", path, side_left=False, side_right=True)
    # Place rollers cleanly ONLY strictly outside Main's corridor so ZERO rollers cross!
    smooth_rollers(path, spacing=0.11, width=ROLLER_WIDTH, trim_start=0.06, trim_end=0.06, radius=ROLLER_R, clear_of=MAIN_PATH, keep_inside=False)
    # Flush brushed-steel transfer pan across the V-apron where Workshop feeds onto Main's East edge (zero overlapping cylinders!)
    apron_frames = [f for f in sample_arc_frames(path, 0.05, 0.10, 0.04)
                    if _dist_to_polyline(f[0], MAIN_PATH) < 0.75 and f[0].y > 1.02]
    if len(apron_frames) >= 2:
        apron_path = [f[0] for f in apron_frames]
        swept_strip("MergeTransferApron", apron_path, -0.44, 0.44, 0.700, 0.756, "steel", 0.002)

    support_bents(path, (0.20, 0.52, 0.82))
    _rail_pair(path, -1)

    south_pts = _trim_before_nose_recessed(path, +1, idx_nose, nose_pt, 0.025)
    swept_strip("WkSouthChannel", south_pts, -CHANNEL_HALF_W, CHANNEL_HALF_W, 0.585, 0.755, "enamel")
    swept_strip("WkSouthFlange", south_pts, -0.048, 0.045, 0.572, 0.598, "steel")
    swept_strip("WkSouthRail", south_pts, -0.023, 0.023, 0.755, 0.828, "steel")
    swept_strip("WkSouthCap", south_pts, -0.026, 0.026, 0.828, 0.848, "ochre")

    box("UpstreamFlange", (flange_x, 3.51, 0.67), (0.036, 0.98, 0.16), "steel", 0.003)


def create_workshop_full():
    wk_full_south = offset_polyline(WORKSHOP_FULL_PATH, +CHANNEL_MID)
    pt, _, idx_wk = _find_rail_intersection(_MAIN_EAST_CL, wk_full_south)
    _build_workshop_branch(WORKSHOP_FULL_PATH, -4.675, idx_wk, pt)


def create_workshop_press():
    _build_workshop_branch(WORKSHOP_PRESS_PATH, -3.55, _IDX_WK_NOSE, P_NOSE)


def _post_nose_cap(path, side, idx_cut, nose_pt):
    pts = _trim_after_nose_recessed(path, side, idx_cut, nose_pt, 0.025)
    swept_strip("CapChannel", pts, -CHANNEL_HALF_W, CHANNEL_HALF_W, 0.585, 0.755, "enamel")
    swept_strip("CapFlange", pts, -0.045, 0.045, 0.572, 0.598, "steel")
    swept_strip("CapRail", pts, -0.023, 0.023, 0.755, 0.828, "steel")
    swept_strip("CapOchre", pts, -0.026, 0.026, 0.828, 0.848, "ochre")


def create_main_inner_cap():
    _post_nose_cap(MAIN_PATH, -1, _IDX_MAIN_NOSE, P_NOSE)


def create_workshop_inner_cap():
    _post_nose_cap(WORKSHOP_PRESS_PATH, +1, _IDX_WK_NOSE, P_NOSE)
    # Complete the merge-zone rollers on Workshop when Main is NOT installed!
    smooth_rollers(WORKSHOP_PRESS_PATH, spacing=0.11, width=ROLLER_WIDTH, trim_start=0.06, trim_end=0.06, radius=ROLLER_R, clear_of=MAIN_PATH, keep_inside=True)


RECEIVER_PARTS = {
    "archive_receiver": create_receiver_core,
    "archive_receiver_main": create_main_branch,
    "archive_receiver_workshop_full": create_workshop_full,
    "archive_receiver_workshop_press": create_workshop_press,
    "archive_receiver_cap_main": create_main_inner_cap,
    "archive_receiver_cap_workshop": create_workshop_inner_cap,
}


def export_part(part_name, dest_dir):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials()
    RECEIVER_PARTS[part_name]()
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.preferences.filepaths.save_version = 0
    dest = Path(dest_dir)
    (dest / "src").mkdir(parents=True, exist_ok=True)
    gdignore = dest / "src" / ".gdignore"
    if not gdignore.exists():
        gdignore.write_text("", encoding="utf-8")
    for image in bpy.data.images:
        if image.filepath:
            image.filepath = bpy.path.relpath(image.filepath, start=str(dest / "src"))
    bpy.ops.wm.save_as_mainfile(filepath=str(dest / "src" / f"{part_name}.blend"))
    bpy.ops.export_scene.gltf(
        filepath=str(dest / f"{part_name}.glb"),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_image_format="NONE",
    )


if __name__ == "__main__":
    print(f"P_NOSE={P_NOSE} IDX_MAIN={_IDX_MAIN_NOSE} IDX_WK={_IDX_WK_NOSE}")
    for tag, p in (("MAIN", MAIN_PATH), ("WK_PRESS", WORKSHOP_PRESS_PATH), ("WK_FULL", WORKSHOP_FULL_PATH)):
        # Print 5-7 collision box segments covering the entire path from floor y=0 to y=0.85
        cum = [0.0]
        for a, b in zip(p, p[1:]):
            cum.append(cum[-1] + (b - a).length)
        total = cum[-1]
        n = 4 if tag == "MAIN" else (7 if tag == "WK_PRESS" else 8)
        for k in range(n):
            s0 = total * (k / n)
            s1 = total * ((k + 1) / n)
            pts_k = []
            for s in (s0, s1):
                i = 0
                while i < len(cum) - 2 and cum[i + 1] < s:
                    i += 1
                t = (s - cum[i]) / max(cum[i + 1] - cum[i], 1e-5)
                pts_k.append(p[i].lerp(p[i + 1], t))
            a, b = pts_k[0], pts_k[1]
            mid = (a + b) * 0.5
            # Convert Blender (x, y) back to Godot local (x, -y)
            d = Vector((b.x - a.x, -(b.y - a.y)))
            length = d.length + 0.14
            ang = math.atan2(-d.x, d.y)  # Godot Y rotation mapping local +Z to d
            print(f"COL {tag}_{k}: length={length:.3f} center=({mid.x:.3f}, 0.425, {-mid.y:.3f}) rot_y={ang:.4f}")
    for name in RECEIVER_PARTS:
        target = HERE.parents[1] / name if name != "archive_receiver" else HERE.parent
        export_part(name, target)
