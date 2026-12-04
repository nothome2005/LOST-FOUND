"""Generate detailed stylized potted philodendron/pothos plant in Blender."""

import math
import random
from pathlib import Path
import sys

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, material


def _set_smooth(mesh_data):
    for poly in mesh_data.polygons:
        poly.use_smooth = True


def _add_lathe(name, profile, segments, mat, parent, pos=(0, 0, 0)):
    """Create a smooth revolved mesh from a list of (radius, z) profile points."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r <= 1e-5:
            v = bm.verts.new((0.0, 0.0, z))
            rings.append([v])
        else:
            ring = []
            for i in range(segments):
                ang = i * math.tau / segments
                ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
            rings.append(ring)

    for idx in range(len(rings) - 1):
        r0, r1 = rings[idx], rings[idx + 1]
        if len(r0) == 1 and len(r1) > 1:
            c = r0[0]
            for i in range(segments):
                j = (i + 1) % segments
                bm.faces.new((c, r1[j], r1[i]))
        elif len(r1) == 1 and len(r0) > 1:
            c = r1[0]
            for i in range(segments):
                j = (i + 1) % segments
                bm.faces.new((r0[i], r0[j], c))
        elif len(r0) > 1 and len(r1) > 1:
            for i in range(segments):
                j = (i + 1) % segments
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh_data = bpy.data.meshes.new(name)
    bm.to_mesh(mesh_data)
    bm.free()
    _set_smooth(mesh_data)
    mesh_data.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = pos
    return obj


def _bezier_eval(p0, p1, p2, t):
    u = 1.0 - t
    return (u * u) * p0 + (2.0 * u * t) * p1 + (t * t) * p2


def _add_tapered_stem(name, points, r_start, r_end, mat, parent, sides=7):
    """Create a smooth tapered tube along 3D curve points."""
    bm = bmesh.new()
    pts = [Vector(p) for p in points]
    rings = []
    n_pts = len(pts)
    for i, center in enumerate(pts):
        t = i / max(1, n_pts - 1)
        radius = r_start * (1.0 - t) + r_end * t
        before = pts[max(i - 1, 0)]
        after = pts[min(i + 1, n_pts - 1)]
        tangent = (after - before).normalized()
        up = Vector((0, 0, 1)) if abs(tangent.z) < 0.92 else Vector((1, 0, 0))
        u = tangent.cross(up).normalized()
        v = tangent.cross(u).normalized()
        ring = []
        for j in range(sides):
            ang = j * math.tau / sides
            offset = radius * (u * math.cos(ang) + v * math.sin(ang))
            ring.append(bm.verts.new(center + offset))
        rings.append(ring)

    for i in range(n_pts - 1):
        r0, r1 = rings[i], rings[i + 1]
        for j in range(sides):
            k = (j + 1) % sides
            bm.faces.new((r0[j], r0[k], r1[k], r1[j]))

    bm.faces.new(tuple(reversed(rings[0])))
    bm.faces.new(tuple(rings[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh_data = bpy.data.meshes.new(name)
    bm.to_mesh(mesh_data)
    bm.free()
    _set_smooth(mesh_data)
    mesh_data.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    return obj


def _leaf_half_width(u):
    """Heart-shaped (cordate) botanical leaf width profile for u in [0, 1]."""
    if u <= 0.0:
        return 0.04
    if u >= 1.0:
        return 0.0
    if u < 0.24:
        # Rounded basal lobes flaring out from petiole notch
        t = u / 0.24
        return 0.05 + 0.95 * math.sin(t * math.pi * 0.5) ** 0.78
    # Smooth taper to pointed tip
    t = (u - 0.24) / 0.76
    return math.cos(t * math.pi * 0.5) ** 0.85


def _add_leaf(name, base_pos, direction, roll, length, width, arch, mat, parent, rng):
    """Create a sculpted 3D heart-shaped leaf with midrib crease and subtle thickness."""
    bm = bmesh.new()
    u_steps = 9
    v_cols = (-1.0, -0.5, 0.0, 0.5, 1.0)
    twist = rng.uniform(-0.12, 0.12)
    camber = rng.uniform(0.08, 0.13)

    grid = []
    for iu in range(u_steps + 1):
        u = iu / u_steps
        w = _leaf_half_width(u) * (width * 0.5)
        # Heart-shaped basal notch pulls outer lobes slightly back
        y_notch = -0.09 * length * math.sin(min(u / 0.28, 1.0) * math.pi) if u < 0.28 else 0.0
        y = u * length + y_notch
        # Graceful longitudinal arch + tip droop
        z_arch = math.sin(u * math.pi) * arch - (u ** 2.2) * (arch * 1.15)

        row = []
        for vc in v_cols:
            x = vc * w
            # Midrib V-fold + slight edge cup + gentle twist
            fold = abs(vc) * w * camber * (1.0 - 0.45 * u)
            z = z_arch + fold + vc * u * twist * width * 0.25
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)

    for iu in range(u_steps):
        for iv in range(len(v_cols) - 1):
            v00 = grid[iu][iv]
            v01 = grid[iu][iv + 1]
            v11 = grid[iu + 1][iv + 1]
            v10 = grid[iu + 1][iv]
            bm.faces.new((v00, v01, v11, v10))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh_data = bpy.data.meshes.new(name)
    bm.to_mesh(mesh_data)
    bm.free()
    _set_smooth(mesh_data)
    mesh_data.materials.append(mat)

    obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = base_pos

    # Orient local +Y along `direction` with local +Z facing upward
    d = Vector(direction).normalized()
    world_up = Vector((0, 0, 1)) if abs(d.z) < 0.96 else Vector((0, -1, 0))
    right = d.cross(world_up).normalized()
    up = right.cross(d).normalized()
    rot_mat = Matrix((right, d, up)).transposed().to_4x4()
    rot_mat = rot_mat @ Euler((0.0, roll, 0.0), "XYZ").to_matrix().to_4x4()
    obj.rotation_euler = rot_mat.to_euler()

    # Thin solidify so undersides (seen from below on high shelves) have true normals
    sol = obj.modifiers.new("LeafThickness", "SOLIDIFY")
    sol.thickness = 0.0024
    sol.offset = 0.0
    return obj


def _add_soil_mound(name, radius, z_base, mat, parent, rng):
    """Create an uneven organic soil mound inside the pot."""
    bm = bmesh.new()
    rings_n = 4
    segs = 20
    center = bm.verts.new((0.0, 0.0, z_base + 0.016))
    rings = []
    for ir in range(1, rings_n + 1):
        frac = ir / rings_n
        r = radius * frac
        ring = []
        for s in range(segs):
            ang = s * math.tau / segs
            bump = rng.uniform(-0.004, 0.005) * (1.0 - 0.5 * frac)
            z = z_base + 0.015 * math.cos(frac * math.pi * 0.5) + bump
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        rings.append(ring)

    for s in range(segs):
        ns = (s + 1) % segs
        bm.faces.new((center, rings[0][s], rings[0][ns]))
    for ir in range(rings_n - 1):
        r0, r1 = rings[ir], rings[ir + 1]
        for s in range(segs):
            ns = (s + 1) % segs
            bm.faces.new((r0[s], r1[s], r1[ns], r0[ns]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh_data = bpy.data.meshes.new(name)
    bm.to_mesh(mesh_data)
    bm.free()
    _set_smooth(mesh_data)
    mesh_data.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    return obj


def _add_pebble(name, pos, scale, mat, parent, rng):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
    for v in bm.verts:
        v.co.x *= scale[0] * rng.uniform(0.85, 1.15)
        v.co.y *= scale[1] * rng.uniform(0.85, 1.15)
        v.co.z *= scale[2] * rng.uniform(0.85, 1.15)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh_data = bpy.data.meshes.new(name)
    bm.to_mesh(mesh_data)
    bm.free()
    _set_smooth(mesh_data)
    mesh_data.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = pos
    obj.rotation_euler = (rng.uniform(0, 3), rng.uniform(0, 3), rng.uniform(0, 3))
    return obj


def _finalize_merged_smooth_mesh(root):
    """Bake modifiers and join into one smooth-shaded UV-mapped mesh for export."""
    scene = bpy.context.scene
    depsgraph = bpy.context.evaluated_depsgraph_get()
    pieces = [obj for obj in scene.objects if obj.type == "MESH"]
    bm_all = bmesh.new()
    materials = []

    for piece in pieces:
        evaluated = piece.evaluated_get(depsgraph)
        baked = evaluated.to_mesh()
        mat_map = []
        for mat in piece.data.materials:
            if mat not in materials:
                materials.append(mat)
            mat_map.append(materials.index(mat))

        vert_map = {}
        xform = piece.matrix_basis
        for v in baked.vertices:
            vert_map[v.index] = bm_all.verts.new(xform @ v.co)
        for poly in baked.polygons:
            verts = [vert_map[vi] for vi in poly.vertices]
            try:
                f = bm_all.faces.new(verts)
                f.smooth = True
                f.material_index = mat_map[poly.material_index] if mat_map else 0
            except ValueError:
                pass
        evaluated.to_mesh_clear()

    for piece in pieces:
        bpy.data.objects.remove(piece, do_unlink=True)

    merged_data = bpy.data.meshes.new("PottedPlantMesh")
    bm_all.to_mesh(merged_data)
    bm_all.free()
    _set_smooth(merged_data)
    for mat in materials:
        merged_data.materials.append(mat)

    merged = bpy.data.objects.new("PottedPlantMesh", merged_data)
    bpy.context.collection.objects.link(merged)
    merged.parent = root
    merged["preserve_uvs"] = True

    bpy.context.view_layer.objects.active = merged
    merged.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    merged.select_set(False)


def build_potted_plant(root):
    rng = random.Random(42)

    terracotta = material("Terracotta", "B05E3E", 0.78)
    terracotta_rim = material("TerracottaRim", "BF6C4A", 0.74)
    terracotta_dark = material("TerracottaDark", "924B30", 0.84)
    soil_mat = material("Soil", "2D2118", 0.96)
    pebble_mat = material("Pebble", "6B6359", 0.88)
    stem_mat = material("Stem", "426330", 0.62)
    leaf_dark = material("LeafDark", "355A2A", 0.45)
    leaf_mid = material("LeafMid", "477536", 0.42)
    leaf_light = material("LeafLight", "629442", 0.40)

    # 1. Terracotta saucer (bottom at z=0)
    saucer_profile = [
        (0.0, 0.0),
        (0.088, 0.0),
        (0.094, 0.003),
        (0.112, 0.024),
        (0.115, 0.028),
        (0.110, 0.030),
        (0.105, 0.027),
        (0.089, 0.009),
        (0.0, 0.009),
    ]
    _add_lathe("PotSaucer", saucer_profile, 28, terracotta_dark, root)

    # 2. Terracotta pot body + decorative groove + rolled rim
    pot_profile = [
        (0.0, 0.009),
        (0.080, 0.009),
        (0.084, 0.014),
        (0.111, 0.140),
        (0.108, 0.144),
        (0.113, 0.149),
        (0.125, 0.153),
        (0.128, 0.168),
        (0.127, 0.184),
        (0.121, 0.189),
        (0.112, 0.185),
        (0.108, 0.152),
        (0.0, 0.152),
    ]
    _add_lathe("PotBody", pot_profile, 28, terracotta, root)

    # Subtle rim accent band
    rim_band = [
        (0.124, 0.153),
        (0.129, 0.160),
        (0.129, 0.178),
        (0.123, 0.187),
        (0.115, 0.185),
        (0.121, 0.175),
        (0.121, 0.158),
    ]
    _add_lathe("PotRim", rim_band, 28, terracotta_rim, root)

    # 3. Organic soil mound & pebbles
    _add_soil_mound("SoilMound", 0.107, 0.154, soil_mat, root, rng)
    for idx in range(7):
        ang = idx * math.tau / 7.0 + rng.uniform(-0.2, 0.2)
        dist = rng.uniform(0.045, 0.088)
        px = math.cos(ang) * dist
        py = math.sin(ang) * dist
        _add_pebble(f"Pebble{idx:02d}", (px, py, 0.164), (0.011, 0.009, 0.006), pebble_mat, root, rng)

    # 4. Bushy 3-tier foliage with curved stems & sculpted heart-shaped leaves
    golden_angle = 2.39996323
    tiers = [
        # (count, mat, r_soil_range, height_range, spread_range, len_range, wid_range, arch_range, pitch_deg_range)
        (6, leaf_light, (0.010, 0.032), (0.28, 0.36), (0.04, 0.09), (0.105, 0.135), (0.078, 0.098), (0.016, 0.026), (28, 48)),
        (10, leaf_mid, (0.025, 0.055), (0.23, 0.31), (0.09, 0.15), (0.130, 0.165), (0.095, 0.120), (0.024, 0.038), (5, 25)),
        (8, leaf_dark, (0.045, 0.078), (0.19, 0.25), (0.13, 0.19), (0.140, 0.175), (0.105, 0.132), (0.028, 0.042), (-22, 4)),
    ]

    leaf_idx = 0
    for count, mat, r_soil_rng, h_rng, spr_rng, l_rng, w_rng, a_rng, p_rng in tiers:
        for i in range(count):
            ang = leaf_idx * golden_angle + rng.uniform(-0.18, 0.18)
            r0 = rng.uniform(*r_soil_rng)
            p0 = Vector((math.cos(ang) * r0, math.sin(ang) * r0, 0.160))

            spr = rng.uniform(*spr_rng)
            hz = rng.uniform(*h_rng)
            p2 = Vector((math.cos(ang) * spr, math.sin(ang) * spr, hz))
            p1 = Vector((math.cos(ang) * (r0 + spr * 0.45), math.sin(ang) * (r0 + spr * 0.45), hz + 0.04))

            stem_pts = [_bezier_eval(p0, p1, p2, t / 6.0) for t in range(7)]
            _add_tapered_stem(f"Stem{leaf_idx:02d}", stem_pts, 0.0048, 0.0024, stem_mat, root, sides=6)

            pitch = math.radians(rng.uniform(*p_rng))
            leaf_dir = Vector((math.cos(ang) * math.cos(pitch), math.sin(ang) * math.cos(pitch), math.sin(pitch)))
            _add_leaf(
                f"Leaf{leaf_idx:02d}",
                p2,
                leaf_dir,
                rng.uniform(-0.32, 0.32),
                rng.uniform(*l_rng),
                rng.uniform(*w_rng),
                rng.uniform(*a_rng),
                mat,
                root,
                rng,
            )
            leaf_idx += 1

    # 5. 4 short trailing vines draping over the +Y front rim (always above saucer)
    vine_specs = [
        (-0.74, 0.072, 0.156),
        (-0.24, 0.064, 0.162),
        (0.26, 0.070, 0.160),
        (0.76, 0.085, 0.154),
    ]
    vine_mats = (leaf_mid, leaf_light, leaf_dark)
    for v_idx, (yaw_off, z_end, r_out) in enumerate(vine_specs):
        ang = math.pi * 0.5 + yaw_off  # centered around +Y front
        cx, cy = math.cos(ang), math.sin(ang)
        p0 = Vector((cx * 0.065, cy * 0.065, 0.165))
        p1 = Vector((cx * r_out, cy * r_out, 0.205))
        p2 = Vector((cx * (r_out - 0.022), cy * (r_out - 0.022), z_end))

        pts = [_bezier_eval(p0, p1, p2, t / 9.0) for t in range(10)]
        _add_tapered_stem(f"Vine{v_idx:02d}", pts, 0.0040, 0.0020, stem_mat, root, sides=6)

        # Attach 4 small heart leaves alternating outward along the draping vine
        for k, t in enumerate((0.46, 0.64, 0.82, 0.98)):
            pos = _bezier_eval(p0, p1, p2, t)
            side = -1.0 if (k + v_idx) % 2 == 0 else 1.0
            lat_ang = ang + side * (0.78 if t < 0.95 else 0.12)
            d = Vector((math.cos(lat_ang) * 0.92, math.sin(lat_ang) * 0.92, -0.26)).normalized()
            l_len = 0.056 - 0.012 * t
            l_wid = 0.044 - 0.008 * t
            _add_leaf(
                f"VineLeaf{v_idx}_{k}",
                pos + d * 0.003,
                d,
                side * rng.uniform(0.18, 0.38),
                l_len,
                l_wid,
                0.008,
                vine_mats[(v_idx + k) % 3],
                root,
                rng,
            )

    _finalize_merged_smooth_mesh(root)


build_asset(source, build_potted_plant)
