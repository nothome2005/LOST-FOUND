"""High-craft sculpted ski mittens builder with seamless all-quad topology and packed PBR textures."""

import math
import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
import numpy as np

from find_mesh import _finish_bm, rounded_box, sweep_tube, torus
from modeling import empty, material


def _bake_uv_textures(obj, shell_mat, grip_mat):
    """Rasterize smooth ripstop nylon shell, recessed quilt AO, and hex-grip textures."""
    me = obj.data
    me.calc_loop_triangles()
    uv_layer = me.uv_layers.active.data

    size_shell = 512
    size_grip = 256
    shell_buf = np.zeros((size_shell, size_shell, 3), dtype=np.float32)
    shell_mask = np.zeros((size_shell, size_shell), dtype=bool)
    grip_buf = np.zeros((size_grip, size_grip, 3), dtype=np.float32)
    grip_mask = np.zeros((size_grip, size_grip), dtype=bool)

    c_shell = np.array([0.30, 0.52, 0.65], dtype=np.float32)     # Alpine blue membrane
    c_side = np.array([0.21, 0.38, 0.49], dtype=np.float32)      # Deeper slate-petrol gussets
    c_cuff = np.array([0.14, 0.18, 0.22], dtype=np.float32)      # Charcoal gauntlet cuff
    c_seam = np.array([0.11, 0.17, 0.23], dtype=np.float32)      # Soft quilted crease shadow
    c_grip = np.array([0.108, 0.130, 0.156], dtype=np.float32)   # Charcoal leather grip
    c_grip_hi = np.array([0.150, 0.180, 0.214], dtype=np.float32)

    for tri in me.loop_triangles:
        mat_idx = tri.material_index
        if mat_idx not in (0, 1):
            continue
        res = size_shell if mat_idx == 0 else size_grip
        buf = shell_buf if mat_idx == 0 else grip_buf
        mask = shell_mask if mat_idx == 0 else grip_mask

        uvs = np.array([uv_layer[li].uv[:] for li in tri.loops], dtype=np.float32)
        pts = np.array([me.vertices[vi].co[:] for vi in tri.vertices], dtype=np.float32)
        nrm = np.array([me.vertices[vi].normal[:] for vi in tri.vertices], dtype=np.float32)

        px = uvs[:, 0] * (res - 1)
        py = uvs[:, 1] * (res - 1)
        x0 = max(0, int(math.floor(px.min())) - 1)
        x1 = min(res - 1, int(math.ceil(px.max())) + 1)
        y0 = max(0, int(math.floor(py.min())) - 1)
        y1 = min(res - 1, int(math.ceil(py.max())) + 1)
        if x1 < x0 or y1 < y0:
            continue

        det = (py[1] - py[2]) * (px[0] - px[2]) + (px[2] - px[1]) * (py[0] - py[2])
        if abs(det) < 1e-6:
            continue

        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        w0 = ((py[1] - py[2]) * (gx - px[2]) + (px[2] - px[1]) * (gy - py[2])) / det
        w1 = ((py[2] - py[0]) * (gx - px[2]) + (px[0] - px[2]) * (gy - py[2])) / det
        w2 = 1.0 - w0 - w1
        inside = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
        if not np.any(inside):
            continue

        iw0, iw1, iw2 = w0[inside], w1[inside], w2[inside]
        p3 = iw0[:, None] * pts[0] + iw1[:, None] * pts[1] + iw2[:, None] * pts[2]
        pn = iw0[:, None] * nrm[0] + iw1[:, None] * nrm[1] + iw2[:, None] * nrm[2]
        x, y = p3[:, 0], p3[:, 1]

        if mat_idx == 0:
            # Smooth side gusset color-blocking
            side_t = np.clip((np.abs(pn[:, 0]) - 0.56) * 2.8, 0.0, 1.0)
            col = c_shell[None, :] * (1.0 - side_t[:, None]) + c_side[None, :] * side_t[:, None]

            # Cuff color blocking (clean transition at wrist piping y = -0.032)
            cuff_t = np.clip((-0.031 - y) / 0.0020, 0.0, 1.0)
            col = col * (1.0 - cuff_t[:, None]) + c_cuff[None, :] * cuff_t[:, None]

            # Subtle ripstop micro-weave
            weave = 0.5 * (np.sin(x * 1100.0) ** 6 + np.sin(y * 1100.0) ** 6)
            col *= (1.0 - 0.024 * weave[:, None])

            # Soft cuff vertical quilt shading
            cuff_rib = np.exp(-((np.sin(x * 165.0)) ** 2) * 14.0) * cuff_t
            col *= (1.0 - 0.07 * cuff_rib[:, None])

            # Smooth anti-aliased recessed quilt channel shading (no jagged lines)
            b1 = -0.011 + 0.05 * x * x + 0.05 * x
            b2 = 0.011 + 0.05 * x * x + 0.05 * x
            b3 = 0.033 + 0.05 * x * x + 0.04 * x
            in_dorsal = (y > -0.028) & (y < 0.046) & (pn[:, 2] > 0.25)
            d1, d2, d3 = np.abs(y - b1), np.abs(y - b2), np.abs(y - b3)
            groove = (np.exp(-(d1 / 0.0022) ** 2) + np.exp(-(d2 / 0.0022) ** 2)
                      + np.exp(-(d3 / 0.0022) ** 2)) * in_dorsal
            col = col * (1.0 - 0.24 * groove[:, None]) + c_seam[None, :] * (0.24 * groove[:, None])
        else:
            # Pebbled diamond/hex tactical grip leather
            d_a = np.sin((x + y) * 1250.0)
            d_b = np.sin((x - y) * 1250.0)
            cell = np.clip(0.5 + 0.5 * d_a * d_b, 0.0, 1.0)
            col = c_grip[None, :] * (1.0 - cell[:, None]) + c_grip_hi[None, :] * cell[:, None]

        yy, xx = gy[inside], gx[inside]
        buf[yy, xx] = np.clip(col, 0.0, 1.0)
        mask[yy, xx] = True

    def _upload(name, buf, mask, target_mat):
        filled = buf.copy()
        cur_mask = mask.copy()
        for _ in range(3):
            if np.all(cur_mask):
                break
            acc = np.zeros_like(filled)
            cnt = np.zeros(cur_mask.shape, dtype=np.float32)
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                sm = np.roll(cur_mask, (dy, dx), axis=(0, 1))
                sb = np.roll(filled, (dy, dx), axis=(0, 1))
                acc += sb * sm[:, :, None]
                cnt += sm
            fill = (~cur_mask) & (cnt > 0)
            filled[fill] = acc[fill] / cnt[fill, None]
            cur_mask |= fill

        h, w = filled.shape[:2]
        rgba = np.ones((h, w, 4), dtype=np.float32)
        rgba[:, :, :3] = filled
        img = bpy.data.images.new(name, width=w, height=h, alpha=False)
        img.pixels.foreach_set(rgba.ravel())
        img.pack()
        nodes = target_mat.node_tree.nodes
        bsdf = nodes.get("Principled BSDF")
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = img
        tex.location = (bsdf.location.x - 320, bsdf.location.y)
        target_mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    _upload("SkiMittensShellTex", shell_buf, shell_mask, shell_mat)
    _upload("SkiMittensGripTex", grip_buf, grip_mask, grip_mat)


def _build_mitten_shell_mesh(name, mats, root, *, curl_scale=1.0):
    """Build one seamless all-quad right-hand ski mitten shell (hollow cuff + broad dome + thumb)."""
    bm = bmesh.new()

    # 10 top columns from Pinky outer (+X, k=0) to Index inner (-X, k=9) -> 20-vert ring
    n_top = 10
    n_ring = 20
    u_cols = [1.0 - 2.0 * k / (n_top - 1) for k in range(n_top)]  # +1 .. -1

    # Broad curved U-dome sweep: Pinky side sweeps gracefully back while toe box stays wide & semicircular
    tip_sweep = [-0.009, -0.003, 0.001, 0.004, 0.005, 0.005, 0.004, 0.001, -0.002, -0.006]

    def make_ring(y_base, rx, z_center, rz_top, rz_bot, tip_blend=0.0, arch=0.002, y_skew=0.0):
        verts = []
        for k, u in enumerate(u_cols):
            ang_u = math.acos(max(-1.0, min(1.0, u)))
            su = math.sin(ang_u)
            x = rx * u * (1.0 - 0.03 * (k in (0, n_top - 1)))
            if k in (0, n_top - 1):
                z = z_center + 0.30 * rz_top
            else:
                z = z_center + rz_top * (su ** 0.72) + arch * (1.0 - u * u)
            y = y_base + tip_blend * tip_sweep[k] + y_skew * u
            verts.append(bm.verts.new((x, y, z)))
        for k in range(n_top - 1, -1, -1):
            u = u_cols[k]
            ang_u = math.acos(max(-1.0, min(1.0, u)))
            su = math.sin(ang_u)
            x = rx * u * (1.0 - 0.03 * (k in (0, n_top - 1)))
            if k in (0, n_top - 1):
                z = z_center - 0.30 * rz_bot
            else:
                z = z_center - rz_bot * (su ** 0.72)
            y = y_base + tip_blend * tip_sweep[k] + y_skew * u
            verts.append(bm.verts.new((x, y, z)))
        return verts

    # Plush rounded U-shaped toe-box rings (broad rounded mitten front, never pointy!)
    ring_specs = [
        # (y_base, rx, z_center, rz_top, rz_bot, tip_blend, arch, y_skew)
        (-0.045, 0.0245, 0.0180, 0.0065, 0.0065, 0.00, 0.000, 0.0),     # 0: deep cuff lining
        (-0.075, 0.0315, 0.0190, 0.0135, 0.0135, 0.00, 0.001, 0.0),     # 1: inner rolled lip
        (-0.076, 0.0345, 0.0190, 0.0165, 0.0165, 0.00, 0.002, 0.0),     # 2: outer rolled lip
        (-0.056, 0.0332, 0.0198, 0.0176, 0.0170, 0.00, 0.003, 0.0),     # 3: gauntlet puff
        (-0.034, 0.0302, 0.0185, 0.0155, 0.0148, 0.00, 0.002, 0.0),     # 4: cinched wrist waist
        (-0.016, 0.0345, 0.0195, 0.0182, 0.0162, 0.10, 0.003, -0.001),  # 5: palm heel (thumb back)
        (0.004, 0.0375, 0.0202, 0.0196, 0.0165, 0.22, 0.004, -0.002),   # 6: palm mid (thumb front)
        (0.021, 0.0382, 0.0200, 0.0192, 0.0160, 0.48, 0.004, -0.002),   # 7: dorsal baffle / knuckles
        (0.038, 0.0370, 0.0180 - 0.001 * curl_scale, 0.0170, 0.0142, 0.70, 0.003, -0.002),  # 8: upper dome
        (0.050, 0.0352, 0.0146 - 0.002 * curl_scale, 0.0134, 0.0114, 0.86, 0.002, -0.002),  # 9: leather cap seam
        (0.059, 0.0305, 0.0106 - 0.003 * curl_scale, 0.0090, 0.0080, 0.94, 0.001, -0.001),  # 10: broad rounded front
        (0.064, 0.0232, 0.0082 - 0.003 * curl_scale, 0.0050, 0.0046, 0.90, 0.000, -0.001),  # 11: broad toe rim
    ]
    rings = [make_ring(*spec) for spec in ring_specs]

    idx_side_top = n_top - 1  # 9
    idx_side_bot = n_top      # 10

    # Nudge index side wall on rings 4..6 for ergonomic thumb gusset opening
    for ri, dy in ((4, 0.005), (5, 0.002), (6, 0.001)):
        rings[ri][idx_side_top].co.y += dy
        rings[ri][idx_side_bot].co.y += dy

    def body_mat(ring_idx, col_i):
        if ring_idx == 0:
            return 2  # rubber_dark inner fleece lining
        if ring_idx >= 9:
            return 1  # GloveGrip wrapped leather nose cap
        if ring_idx >= 4 and idx_side_top <= col_i <= (n_ring - 2):
            return 1  # GloveGrip full palmar underside
        return 0      # GloveShell

    for r in range(len(rings) - 1):
        r0, r1 = rings[r], rings[r + 1]
        for i in range(n_ring):
            j = (i + 1) % n_ring
            if i == idx_side_top and r in (4, 5):
                continue
            f = bm.faces.new((r0[i], r1[i], r1[j], r0[j]))
            f.material_index = body_mat(r, i)

    # Cap deep cuff interior (ring 0)
    r_deep = rings[0]
    for k in range(n_top - 1):
        f = bm.faces.new((r_deep[k], r_deep[k + 1], r_deep[n_ring - 1 - k - 1], r_deep[n_ring - 1 - k]))
        f.material_index = 2

    # Broad semicircular front dome cap (wide plush rounded nose, zero pinch!)
    r_tip = rings[-1]
    for k in range(n_top):
        u = u_cols[k]
        dome_push = 0.0056 * math.sqrt(max(0.0, 1.0 - u * u))
        r_tip[k].co.y += dome_push
        r_tip[n_ring - 1 - k].co.y += dome_push
    for k in range(n_top - 1):
        f = bm.faces.new((r_tip[k + 1], r_tip[k], r_tip[n_ring - 1 - k], r_tip[n_ring - 1 - k - 1]))
        f.material_index = 1

    # Plump 3D sculpted opposable thumb branching seamlessly from the side gusset
    th_base = [rings[4][idx_side_top], rings[4][idx_side_bot], rings[5][idx_side_bot],
               rings[6][idx_side_bot], rings[6][idx_side_top], rings[5][idx_side_top]]
    th_stations = [
        ((-0.0415, -0.001, 0.0176), (-0.42, 0.88, -0.14), 0.0124, 0.0088),
        ((-0.0475, 0.016, 0.0136), (-0.16, 0.95, -0.22), 0.0108, 0.0080),
        ((-0.0468, 0.031, 0.0092), (0.08, 0.96, -0.24), 0.0072, 0.0056),
    ]
    th_profile = [(-0.86, 0.56), (-0.86, -0.56), (0.0, -1.0), (0.86, -0.56), (0.86, 0.56), (0.0, 1.0)]
    th_rings = [th_base]
    for c_pt, tang, rw, rt in th_stations:
        c_vec = Vector(c_pt)
        t_vec = Vector(tang).normalized()
        n_vec = (Vector((0.0, 0.0, 1.0)) - t_vec * t_vec.z).normalized()
        b_vec = t_vec.cross(n_vec).normalized()
        sec = [bm.verts.new(c_vec + b_vec * (ub * rw) + n_vec * (un * rt))
               for ub, un in th_profile]
        th_rings.append(sec)

    for s in range(len(th_rings) - 1):
        r0, r1 = th_rings[s], th_rings[s + 1]
        for i in range(6):
            j = (i + 1) % 6
            f = bm.faces.new((r0[i], r1[i], r1[j], r0[j]))
            f.material_index = 1 if (s >= 2 or i in (1, 2, 3)) else 0

    th_tip = th_rings[-1]
    th_tip[2].co.y += 0.0018
    th_tip[5].co.y += 0.0018
    for quad in ((th_tip[5], th_tip[4], th_tip[3], th_tip[2]),
                 (th_tip[0], th_tip[5], th_tip[2], th_tip[1])):
        f = bm.faces.new(quad)
        f.material_index = 1

    # Clean UV seams along side walls and cuff lip before subdivision
    for v_idx in (0, idx_side_top, idx_side_bot, n_ring - 1):
        for r in range(1, len(rings) - 1):
            e = bm.edges.get((rings[r][v_idx], rings[r + 1][v_idx]))
            if e is not None:
                e.seam = True
    for i in range(n_ring):
        e = bm.edges.get((rings[1][i], rings[1][(i + 1) % n_ring]))
        if e is not None:
            e.seam = True

    assert all(e.is_manifold for e in bm.edges), "Mitten cage must be 100% manifold!"
    obj = _finish_bm(bm, name, mats[0], root, (0, 0, 0), None, True, 0.0, mats=mats)

    sub = obj.modifiers.new("SmoothShell", "SUBSURF")
    sub.levels = sub.render_levels = 1
    sub.uv_smooth = "PRESERVE_CORNERS"
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=sub.name)

    # Sculpt 3 plush quilted puffer pillows across dorsal mitten back & soft floor contact
    for v in obj.data.vertices:
        p = v.co
        if p.z > 0.022 and -0.028 < p.y < 0.046:
            b1 = -0.011 + 0.05 * p.x * p.x + 0.05 * p.x
            b2 = 0.011 + 0.05 * p.x * p.x + 0.05 * p.x
            b3 = 0.033 + 0.05 * p.x * p.x + 0.04 * p.x
            dip = (math.exp(-((p.y - b1) / 0.0023) ** 2)
                   + math.exp(-((p.y - b2) / 0.0023) ** 2)
                   + math.exp(-((p.y - b3) / 0.0023) ** 2))
            puff = (math.exp(-((p.y - (b1 + b2) * 0.5) / 0.0085) ** 2)
                    + math.exp(-((p.y - (b2 + b3) * 0.5) / 0.0085) ** 2))
            p.z += 0.0016 * puff - 0.0019 * dip
        if p.z < 0.0035:
            # C1-smooth cushion floor contact without sharp clamping creases
            t = (0.0035 - p.z) / 0.0035
            p.z = max(0.0002, p.z + (0.0004 - p.z) * (t * t * 0.55))

    obj.data.update()
    return obj


def _unwrap_mitten(obj):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.025)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)
    obj["preserve_uvs"] = True


def _ray_dorsal(bvh, points, offset):
    out = []
    for pt in points:
        p = Vector(pt)
        hit, hit_n, _, _ = bvh.ray_cast(Vector((p.x, p.y, 0.06)), Vector((0, 0, -1)), 0.08)
        if hit is not None and hit_n.z > 0.35:
            out.append(tuple(hit + hit_n.normalized() * offset))
    return out


def _add_mitten_details(mitten_root, shell_obj, m, side):
    """Add full 360 wrist piping, cinch strap with threaded steel D-loop, cord-lock, tag, and clip ring."""
    mesh_data = shell_obj.data
    bvh = BVHTree.FromPolygons([v.co for v in mesh_data.vertices],
                               [p.vertices[:] for p in mesh_data.polygons])

    # 1. Full 360-degree flush aviation-orange seam piping along cuff-to-shell junction
    pipe_pts = []
    for k in range(18):
        ang = k * math.tau / 18.0
        ca, sa = math.cos(ang), math.sin(ang)
        probe = Vector((0.032 * ca, -0.032, 0.019 + 0.017 * sa))
        hit, hn, _, _ = bvh.ray_cast(probe + Vector((ca, 0, sa)) * 0.03, -Vector((ca, 0, sa)), 0.08)
        if hit is not None:
            pipe_pts.append(tuple(hit + hn.normalized() * 0.0005))
    if len(pipe_pts) >= 8:
        sweep_tube(f"WristPiping_{side}", pipe_pts, 0.0010, m["orange"], mitten_root, sides=5, closed=True)

    # 2. Contoured Velcro wrist cinch strap wrapping snugly around wrist waist
    strap_pts = []
    for k in range(12):
        ang = math.radians(-22.0 + 224.0 * (k / 11.0))
        ca, sa = math.cos(ang), math.sin(ang)
        probe = Vector((0.032 * ca, -0.040, 0.019 + 0.017 * sa))
        hit, hn, _, _ = bvh.ray_cast(probe + Vector((ca, 0, sa)) * 0.03, -Vector((ca, 0, sa)), 0.08)
        if hit is not None:
            strap_pts.append(tuple(hit + hn.normalized() * 0.0011))
    if len(strap_pts) >= 6:
        sweep_tube(f"WristStrap_{side}", strap_pts, 0.0038, m["rubber_dark"], mitten_root,
                   sides=6, scale_y=0.32)

    # Steel rectangular keeper D-loop embedded cleanly around the strap on outer side (+X)
    hit_ring, hn_ring, _, _ = bvh.ray_cast(Vector((0.055, -0.040, 0.020)), Vector((-1, 0, 0)), 0.05)
    ring_pos = (hit_ring + hn_ring.normalized() * 0.0003) if hit_ring is not None else Vector((0.031, -0.040, 0.020))
    d_pts = [
        (ring_pos.x - 0.0018, ring_pos.y - 0.0044, ring_pos.z - 0.0015),
        (ring_pos.x - 0.0018, ring_pos.y + 0.0044, ring_pos.z - 0.0015),
        (ring_pos.x + 0.0014, ring_pos.y + 0.0044, ring_pos.z + 0.0015),
        (ring_pos.x + 0.0014, ring_pos.y - 0.0044, ring_pos.z + 0.0015),
    ]
    sweep_tube(f"StrapDLoop_{side}", d_pts, 0.0009, m["steel"], mitten_root, sides=5, closed=True)

    # Tapered aviation-orange Velcro pull tab on dorsal end of strap
    tab_pts = _ray_dorsal(bvh, [(0.001, -0.040, 0.038), (0.011, -0.040, 0.037),
                                (0.019, -0.040, 0.034)], 0.0020)
    if len(tab_pts) == 3:
        tab_pts[-1] = (tab_pts[-1][0], tab_pts[-1][1], tab_pts[-1][2] + 0.0008)
        sweep_tube(f"PullTab_{side}", tab_pts, [0.0041, 0.0039, 0.0033], m["orange"], mitten_root,
                   sides=6, scale_y=0.30)

    # 3. Snug storm-cuff hem cord & tucked mini cord-lock toggle along outer cuff edge
    hem_hit, hem_n, _, _ = bvh.ray_cast(Vector((0.055, -0.070, 0.022)), Vector((-1, 0, 0)), 0.05)
    if hem_hit is not None:
        nrm = hem_n.normalized()
        cord_p = [
            tuple(hem_hit - nrm * 0.0006),
            tuple(hem_hit + nrm * 0.0018 + Vector((0.0, -0.0018, 0.0))),
        ]
        sweep_tube(f"HemDrawcord_{side}", cord_p, 0.00085, m["rubber_dark"], mitten_root, sides=5)
        t_pos = tuple(hem_hit + nrm * 0.0026 + Vector((0.0, -0.0022, 0.0)))
        rounded_box(f"CordLock_{side}", t_pos, (0.0038, 0.0034, 0.0032), m["rubber_dark"],
                    mitten_root, bevel=0.0007, segments=1, rotation=(0.15, 0.25, -0.25))
        rounded_box(f"CordLockBtn_{side}", (t_pos[0] + 0.0015, t_pos[1], t_pos[2]),
                    (0.0014, 0.0018, 0.0018), m["orange"], mitten_root, bevel=0.0003, segments=1)

    # 4. Flush woven two-tone alpine patch on outer cuff corner
    tag_pts = _ray_dorsal(bvh, [(0.020, -0.054, 0.036), (0.020, -0.065, 0.035)], 0.0007)
    if len(tag_pts) == 2:
        sweep_tube(f"BrandTag_{side}", tag_pts, 0.0033, m["rubber_dark"], mitten_root, sides=6, scale_y=0.20)
        tag_hi = _ray_dorsal(bvh, [(0.020, -0.056, 0.036), (0.020, -0.061, 0.035)], 0.0012)
        if len(tag_hi) == 2:
            sweep_tube(f"BrandTagStripe_{side}", tag_hi, 0.0022, m["orange"], mitten_root, sides=6, scale_y=0.20)

    # 5. Inner cuff sewn webbing loop + steel split-ring (-X inner seam)
    inner_hit, _, _, _ = bvh.ray_cast(Vector((-0.055, -0.056, 0.017)), Vector((1, 0, 0)), 0.05)
    anchor_pt = inner_hit if inner_hit is not None else Vector((-0.031, -0.056, 0.017))
    tab_loop = [
        tuple(anchor_pt + Vector((0.002, -0.0028, 0.0))),
        tuple(anchor_pt + Vector((-0.0042, -0.0018, -0.001))),
        tuple(anchor_pt + Vector((-0.0042, 0.0018, -0.001))),
        tuple(anchor_pt + Vector((0.002, 0.0028, 0.0))),
    ]
    sweep_tube(f"ClipWebbing_{side}", tab_loop, 0.0018, m["rubber_dark"], mitten_root, sides=5, scale_y=0.45)
    ring_local = anchor_pt + Vector((-0.0064, 0.0, -0.001))
    torus(f"ClipRing_{side}", tuple(ring_local), 0.0030, 0.00075, m["steel"],
          mitten_root, major_seg=10, minor_seg=5, rotation=(math.pi * 0.5, 0.0, 0.0))

    return ring_local


def build_ski_gloves(root, m):
    """Pair of sculpted membrane ski mittens with quilted puffer shell, grip palm, cuffs, and clip."""
    shell_mat = material("GloveShell", "4E7E98", 0.62, 0.03)
    grip_mat = material("GloveGrip", "22282F", 0.48, 0.02)
    fleece_mat = m["rubber_dark"]
    mats = [shell_mat, grip_mat, fleece_mat]

    r_root = empty("Glove_1", (0.056, 0.002, 0.0), root)
    r_root.rotation_euler.z = -0.17
    r_shell = _build_mitten_shell_mesh("GloveShell_1", mats, r_root, curl_scale=1.0)
    _unwrap_mitten(r_shell)
    _bake_uv_textures(r_shell, shell_mat, grip_mat)
    r_ring_local = _add_mitten_details(r_root, r_shell, m, 1)

    l_root = empty("Glove_-1", (-0.056, -0.003, 0.0), root)
    l_root.rotation_euler.z = 0.20
    l_shell = _build_mitten_shell_mesh("GloveShell_-1", mats, l_root, curl_scale=1.08)
    l_uv = l_shell.data.uv_layers.new(name="UVMap")
    for lp_src, lp_dst in zip(r_shell.data.loops, l_shell.data.loops):
        l_uv.data[lp_dst.index].uv = r_shell.data.uv_layers.active.data[lp_src.index].uv
    l_shell["preserve_uvs"] = True

    l_details_tmp = empty("_LeftDetails", (0, 0, 0), l_root)
    l_ring_mirrored = _add_mitten_details(l_details_tmp, l_shell, m, -1)

    def _mirror_x_clean(obj):
        deps = bpy.context.evaluated_depsgraph_get()
        eval_obj = obj.evaluated_get(deps)
        baked = eval_obj.to_mesh()
        bm = bmesh.new()
        bm.from_mesh(baked)
        eval_obj.to_mesh_clear()
        obj.modifiers.clear()
        mat_x = Matrix.Translation(obj.location) @ obj.rotation_euler.to_matrix().to_4x4()
        for v in bm.verts:
            wp = mat_x @ v.co
            wp.x = -wp.x
            v.co = wp
        for f in bm.faces:
            f.normal_flip()
        obj.location = (0, 0, 0)
        obj.rotation_euler = (0, 0, 0)
        bm.to_mesh(obj.data)
        bm.free()
        obj.data.update()

    _mirror_x_clean(l_shell)
    for det in list(l_details_tmp.children):
        det.parent = l_root
        _mirror_x_clean(det)
    bpy.data.objects.remove(l_details_tmp, do_unlink=True)
    l_ring_local = Vector((-l_ring_mirrored.x, l_ring_mirrored.y, l_ring_mirrored.z))

    # Articulated side-release pairing buckle linking both inner steel rings with clean spacing
    r_anchor = r_root.matrix_basis @ r_ring_local
    l_anchor = l_root.matrix_basis @ l_ring_local
    mid = (l_anchor + r_anchor) * 0.5
    mid.z = min(l_anchor.z, r_anchor.z) - 0.0010
    span = r_anchor - l_anchor
    dir_x = span.normalized()
    clip_yaw = math.atan2(span.y, span.x)

    # Terminate eye bars cleanly inside the buckle body so nothing pokes out top/bottom
    for sign, anc in ((-1, l_anchor), (1, r_anchor)):
        inward = anc - dir_x * (sign * 0.0065)
        inward.z = mid.z
        sweep_tube(f"BuckleEye_{sign}", [tuple(anc), tuple(inward)],
                   0.0013, m["rubber_dark"], root, sides=6, scale_y=0.65)
    rounded_box("BuckleBody", tuple(mid), (0.013, 0.0088, 0.0054), m["rubber_dark"], root,
                bevel=0.0012, segments=1, rotation=(0, 0, clip_yaw))
    rounded_box("BuckleLatch", tuple(mid + Vector((0, 0, 0.0012))), (0.0050, 0.0094, 0.0042),
                m["orange"], root, bevel=0.0006, segments=1, rotation=(0, 0, clip_yaw))
