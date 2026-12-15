"""Generate a high-craft Weighted Companion Mini-Cube faithful to the Portal reference."""

import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import _finish_bm, lathe, rounded_box
from modeling import box, build_asset, material


def _cubic_bezier(p0, p1, p2, p3, t):
    u = 1.0 - t
    return (
        u**3 * p0[0] + 3 * u**2 * t * p1[0] + 3 * u * t**2 * p2[0] + t**3 * p3[0],
        u**3 * p0[1] + 3 * u**2 * t * p1[1] + 3 * u * t**2 * p2[1] + t**3 * p3[1],
    )


def portal_heart_points_2d(scale=0.0124, seg_steps=6):
    """Plump, softly rounded Aperture Science Companion Cube heart silhouette (CCW)."""
    right_segs = [
        ((0.0, -0.78), (0.16, -0.74), (0.92, -0.30), (0.98, 0.22)),
        ((0.98, 0.22), (1.03, 0.66), (0.64, 0.92), (0.31, 0.85)),
        ((0.31, 0.85), (0.13, 0.80), (0.04, 0.50), (0.0, 0.34)),
    ]
    pts = []
    # Right side: bottom -> top cleft
    for idx, (p0, p1, p2, p3) in enumerate(right_segs):
        start_i = 0 if idx == 0 else 1
        for i in range(start_i, seg_steps + 1):
            x, y = _cubic_bezier(p0, p1, p2, p3, i / seg_steps)
            pts.append((x * scale, y * scale))
    # Left side: mirror back down to bottom (skipping duplicate top cleft and bottom tip)
    for x, y in reversed(pts[1:-1]):
        pts.append((-x, y))
    return pts


def _build_inlaid_heart(name, pts_2d, z_base, z_mid, z_top, mat, parent, pos, rotation):
    """Build a manifold, beveled heart relief with pure quads/tris (no concave n-gon issues)."""
    bm = bmesh.new()
    n = len(pts_2d)
    cx = sum(x for x, _ in pts_2d) / n
    cy = sum(y for _, y in pts_2d) / n

    # Slightly inset top chamfer ring toward (cx, cy)
    inset = 0.92
    top_center = bm.verts.new((cx, cy, z_top))
    bot_center = bm.verts.new((cx, cy, z_base))

    ring_bot = [bm.verts.new((x * 1.01, y * 1.01, z_base)) for x, y in pts_2d]
    ring_mid = [bm.verts.new((x, y, z_mid)) for x, y in pts_2d]
    ring_top = [
        bm.verts.new((cx + (x - cx) * inset, cy + (y - cy) * inset, z_top))
        for x, y in pts_2d
    ]

    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((ring_bot[i], ring_bot[j], ring_mid[j], ring_mid[i]))
        bm.faces.new((ring_mid[i], ring_mid[j], ring_top[j], ring_top[i]))
        bm.faces.new((top_center, ring_top[i], ring_top[j]))
        bm.faces.new((bot_center, ring_bot[j], ring_bot[i]))

    return _finish_bm(bm, name, mat, parent, pos, rotation, smooth=True, split_angle=35.0)


def _bisect_keep(bm, plane_co, plane_no):
    """Slice bmesh by plane and discard the +plane_no half-space, capping cleanly."""
    geom = list(bm.verts) + list(bm.edges) + list(bm.faces)
    res = bmesh.ops.bisect_plane(
        bm,
        geom=geom,
        dist=1e-6,
        plane_co=plane_co,
        plane_no=plane_no,
        clear_outer=True,
        clear_inner=False,
    )
    cut_edges = [g for g in res["geom_cut"] if isinstance(g, bmesh.types.BMEdge)]
    if cut_edges:
        bmesh.ops.edgenet_fill(bm, edges=cut_edges)


def _build_corner_bumper(name, sx, sy, sz, cz, H, a0, edge_ch, tip_ch, diag_cut, mat, parent):
    """Build one sculpted Portal corner bumper with 45-deg chamfers and octagonal inner notch."""
    bm = bmesh.new()
    # Start with canonical (+X, +Y, +Z) octant cube [a0, H]^3
    xs = (a0, H)
    verts = [
        bm.verts.new((x, y, z))
        for z in xs
        for y in xs
        for x in xs
    ]
    # Standard box faces for indices 0..7
    faces = [
        (0, 2, 3, 1),  # -Z
        (4, 5, 7, 6),  # +Z
        (0, 1, 5, 4),  # -Y
        (2, 6, 7, 3),  # +Y
        (0, 4, 6, 2),  # -X
        (1, 3, 7, 5),  # +X
    ]
    for f in faces:
        bm.faces.new([verts[i] for i in f])

    # Outer 3 edge 45-degree chamfers
    _bisect_keep(bm, (H - edge_ch, H, H), (1.0, 0.0, 1.0))
    _bisect_keep(bm, (H, H - edge_ch, H), (0.0, 1.0, 1.0))
    _bisect_keep(bm, (H - edge_ch, H, 0.0), (1.0, 1.0, 0.0))

    # Outer corner tip bevel facet
    d3 = tip_ch / 3.0
    _bisect_keep(bm, (H - d3, H - d3, H - d3), (1.0, 1.0, 1.0))

    # Inner octagonal notched bevel walls (slope outward toward core as z/x/y decreases)
    slope = 0.55
    half_d = diag_cut * 0.5
    _bisect_keep(bm, (half_d, half_d, H), (-1.0, -1.0, slope))
    _bisect_keep(bm, (H, half_d, half_d), (slope, -1.0, -1.0))
    _bisect_keep(bm, (half_d, H, half_d), (-1.0, slope, -1.0))

    # Mirror into target octant and translate to cube center (0, 0, cz)
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z = v.co.z * sz + cz

    obj = _finish_bm(bm, name, mat, parent, (0.0, 0.0, 0.0), smooth=True, split_angle=32.0)
    mod = obj.modifiers.new("MicroBevel", "BEVEL")
    mod.width = 0.00045
    mod.segments = 1
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(22.0)
    return obj


def _build_edge_rail(name, axis, s1, s2, cz, half_len, inner, outer, edge_ch, end_ch, mat, parent):
    """Build a chamfered mid-edge rail along X, Y, or Z with tapered ends."""
    bm = bmesh.new()
    verts = [
        bm.verts.new((x, y, z))
        for z in (inner, outer)
        for y in (inner, outer)
        for x in (-half_len, half_len)
    ]
    faces = [
        (0, 2, 3, 1),
        (4, 5, 7, 6),
        (0, 1, 5, 4),
        (2, 6, 7, 3),
        (0, 4, 6, 2),
        (1, 3, 7, 5),
    ]
    for f in faces:
        bm.faces.new([verts[i] for i in f])

    # 45-degree outer edge chamfer
    _bisect_keep(bm, (0.0, outer - edge_ch, outer), (0.0, 1.0, 1.0))
    # Tapered end chamfers
    if end_ch > 0.0:
        _bisect_keep(bm, (half_len - end_ch, outer, outer), (1.0, 0.35, 0.35))
        _bisect_keep(bm, (-half_len + end_ch, outer, outer), (-1.0, 0.35, 0.35))

    # Map local (x_along, y_rad, z_rad) to target cube edge
    for v in bm.verts:
        lx, ly, lz = v.co.x, v.co.y, v.co.z
        if axis == "X":
            v.co = Vector((lx, s1 * ly, cz + s2 * lz))
        elif axis == "Y":
            v.co = Vector((s1 * ly, lx, cz + s2 * lz))
        else:  # "Z"
            v.co = Vector((s1 * ly, s2 * lz, cz + lx))

    obj = _finish_bm(bm, name, mat, parent, (0.0, 0.0, 0.0), smooth=True, split_angle=32.0)
    mod = obj.modifiers.new("MicroBevel", "BEVEL")
    mod.width = 0.00035
    mod.segments = 1
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(22.0)
    return obj


def build(root):
    # Reference palette: chalky off-white armor, dark slate blue-grey core, charcoal trim, soft pastel coral-pink
    armor_light = material("Cube light armor", "D9DCDF", 0.42, 0.14, coat=0.12)
    trim_dark = material("Cube dark trim", "49525A", 0.48, 0.38)
    core_slate = material("Cube slate core", "3B4854", 0.50, 0.42)
    pink_accent = material("Cube pink heart", "F299A7", 0.34, 0.04, emission=0.20)

    H = 0.0460   # Outer half-size -> 0.092 x 0.092 x 0.092 m
    cz = 0.0460  # Bottom sits cleanly on z = 0.000
    C = 0.0392   # Inner dark slate core half-size

    # 1. Inner dark blue-slate core + thin recessed pink cross-channels
    rounded_box("Core", (0.0, 0.0, cz), (C * 2.0, C * 2.0, C * 2.0), core_slate, root, bevel=0.0018, segments=1)
    band_span = (C + 0.0004) * 2.0  # 0.4mm proud of core, tucked cleanly under mid-edge brackets
    band_w = 0.0016
    box("PinkBandX", (0.0, 0.0, cz), (band_span, band_w, band_span), pink_accent, root, bevel=0.0)
    box("PinkBandY", (0.0, 0.0, cz), (band_w, band_span, band_span), pink_accent, root, bevel=0.0)
    box("PinkBandZ", (0.0, 0.0, cz), (band_span, band_span, band_w), pink_accent, root, bevel=0.0)

    # 2. 8 sculpted beveled corner armor bumpers
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                _build_corner_bumper(
                    f"Corner_{sx}_{sy}_{sz}",
                    sx, sy, sz, cz,
                    H=H, a0=0.0190, edge_ch=0.0046, tip_ch=0.0108, diag_cut=0.0535,
                    mat=armor_light, parent=root,
                )

    # 3. 12 mid-edge assemblies (dark recessed under-bracket + white beveled ridge)
    for axis in ("X", "Y", "Z"):
        for s1 in (-1, 1):
            for s2 in (-1, 1):
                _build_edge_rail(
                    f"EdgeBase_{axis}_{s1}_{s2}", axis, s1, s2, cz,
                    half_len=0.0180, inner=0.0365, outer=0.0426, edge_ch=0.0032, end_ch=0.0,
                    mat=trim_dark, parent=root,
                )
                _build_edge_rail(
                    f"EdgeCap_{axis}_{s1}_{s2}", axis, s1, s2, cz,
                    half_len=0.0132, inner=0.0372, outer=H, edge_ch=0.0046, end_ch=0.0014,
                    mat=armor_light, parent=root,
                )

    # 4. 6 stepped circular medallions + inlaid plump Portal hearts
    heart_pts = portal_heart_points_2d(scale=0.0124, seg_steps=6)
    face_configs = [
        ("Top",    (0.0, 0.0, cz + C), (0.0, 0.0, 0.0)),
        ("Bottom", (0.0, 0.0, cz - C), (math.pi, 0.0, 0.0)),
        ("Front",  (0.0, -C, cz),      (math.pi / 2.0, 0.0, 0.0)),
        ("Back",   (0.0,  C, cz),      (math.pi / 2.0, 0.0, math.pi)),
        ("Right",  ( C, 0.0, cz),      (math.pi / 2.0, 0.0, math.pi / 2.0)),
        ("Left",   (-C, 0.0, cz),      (math.pi / 2.0, 0.0, -math.pi / 2.0)),
    ]
    collar_prof = [
        (0.0, -0.0004),
        (0.0222, -0.0004),
        (0.0222, 0.0013),
        (0.0205, 0.0022),
        (0.0, 0.0022),
    ]
    disc_prof = [
        (0.0, 0.0016),
        (0.0192, 0.0016),
        (0.0192, 0.0032),
        (0.0178, 0.0040),
        (0.0, 0.0040),
    ]
    for label, pos, rot in face_configs:
        lathe(f"Collar_{label}", collar_prof, trim_dark, root, pos=pos, segments=28, rotation=rot, split_angle=35.0)
        lathe(f"Disc_{label}", disc_prof, armor_light, root, pos=pos, segments=28, rotation=rot, split_angle=35.0)
        _build_inlaid_heart(
            f"Heart_{label}", heart_pts,
            z_base=0.0035, z_mid=0.0042, z_top=0.0046,
            mat=pink_accent, parent=root, pos=pos, rotation=rot,
        )


build_asset(source, build)
