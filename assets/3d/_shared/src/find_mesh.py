"""High-craft bmesh geometry helpers for stylized luggage find models."""

import math

import bmesh
import bpy
from mathutils import Vector

from modeling import mesh


def apply_smooth(obj, split_angle_deg=38.0):
    """Recalculate outward normals, enable smooth shading, and split crisp edges."""
    data = obj.data
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(data)
    bm.free()
    for poly in data.polygons:
        poly.use_smooth = True
    if split_angle_deg and split_angle_deg > 0.0:
        mod = obj.modifiers.new("EdgeSplit", "EDGE_SPLIT")
        mod.use_edge_angle = True
        mod.split_angle = math.radians(split_angle_deg)
    return obj


def _finish_bm(bm, name, mat, parent, pos, rotation=None, smooth=True, split_angle=38.0, mats=None):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    data = bpy.data.meshes.new(name)
    bm.to_mesh(data)
    bm.free()
    if mats:
        for m in mats:
            data.materials.append(m)
    else:
        data.materials.append(mat)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = pos
    if rotation is not None:
        obj.rotation_euler = rotation
    if smooth:
        for poly in data.polygons:
            poly.use_smooth = True
        if split_angle and split_angle > 0.0:
            mod = obj.modifiers.new("EdgeSplit", "EDGE_SPLIT")
            mod.use_edge_angle = True
            mod.split_angle = math.radians(split_angle)
    return obj


def _axis_rotation(axis, rotation):
    if rotation is not None:
        return rotation
    if axis == "X":
        return (0.0, math.pi / 2.0, 0.0)
    if axis == "Y":
        return (-math.pi / 2.0, 0.0, 0.0)
    return (0.0, 0.0, 0.0)


def lathe(name, profile, mat, parent, pos=(0, 0, 0), *, segments=24, axis="Z",
          rotation=None, smooth=True, split_angle=40.0, cap_bottom=True, cap_top=True):
    """Build a revolved surface from a list of (radius, z) profile points."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r <= 1e-6:
            rings.append([bm.verts.new((0.0, 0.0, z))])
        else:
            rings.append([
                bm.verts.new((r * math.cos(i * math.tau / segments),
                              r * math.sin(i * math.tau / segments), z))
                for i in range(segments)
            ])
    for idx in range(len(rings) - 1):
        r0, r1 = rings[idx], rings[idx + 1]
        if len(r0) == 1 and len(r1) > 1:
            for i in range(segments):
                bm.faces.new((r0[0], r1[(i + 1) % segments], r1[i]))
        elif len(r1) == 1 and len(r0) > 1:
            for i in range(segments):
                bm.faces.new((r0[i], r0[(i + 1) % segments], r1[0]))
        elif len(r0) > 1 and len(r1) > 1:
            for i in range(segments):
                j = (i + 1) % segments
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    if cap_bottom and len(rings[0]) > 1:
        bm.faces.new(tuple(reversed(rings[0])))
    if cap_top and len(rings[-1]) > 1:
        bm.faces.new(tuple(rings[-1]))
    return _finish_bm(bm, name, mat, parent, pos, _axis_rotation(axis, rotation), smooth, split_angle)


def loft(name, sections, mat, parent, pos=(0, 0, 0), *, closed_u=True,
         cap_start=True, cap_end=True, rotation=None, smooth=True, split_angle=42.0):
    """Loft a smooth surface through successive equal-length rings of (x, y, z) points."""
    bm = bmesh.new()
    rings = [[bm.verts.new(tuple(pt)) for pt in sec] for sec in sections]
    n = len(rings[0])
    edge_count = n if closed_u else n - 1
    for idx in range(len(rings) - 1):
        r0, r1 = rings[idx], rings[idx + 1]
        for i in range(edge_count):
            j = (i + 1) % n
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    if closed_u:
        if cap_start and n >= 3:
            bm.faces.new(tuple(reversed(rings[0])))
        if cap_end and n >= 3:
            bm.faces.new(tuple(rings[-1]))
    return _finish_bm(bm, name, mat, parent, pos, rotation, smooth, split_angle)


def rounded_box(name, pos, size, mat, parent, *, bevel=0.004, segments=3,
                rotation=(0, 0, 0), smooth=True, split_angle=45.0):
    """Multi-segment chamfered/filleted box with smooth shading."""
    x, y, z = (axis / 2.0 for axis in size)
    vertices = [
        (-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z),
        (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z),
    ]
    faces = [
        (3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4),
        (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7),
    ]
    obj = mesh(name, vertices, faces, mat, pos, parent)
    obj.rotation_euler = rotation
    safe_bevel = min(bevel, min(size) * 0.44)
    if safe_bevel > 1e-5:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = safe_bevel
        mod.segments = segments
        mod.limit_method = "NONE"
    if smooth:
        apply_smooth(obj, split_angle)
    return obj


def sweep_tube(name, points, radii, mat, parent, *, sides=12, closed=False,
               cap=True, smooth=True, split_angle=45.0, scale_y=1.0, twist=0.0):
    """Parallel-transport swept tube with constant or per-point radius and optional flattening."""
    pts = [Vector(p) for p in points]
    n = len(pts)
    if isinstance(radii, (int, float)):
        r_list = [float(radii)] * n
    else:
        r_list = list(radii)

    tangents = []
    for i in range(n):
        prev_p = pts[(i - 1) % n] if closed else pts[max(i - 1, 0)]
        next_p = pts[(i + 1) % n] if closed else pts[min(i + 1, n - 1)]
        t = next_p - prev_p
        tangents.append(t.normalized() if t.length > 1e-7 else Vector((1.0, 0.0, 0.0)))

    # Initial frame
    t0 = tangents[0]
    ref = Vector((0.0, 0.0, 1.0)) if abs(t0.z) < 0.92 else Vector((1.0, 0.0, 0.0))
    u = t0.cross(ref).normalized()
    v = t0.cross(u).normalized()

    bm = bmesh.new()
    rings = []
    for i, (center, r, t) in enumerate(zip(pts, r_list, tangents)):
        if i > 0:
            # Parallel transport u along tangent change
            u = u - t * u.dot(t)
            if u.length < 1e-6:
                ref = Vector((0.0, 0.0, 1.0)) if abs(t.z) < 0.92 else Vector((1.0, 0.0, 0.0))
                u = t.cross(ref)
            u.normalize()
            v = t.cross(u).normalized()
        ring = []
        ang_off = twist * (i / max(1, n - 1))
        for j in range(sides):
            ang = j * math.tau / sides + ang_off
            ring.append(bm.verts.new(center + r * (u * math.cos(ang) + v * (math.sin(ang) * scale_y))))
        rings.append(ring)

    seg_count = n if closed else n - 1
    for i in range(seg_count):
        r0 = rings[i]
        r1 = rings[(i + 1) % n]
        for j in range(sides):
            k = (j + 1) % sides
            bm.faces.new((r0[j], r0[k], r1[k], r1[j]))
    if not closed and cap:
        bm.faces.new(tuple(reversed(rings[0])))
        bm.faces.new(tuple(rings[-1]))
    return _finish_bm(bm, name, mat, parent, (0, 0, 0), None, smooth, split_angle)


def torus(name, pos, major_r, minor_r, mat, parent, *, major_seg=24, minor_seg=10,
          axis="Z", arc=math.tau, start_angle=0.0, rotation=None, smooth=True, split_angle=50.0):
    """Smooth torus or partial arc ring."""
    closed = abs(arc - math.tau) < 1e-4
    steps = major_seg if closed else major_seg + 1
    bm = bmesh.new()
    rings = []
    for i in range(steps):
        theta = start_angle + (i / major_seg) * arc
        ct, st = math.cos(theta), math.sin(theta)
        ring = []
        for j in range(minor_seg):
            phi = j * math.tau / minor_seg
            r = major_r + minor_r * math.cos(phi)
            z = minor_r * math.sin(phi)
            ring.append(bm.verts.new((r * ct, r * st, z)))
        rings.append(ring)
    seg_count = major_seg
    for i in range(seg_count):
        r0 = rings[i]
        r1 = rings[(i + 1) % steps]
        for j in range(minor_seg):
            k = (j + 1) % minor_seg
            bm.faces.new((r0[j], r0[k], r1[k], r1[j]))
    if not closed:
        bm.faces.new(tuple(reversed(rings[0])))
        bm.faces.new(tuple(rings[-1]))
    return _finish_bm(bm, name, mat, parent, pos, _axis_rotation(axis, rotation), smooth, split_angle)


def extrude_poly(name, points_2d, z0, height, mat, parent, *, bevel=0.0, bevel_segs=2,
                 pos=(0, 0, 0), rotation=(0, 0, 0), smooth=True, split_angle=35.0):
    """Extrude a 2D polygon along Z with optional bevel."""
    winding = sum(a[0] * b[1] - a[1] * b[0] for a, b in zip(points_2d, points_2d[1:] + points_2d[:1]))
    pts = list(points_2d) if winding > 0 else list(reversed(points_2d))
    bm = bmesh.new()
    bot = [bm.verts.new((x, y, z0)) for x, y in pts]
    top = [bm.verts.new((x, y, z0 + height)) for x, y in pts]
    n = len(pts)
    bm.faces.new(tuple(reversed(bot)))
    bm.faces.new(tuple(top))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    obj = _finish_bm(bm, name, mat, parent, pos, rotation, smooth, split_angle)
    if bevel > 1e-5:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = min(bevel, height * 0.42)
        mod.segments = bevel_segs
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(30.0)
    return obj


def hemisphere(name, pos, rx, ry, rz, mat, parent, *, segments=24, rings_count=10,
               upper=True, cap=True, rotation=(0, 0, 0), smooth=True, split_angle=42.0):
    """Clean split hemisphere (upper or lower) without overlapping geometry."""
    bm = bmesh.new()
    sign = 1.0 if upper else -1.0
    pole = bm.verts.new((0.0, 0.0, sign * rz))
    rings = []
    for k in range(1, rings_count + 1):
        lat = (math.pi / 2.0) * (1.0 - k / rings_count)
        cr = math.cos(lat)
        sz = math.sin(lat) * sign
        ring = [
            bm.verts.new((rx * cr * math.cos(i * math.tau / segments),
                          ry * cr * math.sin(i * math.tau / segments),
                          rz * sz))
            for i in range(segments)
        ]
        rings.append(ring)
    for i in range(segments):
        j = (i + 1) % segments
        if upper:
            bm.faces.new((pole, rings[0][i], rings[0][j]))
        else:
            bm.faces.new((pole, rings[0][j], rings[0][i]))
    for idx in range(len(rings) - 1):
        r0, r1 = rings[idx], rings[idx + 1]
        for i in range(segments):
            j = (i + 1) % segments
            if upper:
                bm.faces.new((r0[i], r1[i], r1[j], r0[j]))
            else:
                bm.faces.new((r0[j], r1[j], r1[i], r0[i]))
    if cap:
        base = rings[-1]
        bm.faces.new(tuple(reversed(base)) if upper else tuple(base))
    return _finish_bm(bm, name, mat, parent, pos, rotation, smooth, split_angle)


def knurled_cylinder(name, pos, radius, height, mat, parent, *, teeth=24, depth=0.001,
                     axis="Z", rotation=None, smooth=True, split_angle=32.0):
    """Machined fluted/knurled cylinder for focus rings, bottle caps, crowns, and grips."""
    bm = bmesh.new()
    n = teeth * 2
    z0, z1 = -height / 2.0, height / 2.0
    bot, top = [], []
    for i in range(n):
        ang = i * math.tau / n
        r = radius if i % 2 == 0 else max(radius - depth, 0.001)
        bot.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z0)))
        top.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z1)))
    bm.faces.new(tuple(reversed(bot)))
    bm.faces.new(tuple(top))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    return _finish_bm(bm, name, mat, parent, pos, _axis_rotation(axis, rotation), smooth, split_angle)


def image_material(name, image_path, *, roughness=0.34, metallic=0.0, coat=0.35):
    """Create a Principled BSDF material driven by an image texture for flat UV-mapped labels."""
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if coat > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(str(image_path))
    tex.interpolation = "Linear"
    tex.extension = "REPEAT"
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def cylindrical_label(name, profile, mat, parent, pos=(0, 0, 0), *,
                      segments=48, axis="Z", rotation=None, angle_offset=0.0):
    """Build a thin flush cylindrical wrap sleeve with seamless [0..1]x[0..1] UVs."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    z_min = min(z for _, z in profile)
    z_max = max(z for _, z in profile)
    z_span = max(z_max - z_min, 1e-6)

    grid = []
    for r, z in profile:
        v_coord = (z - z_min) / z_span
        row = []
        for i in range(segments + 1):
            u_coord = i / segments
            ang = angle_offset + u_coord * math.tau
            vert = bm.verts.new((r * math.cos(ang), r * math.sin(ang), z))
            row.append((vert, (u_coord, v_coord)))
        grid.append(row)

    for row_idx in range(len(grid) - 1):
        r0 = grid[row_idx]
        r1 = grid[row_idx + 1]
        for i in range(segments):
            v00, uv00 = r0[i]
            v10, uv10 = r0[i + 1]
            v11, uv11 = r1[i + 1]
            v01, uv01 = r1[i]
            face = bm.faces.new((v00, v10, v11, v01))
            for loop, uv in zip(face.loops, (uv00, uv10, uv11, uv01)):
                loop[uv_layer].uv = uv

    obj = _finish_bm(bm, name, mat, parent, pos, _axis_rotation(axis, rotation), True, 0.0)
    obj["preserve_uvs"] = True
    return obj


def displaced_sphere(name, pos, radius, mat, parent, *, segments=36, rings_count=22,
                     displace_fn=None, mats=None, face_mat_fn=None, smooth=True):
    """Sculpted UV sphere with custom radial displacement and per-face materials."""
    bm = bmesh.new()

    def make_v(nx, ny, nz):
        r = radius + (displace_fn(nx, ny, nz) if displace_fn else 0.0)
        return bm.verts.new((nx * r, ny * r, nz * r))

    south = make_v(0.0, 0.0, -1.0)
    rings = []
    for k in range(1, rings_count):
        elev = -math.pi / 2.0 + k * math.pi / rings_count
        ce, se = math.cos(elev), math.sin(elev)
        ring = []
        for i in range(segments):
            ang = i * math.tau / segments
            ring.append(make_v(ce * math.cos(ang), ce * math.sin(ang), se))
        rings.append(ring)
    north = make_v(0.0, 0.0, 1.0)

    def add_face(verts):
        f = bm.faces.new(verts)
        if face_mat_fn is not None:
            c = sum((v.co for v in verts), Vector((0.0, 0.0, 0.0))) / len(verts)
            cn = c.normalized() if c.length > 1e-6 else Vector((0.0, 0.0, 1.0))
            f.material_index = face_mat_fn(cn.x, cn.y, cn.z)
        return f

    for i in range(segments):
        j = (i + 1) % segments
        add_face((south, rings[0][j], rings[0][i]))
        add_face((rings[-1][i], rings[-1][j], north))
    for idx in range(len(rings) - 1):
        r0, r1 = rings[idx], rings[idx + 1]
        for i in range(segments):
            j = (i + 1) % segments
            add_face((r0[i], r0[j], r1[j], r1[i]))

    return _finish_bm(bm, name, mat, parent, pos, None, smooth, 0.0, mats=mats)


def heart_points_2d(scale=0.01, count=24):
    """Parametric 2D heart silhouette centered near (0, 0)."""
    pts = []
    for i in range(count):
        t = i * math.tau / count
        x = 16.0 * (math.sin(t) ** 3)
        y = 13.0 * math.cos(t) - 5.0 * math.cos(2.0 * t) - 2.0 * math.cos(3.0 * t) - math.cos(4.0 * t)
        pts.append((x * scale / 16.0, (y + 2.0) * scale / 16.0))
    return pts


def aviator_lens_2d(w=0.056, h=0.044, side=1, count=24):
    """Teardrop aviator lens outline (side=+1 right lens, -1 left lens)."""
    pts = []
    for i in range(count):
        t = i * math.tau / count
        ct, st = math.cos(t), math.sin(t)
        # Flatten top brow, droop outer-bottom teardrop lobe
        y = st * (h * 0.5)
        if y > h * 0.22:
            y = h * 0.22 + (y - h * 0.22) * 0.55
        x = ct * (w * 0.5)
        if st < 0.0:
            x += side * (-st) * (w * 0.10)
            y -= (0.5 + 0.5 * side * ct) * (-st) * (h * 0.14)
        pts.append((x, y))
    return pts
