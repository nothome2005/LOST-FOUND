"""Detailed background airliner: lofted fuselage, wings, engines and gear."""

import math

import bmesh

from modeling import material, mesh, sphere


def _fix_normals(obj):
    data = obj.data
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(data)
    bm.free()


def _part(root, name, vertices, faces, mats, face_mats=None, smooth=True):
    obj = mesh(name, vertices, faces, mats[0], (0, 0, 0), root)
    for mat in mats[1:]:
        obj.data.materials.append(mat)
    if face_mats is not None:
        for polygon, index in zip(obj.data.polygons, face_mats):
            polygon.material_index = index
    for polygon in obj.data.polygons:
        polygon.use_smooth = smooth
    _fix_normals(obj)
    return obj


def _loft(root, name, rings, mats, face_mat, cap_start=None, cap_end=None):
    count = len(rings[0])
    vertices = [point for ring in rings for point in ring]
    faces = []
    face_indexes = []
    for i in range(len(rings) - 1):
        for j in range(count):
            a = i * count + j
            b = i * count + (j + 1) % count
            c = (i + 1) * count + (j + 1) % count
            d = (i + 1) * count + j
            faces.append((a, b, c, d))
            face_indexes.append(face_mat(i, j))
    if cap_start is not None:
        center = len(vertices)
        vertices.append(cap_start)
        for j in range(count):
            faces.append((j, (j + 1) % count, center))
            face_indexes.append(0)
    if cap_end is not None:
        center = len(vertices)
        vertices.append(cap_end)
        base = (len(rings) - 1) * count
        for j in range(count):
            faces.append((base + (j + 1) % count, base + j, center))
            face_indexes.append(0)
    return _part(root, name, vertices, faces, mats, face_indexes)


PROFILE = [
    (-17.85, 0.18), (-17.3, 0.52), (-16.2, 1.02), (-14.6, 1.45),
    (-12.6, 1.72), (-10.5, 1.88), (-8.0, 1.95), (-2.0, 1.98),
    (4.0, 1.98), (9.0, 1.96), (12.0, 1.90), (13.8, 1.80),
    (15.2, 1.64), (16.2, 1.40), (17.0, 1.02), (17.55, 0.55),
    (17.9, 0.03),
]


def _catmull(keys, x):
    xs = [key[0] for key in keys]
    if x <= xs[0]:
        return keys[0][1]
    if x >= xs[-1]:
        return keys[-1][1]
    i = 1
    while i < len(keys) - 1 and xs[i] < x:
        i += 1
    p1, p2 = keys[i - 1], keys[i]
    p0 = keys[i - 2] if i - 2 >= 0 else p1
    p3 = keys[i + 1] if i + 1 < len(keys) else p2
    t = (x - p1[0]) / (p2[0] - p1[0])
    value = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t +
                   (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t * t +
                   (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t * t * t)
    return max(value, 0.02)


def _fuse_radius(x):
    return _catmull(PROFILE, x)


def _fuse_center(x):
    if x >= -9.0:
        return 2.55
    s = min((-9.0 - x) / 8.85, 1.0)
    return 2.55 + 0.55 * s * s


def _fuse_point(x, phi, offset=0.0):
    radius = _fuse_radius(x) + offset
    return x, radius * math.sin(phi), _fuse_center(x) + radius * math.cos(phi)


def _rounded_rect(half_width, half_height, corner, steps=3):
    points = []
    centers = ((half_width - corner, half_height - corner, 0.0),
               (-(half_width - corner), half_height - corner, 90.0),
               (-(half_width - corner), -(half_height - corner), 180.0),
               (half_width - corner, -(half_height - corner), 270.0))
    for cx, cy, start in centers:
        for step in range(steps + 1):
            angle = math.radians(start + 90.0 * step / steps)
            points.append((cx + corner * math.cos(angle), cy + corner * math.sin(angle)))
    return points


def _surface_patch(root, name, mat, x0, phi0, width, height, *,
                   out=0.018, inset=0.02, corner_factor=0.32, ring_width=None):
    radius = _fuse_radius(x0)
    half_height = height / (2.0 * radius)
    half_width = width / 2.0
    corner = min(half_width * corner_factor, half_height * corner_factor)
    outline = _rounded_rect(half_width, half_height, corner)
    count = len(outline)
    if ring_width is None:
        vertices = []
        for offset in (out, -inset):
            for du, dv in outline:
                vertices.append(_fuse_point(x0 + du, phi0 + dv, offset))
        faces = [tuple(range(count)), tuple(range(2 * count - 1, count - 1, -1))]
        for j in range(count):
            a, b = j, (j + 1) % count
            faces.append((a, b, count + b, count + a))
        return _part(root, name, vertices, faces, [mat])
    line = ring_width / (2.0 * radius)
    inner = _rounded_rect(half_width - ring_width / 2.0, half_height - line,
                          max(corner - line, 0.001))
    vertices = []
    for points in (outline, inner):
        for du, dv in points:
            vertices.append(_fuse_point(x0 + du, phi0 + dv, out))
    for points in (outline, inner):
        for du, dv in points:
            vertices.append(_fuse_point(x0 + du, phi0 + dv, -inset))
    outer_a, inner_a, outer_b, inner_b = 0, count, 2 * count, 3 * count
    faces = []
    for j in range(count):
        k = (j + 1) % count
        faces.append((outer_a + j, outer_a + k, inner_a + k, inner_a + j))
        faces.append((outer_b + k, outer_b + j, inner_b + j, inner_b + k))
        faces.append((outer_a + k, outer_a + j, outer_b + j, outer_b + k))
        faces.append((inner_a + j, inner_a + k, inner_b + k, inner_b + j))
    return _part(root, name, vertices, faces, [mat])


def _airfoil(count=16, thickness=0.12, camber=0.02, camber_pos=0.4):
    stations = [0.5 * (1 - math.cos(math.pi * i / count)) for i in range(count + 1)]
    upper, lower = [], []
    for u in stations:
        yt = 5 * thickness * (0.2969 * math.sqrt(u) - 0.1260 * u - 0.3516 * u * u
                              + 0.2843 * u ** 3 - 0.1036 * u ** 4)
        if u < camber_pos:
            yc = camber / (camber_pos * camber_pos) * (2 * camber_pos * u - u * u)
        else:
            yc = camber / ((1 - camber_pos) ** 2) * ((1 - 2 * camber_pos)
                                                     + 2 * camber_pos * u - u * u)
        upper.append((u, yc + yt))
        lower.append((u, yc - yt))
    return upper + list(reversed(lower[1:-1]))


def _horizontal_surface(root, name, sections, mat):
    rings = []
    for y, le, chord, z, thickness in sections:
        rings.append([(le - u * chord, y, z + v * chord) for u, v in _airfoil(thickness=thickness)])
    return _loft(root, name, rings, [mat], lambda i, j: 0,
                 cap_start=(sections[0][1], sections[0][0], sections[0][3]),
                 cap_end=(sections[-1][1] - sections[-1][2], sections[-1][0], sections[-1][3]))


def _vertical_surface(root, name, sections, mat):
    rings = []
    for le, z, chord, y, thickness in sections:
        rings.append([(le - u * chord, y + v * chord, z) for u, v in _airfoil(thickness=thickness)])
    return _loft(root, name, rings, [mat], lambda i, j: 0,
                 cap_start=(sections[0][0], sections[0][3], sections[0][1]),
                 cap_end=(sections[-1][0], sections[-1][3], sections[-1][1]))


def _tube(root, name, start, end, radius_start, radius_end, mat, sides=16):
    ax, ay, az = (end[i] - start[i] for i in range(3))
    length = math.sqrt(ax * ax + ay * ay + az * az)
    dx, dy, dz = ax / length, ay / length, az / length
    if abs(dz) > 0.95:
        ux, uy, uz = 1.0, 0.0, 0.0
    else:
        ux, uy, uz = 0.0, 0.0, 1.0
    vx, vy, vz = dy * uz - dz * uy, dz * ux - dx * uz, dx * uy - dy * ux
    vlength = math.sqrt(vx * vx + vy * vy + vz * vz)
    vx, vy, vz = vx / vlength, vy / vlength, vz / vlength
    ux, uy, uz = vy * dz - vz * dy, vz * dx - vx * dz, vx * dy - vy * dx
    rings = []
    for (px, py, pz), radius in ((start, radius_start), (end, radius_end)):
        rings.append([(px + radius * (ux * math.cos(a) + vx * math.sin(a)),
                       py + radius * (uy * math.cos(a) + vy * math.sin(a)),
                       pz + radius * (uz * math.cos(a) + vz * math.sin(a)))
                      for a in (j * math.tau / sides for j in range(sides))])
    return _loft(root, name, rings, [mat], lambda i, j: 0, cap_start=start, cap_end=end)


def _wheel(root, name, x, y, z, radius, width, tire, hub_mat):
    rings = []
    for side_y in (y - width / 2, y + width / 2):
        rings.append([(x + radius * math.cos(a), side_y, z + radius * math.sin(a))
                      for a in (j * math.tau / 20 for j in range(20))])
    _loft(root, name, rings, [tire], lambda i, j: 0,
          cap_start=(x, y - width / 2, z), cap_end=(x, y + width / 2, z))
    _tube(root, name + "Hub", (x, y - width / 2 - 0.005, z),
          (x, y + width / 2 + 0.005, z), radius * 0.42, radius * 0.42, hub_mat, 14)


def _blade(root, name, x, z, height, mat, upward=True):
    sign = 1 if upward else -1
    verts = [(x - 0.20, 0.0, z), (x + 0.20, 0.0, z),
             (x + 0.06, 0.0, z + sign * height), (x - 0.06, 0.0, z + sign * height),
             (x - 0.20, -0.018, z), (x + 0.20, -0.018, z),
             (x + 0.06, -0.018, z + sign * height), (x - 0.06, -0.018, z + sign * height)]
    faces = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1),
             (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    return _part(root, name, verts, faces, [mat])


def build_airliner(root, m):
    nav_red = material("nav_red", "c21508", .4, 0.0, 4.0)
    nav_green = material("nav_green", "08c23a", .4, 0.0, 4.0)

    segments = 56
    stations = [-17.9 + i * 35.8 / 130 for i in range(131)]
    rings = []
    for x in stations:
        radius = _fuse_radius(x)
        rings.append([(x, radius * math.sin(j * math.tau / segments),
                       _fuse_center(x) + radius * math.cos(j * math.tau / segments))
                      for j in range(segments)])

    def fuselage_mat(i, j):
        angle = abs(((j + 0.5) / segments) * 360.0)
        phi = min(angle, 360.0 - angle)
        if 66.0 <= phi <= 75.0:
            return 1
        if phi >= 108.0:
            return 0
        return 2

    _loft(root, "Fuselage", rings, [m["skin"], m["livery"], m["white"]], fuselage_mat,
          cap_start=(-17.96, 0.0, _fuse_center(-17.9)),
          cap_end=(17.94, 0.0, _fuse_center(17.9)))

    door_stations = (10.7, 1.55, -1.35, -8.7)
    for side in (1, -1):
        suffix = "R" if side < 0 else "L"
        phi_window = math.radians(59.0) * side
        x = -10.35
        while x <= 11.7:
            if all(abs(x - door) > 0.72 for door in door_stations):
                _surface_patch(root, "Window_%s_%03d" % (suffix, int((x + 20) * 100)),
                               m["glass"], x, phi_window, 0.30, 0.24,
                               out=0.012, inset=0.02, corner_factor=0.3)
            x += 0.58
        for door in (10.7, -8.7):
            _surface_patch(root, "Door_%s_%d" % (suffix, int(door * 10)), m["dark"], door,
                           math.radians(57.0) * side, 0.88, 1.86,
                           out=0.013, inset=0.02, corner_factor=0.22, ring_width=0.045)
        for exit_door in (1.55, -1.35):
            _surface_patch(root, "Exit_%s_%d" % (suffix, int(exit_door * 10)), m["dark"],
                           exit_door, math.radians(57.0) * side, 0.56, 0.95,
                           out=0.013, inset=0.02, corner_factor=0.25, ring_width=0.04)
        for index, cargo in enumerate((9.2, 2.6)):
            _surface_patch(root, "Cargo_%s_%d" % (suffix, index), m["dark"], cargo,
                           math.radians(-98.0 + 8.0 * index) * side, 1.15, 0.95,
                           out=0.013, inset=0.02, corner_factor=0.2, ring_width=0.045)

        xs = (14.95, 15.3, 15.65, 16.0, 16.2, 16.38)
        angles = (10.0, 20.0, 30.0, 40.0, 50.0, 62.0)
        vertices = []
        for x in xs:
            for angle in angles:
                vertices.append(_fuse_point(x, math.radians(angle) * side, 0.035))
        offset = len(vertices)
        for x in xs:
            for angle in angles:
                vertices.append(_fuse_point(x, math.radians(angle) * side, -0.03))
        count = len(angles)
        faces = []
        for i in range(len(xs) - 1):
            for j in range(count - 1):
                faces.append((i * count + j, i * count + j + 1,
                              (i + 1) * count + j + 1, (i + 1) * count + j))
                faces.append((offset + (i + 1) * count + j, offset + (i + 1) * count + j + 1,
                              offset + i * count + j + 1, offset + i * count + j))
            faces.append((i * count, offset + i * count, offset + (i + 1) * count,
                          (i + 1) * count))
            faces.append(((i + 1) * count + count - 1, offset + (i + 1) * count + count - 1,
                          offset + i * count + count - 1, i * count + count - 1))
        for j in range(count - 1):
            faces.append((j + 1, offset + j + 1, offset + j, j))
            faces.append(((len(xs) - 1) * count + j, offset + (len(xs) - 1) * count + j,
                          offset + (len(xs) - 1) * count + j + 1,
                          (len(xs) - 1) * count + j + 1))
        _part(root, "Cockpit_" + suffix, vertices, faces, [m["glass"]])

    _loft(root, "APU", [[(-17.55, 0.26 * math.sin(a), _fuse_center(-17.55) + 0.26 * math.cos(a))
                         for a in (j * math.tau / 20 for j in range(20))],
                        [(-18.05, 0.17 * math.sin(a), _fuse_center(-17.55) + 0.02
                          + 0.17 * math.cos(a)) for a in (j * math.tau / 20 for j in range(20))]],
          [m["dark"]], lambda i, j: 0)

    span = 14.5

    def wing_section(s, side):
        y = 1.7 + s * span
        return ((y * side), 3.2 - 6.8 * s, 6.2 - 4.85 * s,
                1.7 + (y - 1.7) * math.tan(math.radians(5.0)), 0.13 - 0.045 * s)

    for side in (1, -1):
        sections = [wing_section(s, side) for s in (0.0, 0.18, 0.36, 0.54, 0.72, 0.88, 1.0)]
        _horizontal_surface(root, "Wing_%d" % side, sections, m["white"])
        tip_y, tip_le, _, tip_z, _ = sections[-1]
        _vertical_surface(root, "Winglet_%d" % side,
                          [(tip_le, tip_z, 1.15, tip_y, 0.10),
                           (tip_le - 0.25, tip_z + 0.8, 0.95, tip_y + 0.16 * side, 0.09),
                           (tip_le - 0.45, tip_z + 1.5, 0.6, tip_y + 0.35 * side, 0.08)],
                          m["livery"])
        sphere("NavLight_%d" % side, (tip_le - 0.5, tip_y + 0.36 * side, tip_z + 1.55),
               (0.18, 0.18, 0.18), nav_red if side > 0 else nav_green, root,
               segments=10, belts=6)
        for fairing_y in (4.4, 7.6, 10.6):
            s = (fairing_y - 1.7) / span
            _, le, chord, z, _ = wing_section(s, side)
            sphere("FlapFairing_%d_%d" % (side, int(fairing_y)),
                   (le - chord + 0.75, fairing_y * side, z - 0.26),
                   (1.9, 0.32, 0.40), m["white"], root, segments=12, belts=6)

        stabilizer = []
        for s in (0.0, 0.3, 0.6, 0.85, 1.0):
            y = 0.9 + s * 5.6
            stabilizer.append((y * side, -13.35 - 2.55 * s, 3.7 - 2.4 * s,
                               3.95 + s * 0.55, 0.12 - 0.03 * s))
        _horizontal_surface(root, "Stabilizer_%d" % side, stabilizer, m["white"])

        engine_y = 5.5 * side
        engine_z = 1.30
        profile = ((2.32, 0.84), (2.18, 0.91), (1.70, 0.97), (0.70, 0.98),
                   (-0.30, 0.94), (-1.05, 0.86), (-1.55, 0.72), (-1.95, 0.52))
        nacelle_rings = []
        for x, radius in profile:
            nacelle_rings.append([(x, engine_y + radius * math.sin(a),
                                   engine_z + radius * math.cos(a))
                                  for a in (j * math.tau / 28 for j in range(28))])
        _loft(root, "Nacelle_%d" % side, nacelle_rings, [m["white"], m["steel_dark"]],
              lambda i, j: 1 if i == 0 else 0,
              cap_start=(profile[0][0] + 0.01, engine_y, engine_z),
              cap_end=(profile[-1][0] - 0.01, engine_y, engine_z))
        fan_rings = [[(2.20, engine_y + 0.78 * math.sin(a), engine_z + 0.78 * math.cos(a))
                      for a in (j * math.tau / 28 for j in range(28))],
                     [(2.26, engine_y + 0.55 * math.sin(a), engine_z + 0.55 * math.cos(a))
                      for a in (j * math.tau / 28 for j in range(28))]]
        _loft(root, "FanFace_%d" % side, fan_rings, [m["dark"]], lambda i, j: 0,
              cap_start=(2.22, engine_y, engine_z), cap_end=(2.28, engine_y, engine_z))
        spinner_rings = [[(2.28, engine_y + 0.16 * math.sin(a), engine_z + 0.16 * math.cos(a))
                          for a in (j * math.tau / 16 for j in range(16))],
                         [(2.62, engine_y + 0.02 * math.sin(a), engine_z + 0.02 * math.cos(a))
                          for a in (j * math.tau / 16 for j in range(16))]]
        _loft(root, "Spinner_%d" % side, spinner_rings, [m["steel_dark"]], lambda i, j: 0,
              cap_start=(2.30, engine_y, engine_z), cap_end=(2.64, engine_y, engine_z))
        exhaust_rings = [[(x, engine_y + radius * math.sin(a), engine_z + radius * math.cos(a))
                          for a in (j * math.tau / 24 for j in range(24))]
                         for x, radius in ((-1.9, 0.45), (-2.55, 0.30), (-2.75, 0.10))]
        _loft(root, "Exhaust_%d" % side, exhaust_rings, [m["dark"]], lambda i, j: 0,
              cap_start=(-1.85, engine_y, engine_z), cap_end=(-2.80, engine_y, engine_z))
        pylon_verts = []
        for x, half in ((-1.15, 0.86), (1.45, 0.86)):
            for dy, dz in ((-0.16, 0.0), (0.16, 0.0), (0.10, 0.85), (-0.10, 0.85)):
                pylon_verts.append((x, engine_y + dy, engine_z + 0.55 + dz))
        pylon_faces = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1),
                       (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        _part(root, "Pylon_%d" % side, pylon_verts, pylon_faces, [m["white"]])

    fin = []
    for s in (0.0, 0.2, 0.4, 0.6, 0.8, 1.0):
        fin.append((-11.9 - 3.55 * s, 3.95 + s * 3.3, 5.9 - 4.0 * s, 0.0, 0.11 - 0.03 * s))
    _vertical_surface(root, "Fin", fin, m["livery"])

    sphere("BellyFairing", (-0.6, 0.0, 1.32), (12.4, 4.04, 1.7), m["white"], root,
           segments=28, belts=16)

    _tube(root, "NoseStrut", (12.9, 0.0, 1.05), (12.9, 0.0, 0.40), 0.09, 0.07, m["steel_dark"], 12)
    for wheel_y in (-0.24, 0.24):
        _wheel(root, "NoseWheel_%d" % int(wheel_y * 100), 12.9, wheel_y, 0.36, 0.36, 0.18,
               m["rubber"], m["steel_dark"])
    for side in (1, -1):
        leg_y = 2.62 * side
        _tube(root, "MainStrut_%d" % side, (-1.2, leg_y, 1.35), (-1.2, leg_y, 0.52),
              0.13, 0.10, m["steel_dark"], 12)
        _tube(root, "MainAxle_%d" % side, (-1.2, leg_y - 0.42, 0.52), (-1.2, leg_y + 0.42, 0.52),
              0.07, 0.07, m["steel_dark"], 10)
        for wheel_y in (leg_y - 0.30, leg_y + 0.30):
            _wheel(root, "MainWheel_%d_%d" % (side, int(wheel_y * 100)), -1.2, wheel_y,
                   0.50, 0.50, 0.28, m["rubber"], m["steel_dark"])
        verts = [(-1.75, leg_y - 0.30, 0.95), (-0.65, leg_y - 0.30, 0.95),
                 (-0.65, leg_y + 0.30, 0.95), (-1.75, leg_y + 0.30, 0.95),
                 (-1.75, leg_y - 0.26, 1.42), (-0.65, leg_y - 0.26, 1.42),
                 (-0.65, leg_y + 0.26, 1.42), (-1.75, leg_y + 0.26, 1.42)]
        faces = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1),
                 (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        _part(root, "GearDoor_%d" % side, verts, faces, [m["white"]])

    _blade(root, "AntennaTop1", 6.0, 4.50, 0.34, m["steel_dark"])
    _blade(root, "AntennaTop2", -4.5, 4.50, 0.28, m["steel_dark"])
    _blade(root, "AntennaBottom", 3.0, 0.58, 0.30, m["steel_dark"], upward=False)
    sphere("BeaconTop", (-3.9, 0.0, 4.56), (0.18, 0.18, 0.18), nav_red, root,
           segments=10, belts=6)

    for obj in list(root.children_recursive):
        if obj.type == "MESH":
            _fix_normals(obj)
            for polygon in obj.data.polygons:
                polygon.use_smooth = True
