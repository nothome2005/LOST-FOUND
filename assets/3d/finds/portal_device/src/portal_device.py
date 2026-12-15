"""Generate a high-craft miniature Aperture Science Handheld Portal Device faithful to the reference."""

import math
from pathlib import Path
import sys

import bmesh
from mathutils import Vector

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import _finish_bm, lathe, loft, sweep_tube
from modeling import build_asset, material


def _catmull_rom(pts, samples_per_seg=4):
    """Subdivide a polyline using centripetal-style Catmull-Rom spline for smooth hoses."""
    p = [Vector(pts[0])] + [Vector(v) for v in pts] + [Vector(pts[-1])]
    out = []
    for i in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
        for s in range(samples_per_seg):
            t = s / samples_per_seg
            t2, t3 = t * t, t * t * t
            pos = 0.5 * (
                (2.0 * p1)
                + (-p0 + p2) * t
                + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
            )
            out.append(tuple(pos))
    out.append(tuple(p[-2]))
    return out


def _aperture_logo(name, center_fn, normal_fn, radius, blades, mat, parent):
    """Build a crisp 8-blade Aperture iris emblem projected onto a curved surface."""
    bm = bmesh.new()
    r_in = radius * 0.42
    r_out = radius
    blade_ang = math.tau / blades
    gap = 0.16
    twist = 0.42

    for i in range(blades):
        a0 = i * blade_ang + gap * 0.5
        a1 = (i + 1) * blade_ang - gap * 0.5
        pts_2d = [
            (r_in * math.cos(a0), r_in * math.sin(a0)),
            (r_in * math.cos(a1), r_in * math.sin(a1)),
            (r_out * math.cos(a1 + twist), r_out * math.sin(a1 + twist)),
            (r_out * math.cos(a0 + twist), r_out * math.sin(a0 + twist)),
        ]
        bot = []
        top = []
        for u, v in pts_2d:
            p = center_fn(u, v)
            n = normal_fn(u, v)
            bot.append(bm.verts.new(p - n * 0.00025))
            top.append(bm.verts.new(p + n * 0.00025))
        bm.faces.new(tuple(top))
        for k in range(4):
            kn = (k + 1) % 4
            bm.faces.new((bot[k], bot[kn], top[kn], top[k]))

    return _finish_bm(bm, name, mat, parent, (0.0, 0.0, 0.0), smooth=False, split_angle=0.0)


def _claw_strut(name, p0, p1, half_w, half_t, up_hint, mat, parent):
    """Build a crisp chamfered rectangular strut from p0 to p1."""
    p0 = Vector(p0)
    p1 = Vector(p1)
    fwd = (p1 - p0).normalized()
    side = fwd.cross(Vector(up_hint)).normalized()
    up = side.cross(fwd).normalized()

    cw, ct = half_w * 0.72, half_t * 0.72
    ring_offsets = [
        (half_w, ct), (cw, half_t), (-cw, half_t), (-half_w, ct),
        (-half_w, -ct), (-cw, -half_t), (cw, -half_t), (half_w, -ct),
    ]
    sections = [
        [pt + side * ox + up * oy for ox, oy in ring_offsets]
        for pt in (p0, p1)
    ]
    return loft(name, sections, mat, parent, smooth=True, split_angle=35.0)


def _build_claw(idx, angle_rad, r_base, r_elbow, r_tip, cz, dark_mat, steel_mat, parent):
    """Build one articulated slotted emitter claw with shoulder pin, twin rails, and hooked tip."""
    ca, sa = math.cos(angle_rad), math.sin(angle_rad)
    rad_dir = Vector((0.0, ca, sa))

    def pt(x_mm, r_mm, t_mm=0.0):
        return (
            x_mm * 0.001,
            (r_mm * ca - t_mm * sa) * 0.001,
            cz + (r_mm * sa + t_mm * ca) * 0.001,
        )

    p_mount = pt(50.0, r_base)
    p_shoulder = pt(46.0, r_elbow)
    p_knuckle = pt(86.0, r_elbow + 1.0)
    p_tip_mid = pt(95.0, r_tip + 3.0)
    p_tip_end = pt(99.0, r_tip)

    _claw_strut(f"ClawRiser_{idx}", p_mount, p_shoulder, 0.0024, 0.0018, rad_dir, dark_mat, parent)

    lathe(
        f"ClawJoint_{idx}",
        [(0.0, -0.0030), (0.0026, -0.0030), (0.0026, 0.0030), (0.0, 0.0030)],
        steel_mat, parent, pos=p_shoulder, rotation=(angle_rad, 0.0, 0.0), segments=10,
    )
    lathe(
        f"ClawKnuckle_{idx}",
        [(0.0, -0.0028), (0.0022, -0.0028), (0.0022, 0.0028), (0.0, 0.0028)],
        dark_mat, parent, pos=p_knuckle, rotation=(angle_rad, 0.0, 0.0), segments=10,
    )

    for side_sign in (-1.0, 1.0):
        t_off = side_sign * 1.9
        _claw_strut(
            f"ClawRail_{idx}_{int(side_sign)}",
            pt(46.0, r_elbow, t_off),
            pt(86.0, r_elbow + 1.0, t_off),
            0.00085, 0.0014, rad_dir, dark_mat, parent,
        )

    _claw_strut(f"ClawHook_{idx}", p_knuckle, p_tip_end, 0.0018, 0.0014, rad_dir, dark_mat, parent)


def build(root):
    white_shell = material("Portal shell white", "E8ECEF", 0.24, 0.06, coat=0.75)
    dark_chassis = material("Portal dark chassis", "15181C", 0.36, 0.62, coat=0.22)
    steel_mech = material("Portal steel", "6F7982", 0.30, 0.80)
    cyan_core = material("Portal cyan energy", "B8F6FF", 0.14, 0.0, emission=1.35)
    cyan_rim = material("Portal cyan bounce", "56C7E8", 0.28, 0.10, emission=0.50)

    cz = 0.0320

    def spin(name, mat, prof_mm, segs=32, split=40.0, cap_bottom=True, cap_top=True):
        lathe(
            name,
            [(r * 0.001, x * 0.001) for x, r in prof_mm],
            mat, root, pos=(0.0, 0.0, cz), segments=segs, axis="X", split_angle=split,
            cap_bottom=cap_bottom, cap_top=cap_top,
        )

    # 1. Rear Egg-Shaped White Porcelain Shell with cyan-lit front rim cavity
    def shell_r(x_mm):
        if x_mm <= -50.0:
            u = max(0.0, min(1.0, (x_mm + 92.0) / 42.0))
            return 32.0 * (math.sin(u * math.pi * 0.5) ** 0.72)
        u = max(0.0, min(1.0, (x_mm + 50.0) / 43.0))
        return 32.0 - 5.5 * (u ** 1.45)

    outer_xs = [-92, -91, -88, -83, -76, -68, -59, -50, -40, -30, -20, -12, -7]
    shell_prof = [(x, shell_r(x)) for x in outer_xs]
    shell_prof += [(-5.5, 25.8), (-6.5, 24.4), (-14.0, 22.0), (-14.0, 0.0)]
    spin("RearShell", white_shell, shell_prof, segs=28, split=42.0)

    spin("RearCavityRim", cyan_rim, [
        (-15.0, 0.0), (-15.0, 22.2), (-7.2, 24.2), (-6.2, 23.8), (-13.0, 21.0), (-13.0, 0.0),
    ], segs=24, split=45.0)
    spin("RearCavitySocket", dark_chassis, [
        (-16.0, 0.0), (-16.0, 20.8), (-4.0, 17.5), (0.0, 17.0), (0.0, 0.0),
    ], segs=20)

    # 2. Dense Smooth Top Dorsal Seam + Flush Circular Indicator Light
    seam_back_xs = [-89, -84, -78, -72, -66, -60, -54, -50]
    seam_front_xs = [-38, -33, -28, -23, -17]
    sweep_tube(
        "TopSeamBack",
        [(x * 0.001, 0.0, cz + (shell_r(x) + 0.1) * 0.001) for x in seam_back_xs],
        0.00050, dark_chassis, root, sides=6,
    )
    sweep_tube(
        "TopSeamFront",
        [(x * 0.001, 0.0, cz + (shell_r(x) + 0.1) * 0.001) for x in seam_front_xs],
        0.00050, dark_chassis, root, sides=6,
    )

    beacon_pos = (-0.044, 0.0, cz + (shell_r(-44.0) - 1.3) * 0.001)
    beacon_rot = (0.0, 0.06, 0.0)
    lathe("TopBeaconRing", [
        (0.0055, 0.0), (0.0063, 0.0), (0.0063, 0.0014), (0.0055, 0.0014), (0.0055, 0.0),
    ], dark_chassis, root, pos=beacon_pos, rotation=beacon_rot, segments=22, cap_bottom=False, cap_top=False)
    lathe("TopBeaconGlow", [
        (0.0032, 0.0002), (0.0055, 0.0002), (0.0055, 0.0015), (0.0032, 0.0015), (0.0032, 0.0002),
    ], cyan_core, root, pos=beacon_pos, rotation=beacon_rot, segments=22, cap_bottom=False, cap_top=False)
    lathe("TopBeaconCap", [
        (0.0, 0.0004), (0.0033, 0.0004), (0.0033, 0.0015), (0.0026, 0.0019), (0.0, 0.0019),
    ], white_shell, root, pos=beacon_pos, rotation=beacon_rot, segments=20)

    # 3. Flush 8-blade Aperture logos on Left & Right flanks of RearShell
    for sign in (-1.0, 1.0):
        _aperture_logo(
            f"ShellLogo_{int(sign)}",
            center_fn=lambda u, v, s=sign: Vector((
                -0.049 + u,
                s * (shell_r(-49.0 + u * 1000.0) * 0.001 * math.cos(v / 0.032)),
                cz + (shell_r(-49.0 + u * 1000.0) * 0.001 * math.sin(v / 0.032)),
            )),
            normal_fn=lambda u, v, s=sign: Vector((0.0, s, v / 0.032)).normalized(),
            radius=0.0056, blades=8, mat=dark_chassis, parent=root,
        )

    # 4. Flared white mounting bosses for the 3 black conduit hoses
    boss_configs = [
        ("Top",   (-0.015,  0.0,    cz + 0.0285), (0.0, 0.28, 0.0)),
        ("Left",  (-0.015, -0.0255, cz - 0.0085), (1.92, 0.0, 0.25)),
        ("Right", (-0.015,  0.0255, cz - 0.0085), (-1.92, 0.0, -0.25)),
    ]
    for label, bpos, brot in boss_configs:
        lathe(f"HoseBoss_{label}", [
            (0.0, -0.002), (0.0052, -0.002), (0.0034, 0.0025), (0.0025, 0.0040), (0.0, 0.0040),
        ], white_shell, root, pos=bpos, rotation=brot, segments=14)

    # 5. Exposed Glowing Cyan Energy Core + Slim Axial Frame Struts
    spin("EnergyCore", cyan_core, [
        (-2.0, 0.0), (-2.0, 13.0), (6.0, 13.4), (20.0, 13.6), (34.0, 13.4), (40.0, 13.0), (40.0, 0.0),
    ], segs=22)
    for ang in (math.radians(48.0), math.radians(132.0), math.radians(-90.0)):
        r_rib = 15.2 * 0.001
        ca, sa = math.cos(ang), math.sin(ang)
        rib_pts = [
            (-0.008, r_rib * ca, cz + r_rib * sa),
            (0.018,  r_rib * ca, cz + r_rib * sa),
            (0.041,  r_rib * ca, cz + r_rib * sa),
        ]
        sweep_tube("CoreRib", rib_pts, 0.0013, dark_chassis, root, sides=6)

    # 6. Lower White U-Cradle / Foregrip stopping cleanly at x=43mm behind stepped barrel
    cradle_prof = [
        (16.0, 15.2, 18.2, 55.0),
        (23.0, 15.4, 21.6, 76.0),
        (32.0, 16.0, 23.0, 90.0),
        (39.0, 16.4, 22.6, 94.0),
        (42.5, 16.8, 21.4, 86.0),
        (43.5, 17.2, 19.8, 70.0),
    ]
    arc_steps = 10
    cradle_sections = []
    for x_mm, r_in, r_out, half_deg in cradle_prof:
        half_rad = math.radians(half_deg)
        ring = []
        for i in range(arc_steps + 1):
            a = -math.pi * 0.5 + (-half_rad + (2.0 * half_rad) * (i / arc_steps))
            ring.append((x_mm * 0.001, r_out * 0.001 * math.cos(a), cz + r_out * 0.001 * math.sin(a)))
        for i in range(arc_steps, -1, -1):
            a = -math.pi * 0.5 + (-half_rad + (2.0 * half_rad) * (i / arc_steps))
            ring.append((x_mm * 0.001, r_in * 0.001 * math.cos(a), cz + r_in * 0.001 * math.sin(a)))
        cradle_sections.append(ring)
    loft("LowerCradle", cradle_sections, white_shell, root, split_angle=38.0)

    for sign in (-1.0, 1.0):
        _aperture_logo(
            f"CradleLogo_{int(sign)}",
            center_fn=lambda u, v, s=sign: Vector((0.033 + u, s * 0.0229, cz - 0.002 + v)),
            normal_fn=lambda u, v, s=sign: Vector((0.0, s, 0.0)),
            radius=0.0034, blades=8, mat=dark_chassis, parent=root,
        )

    # 7. Front Stepped Black Barrel & Deep Open Recessed Illuminated Muzzle
    spin("FrontBarrel", dark_chassis, [
        (38, 0), (38, 17.8), (40, 19.6), (44, 19.6), (45, 21.5), (54, 21.5),
        (56, 19.8), (61, 19.8), (63, 18.0), (70, 17.6), (73, 18.6), (78, 18.6),
        (79, 17.8), (79, 15.2), (77, 14.5), (75, 14.5), (73, 13.4), (60, 11.0), (60, 0),
    ], segs=26, split=38.0)

    # Hollow external gunmetal trim rings (MUST NOT go to r=0!)
    spin("BarrelTrimRear", steel_mech, [
        (43.4, 19.5), (43.4, 20.2), (44.4, 20.2), (44.4, 19.5), (43.4, 19.5),
    ], segs=24, cap_bottom=False, cap_top=False)
    spin("BarrelTrimFront", steel_mech, [
        (71.5, 17.8), (71.5, 18.5), (72.5, 18.5), (72.5, 17.8), (71.5, 17.8),
    ], segs=24, cap_bottom=False, cap_top=False)

    # Hollow cyan-lit inner muzzle cone + central bright cyan emitter + 4 dark radial baffles
    spin("MuzzleGlowFunnel", cyan_rim, [
        (60.5, 9.6), (72.0, 12.6), (72.0, 13.3), (60.5, 11.2), (60.5, 9.6),
    ], segs=20, cap_bottom=False, cap_top=False)
    spin("MuzzleEmitterCore", cyan_core, [
        (60.5, 0), (60.5, 7.2), (65.5, 6.8), (68.5, 4.8), (69.5, 0),
    ], segs=18)
    for k in range(4):
        ang = math.radians(45.0 + k * 90.0)
        ca, sa = math.cos(ang), math.sin(ang)
        _claw_strut(
            f"MuzzleBaffle_{k}",
            (0.064, 0.0068 * ca, cz + 0.0068 * sa),
            (0.073, 0.0138 * ca, cz + 0.0138 * sa),
            0.0014, 0.0016, Vector((0.0, ca, sa)), dark_chassis, root,
        )

    # 8. 3 Smooth Catmull-Rom Black Conduit Hoses
    top_ctrl = [
        (-0.014, 0.0, cz + 0.0295),
        (-0.006, 0.0, cz + 0.0365),
        (0.004,  0.0, cz + 0.0372),
        (0.015,  0.0, cz + 0.0245),
        (0.025,  0.0, cz + 0.0195),
        (0.036,  0.0, cz + 0.0205),
        (0.046,  0.0, cz + 0.0190),
    ]
    sweep_tube("HoseTop", _catmull_rom(top_ctrl, 2), 0.0019, dark_chassis, root, sides=8)

    for sign in (-1.0, 1.0):
        side_ctrl = [
            (-0.014, sign * 0.0265, cz - 0.0095),
            (-0.004, sign * 0.0285, cz - 0.0140),
            (0.010,  sign * 0.0260, cz - 0.0150),
            (0.024,  sign * 0.0242, cz - 0.0085),
            (0.036,  sign * 0.0218, cz - 0.0015),
            (0.047,  sign * 0.0195, cz + 0.0030),
        ]
        sweep_tube(f"HoseSide_{int(sign)}", _catmull_rom(side_ctrl, 2), 0.0018, dark_chassis, root, sides=8)

    # 9. 3 Articulated Slotted Emitter Claws
    _build_claw(0, math.pi * 0.5,         19.0, 35.5, 22.5, cz, dark_chassis, steel_mech, root)
    _build_claw(1, math.radians(-38.0),   19.0, 48.0, 34.0, cz, dark_chassis, steel_mech, root)
    _build_claw(2, math.radians(-142.0),  19.0, 48.0, 34.0, cz, dark_chassis, steel_mech, root)


build_asset(source, build)
