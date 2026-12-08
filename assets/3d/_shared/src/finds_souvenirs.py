"""High-craft Blender builders for souvenir and toy luggage finds."""

import math

from find_mesh import (
    displaced_sphere,
    extrude_poly,
    hemisphere,
    lathe,
    loft,
    rounded_box,
    sweep_tube,
    torus,
)
from modeling import empty


def build_moon_lamp(root, m):
    """Compact 9.4cm wireless lunar globe lamp with 360-degree sculpted craters and walnut cradle."""
    # Turned walnut base ring + stepped inner rim
    base_profile = [
        (0.0, 0.0), (0.029, 0.0), (0.030, 0.002), (0.029, 0.011),
        (0.026, 0.015), (0.022, 0.016), (0.019, 0.012), (0.0, 0.012),
    ]
    lathe("WalnutBase", base_profile, m["walnut"], root, segments=28)

    # Brushed brass collar seated inside the base
    collar_profile = [
        (0.016, 0.011), (0.021, 0.011), (0.022, 0.017), (0.019, 0.022), (0.015, 0.022),
    ]
    lathe("BrassCollar", collar_profile, m["brass"], root, segments=24, cap_bottom=False)

    # 3 curved wooden cradle prongs embracing the lower hemisphere
    for i in range(3):
        ang = i * math.tau / 3.0 + math.pi / 6.0
        ca, sa = math.cos(ang), math.sin(ang)
        pts = [
            (ca * 0.025, sa * 0.025, 0.008),
            (ca * 0.031, sa * 0.031, 0.018),
            (ca * 0.036, sa * 0.036, 0.031),
            (ca * 0.038, sa * 0.038, 0.041),
        ]
        sweep_tube(f"CradleProng_{i}", pts, [0.0042, 0.0038, 0.0032, 0.0024],
                   m["walnut"], root, sides=10)

    # Touch dimmer brass button & tiny recessed charge port on front/back of base
    lathe("TouchButton", [(0.0, 0.0), (0.0042, 0.0), (0.0042, 0.0025), (0.0032, 0.0035), (0.0, 0.0035)],
          m["brass"], root, pos=(0.0, -0.0285, 0.008), segments=14, axis="Y")
    rounded_box("ChargePort", (0.0, 0.029, 0.007), (0.008, 0.003, 0.004), m["dark"], root, bevel=0.0008, segments=2)

    # Smooth sculpted lunar globe (radius 0.037m centered at z=0.056m -> top = 0.093m)
    # 18 crisp circular craters hugging the sphere curvature tightly (no silhouette protrusion!)
    craters = [
        # (dx, dy, dz, crater_radius)
        (-0.35, -0.82, 0.45, 0.0105),
        (0.42, -0.78, -0.45, 0.0090),
        (0.14, -0.96, 0.22, 0.0066),
        (-0.58, -0.74, -0.34, 0.0076),
        (0.65, -0.64, 0.41, 0.0082),
        (-0.10, -0.86, -0.50, 0.0062),
        (0.92, -0.15, 0.36, 0.0098),
        (-0.90, -0.20, 0.38, 0.0090),
        (0.88, 0.32, -0.35, 0.0084),
        (-0.86, 0.38, -0.34, 0.0078),
        (0.18, -0.22, 0.96, 0.0096),
        (-0.38, 0.32, 0.87, 0.0080),
        (0.48, 0.48, 0.73, 0.0068),
        (0.32, 0.84, 0.43, 0.0102),
        (-0.44, 0.80, -0.40, 0.0092),
        (0.08, 0.96, -0.25, 0.0074),
        (-0.22, 0.88, 0.42, 0.0066),
        (0.55, 0.75, -0.36, 0.0072),
    ]

    r_globe = 0.037
    gz = 0.056
    displaced_sphere(
        "MoonGlobe", (0.0, 0.0, gz), r_globe, m["moon_glow"], root,
        segments=36, rings_count=22,
        displace_fn=lambda nx, ny, nz: 0.0003 * math.sin(nx * 13.0 + ny * 9.0) * math.cos(nz * 11.0),
        smooth=True,
    )

    from mathutils import Vector
    for idx, (cx, cy, cz, cr) in enumerate(craters):
        n = Vector((cx, cy, cz)).normalized()
        rot = n.to_track_quat("Z", "Y").to_euler()
        # Seat crater rim & bowl cleanly onto spherical chord depth so silhouette stays perfectly round
        chord_d = math.sqrt(max(r_globe * r_globe - cr * cr, 0.0001))
        pos_rim = (n.x * chord_d, n.y * chord_d, gz + n.z * chord_d)
        torus(f"CraterRim_{idx}", pos_rim, cr * 0.88, cr * 0.13, m["moon_glow"], root,
              major_seg=16, minor_seg=5, rotation=rot, split_angle=60.0)
        pos_bowl = (n.x * (chord_d - 0.0002), n.y * (chord_d - 0.0002), gz + n.z * (chord_d - 0.0002))
        bowl_h = (r_globe - chord_d) + 0.0004
        hemisphere(f"CraterBowl_{idx}", pos_bowl, cr * 0.84, cr * 0.84, bowl_h, m["moon_crater"], root,
                   segments=14, rings_count=3, upper=True, cap=False, rotation=rot, split_angle=60.0)


def build_toy_duck(root, m):
    """Charming sculpted rubber duck wearing a vintage leather aviator pilot's cap and goggles."""
    # Sculpted plump duck body via organic loft along Y (front = -Y, tail = +Y)
    body_specs = [
        # (y, z_center, rx, rz_top, rz_bot)
        (-0.056, 0.024, 0.008, 0.008, 0.008),
        (-0.048, 0.025, 0.026, 0.020, 0.017),
        (-0.032, 0.025, 0.038, 0.025, 0.023),
        (-0.010, 0.026, 0.043, 0.026, 0.025),
        (0.016, 0.027, 0.041, 0.025, 0.025),
        (0.038, 0.030, 0.031, 0.022, 0.021),
        (0.054, 0.037, 0.018, 0.016, 0.013),
        (0.064, 0.046, 0.007, 0.008, 0.006),
        (0.068, 0.050, 0.002, 0.002, 0.002),
    ]
    segs = 22
    body_sections = []
    for y, zc, rx, rzt, rzb in body_specs:
        sec = []
        for i in range(segs):
            a = i * math.tau / segs
            ca, sa = math.cos(a), math.sin(a)
            rz = rzt if sa >= 0 else rzb
            z = max(0.0, zc + rz * sa)
            sec.append((rx * ca, y, z))
        body_sections.append(sec)
    loft("DuckBody", body_sections, m["yellow"], root, smooth=True, split_angle=60.0)

    # Smooth S-curved neck transitioning into round head
    neck_specs = [
        (-0.026, 0.038, 0.020, 0.020),
        (-0.029, 0.047, 0.017, 0.017),
        (-0.032, 0.055, 0.022, 0.021),
        (-0.033, 0.064, 0.026, 0.026),
        (-0.032, 0.074, 0.024, 0.024),
        (-0.030, 0.082, 0.015, 0.015),
        (-0.029, 0.086, 0.003, 0.003),
    ]
    neck_sections = []
    for y, z, rx, ry in neck_specs:
        sec = [(rx * math.cos(i * math.tau / 20), y + ry * math.sin(i * math.tau / 20), z) for i in range(20)]
        neck_sections.append(sec)
    loft("DuckHead", neck_sections, m["yellow"], root, smooth=True, split_angle=60.0)

    # Sculpted duck bill (upper & lower flared lip)
    bill_upper = [
        (-0.053, 0.060, 0.016, 0.007),
        (-0.063, 0.059, 0.018, 0.006),
        (-0.072, 0.058, 0.015, 0.0045),
        (-0.077, 0.058, 0.007, 0.0025),
    ]
    bu_secs = [
        [(rx * math.cos(i * math.tau / 16), y, z + rz * math.sin(i * math.tau / 16)) for i in range(16)]
        for y, z, rx, rz in bill_upper
    ]
    loft("BillUpper", bu_secs, m["orange"], root, smooth=True, split_angle=55.0)
    bill_lower = [
        (-0.053, 0.054, 0.013, 0.004),
        (-0.065, 0.0535, 0.013, 0.0035),
        (-0.073, 0.054, 0.006, 0.002),
    ]
    bl_secs = [
        [(rx * math.cos(i * math.tau / 14), y, z + rz * math.sin(i * math.tau / 14)) for i in range(14)]
        for y, z, rx, rz in bill_lower
    ]
    loft("BillLower", bl_secs, m["orange"], root, smooth=True, split_angle=55.0)

    # Glossy eyes with tiny bright white specular catchlights
    for side in (-1, 1):
        hemisphere(f"Eye_{side}", (side * 0.0165, -0.0515, 0.067), 0.0046, 0.0042, 0.0052,
                   m["gloss_black"], root, segments=14, rings_count=7, upper=True,
                   rotation=(-math.pi / 2.0, 0.0, -side * 0.35))
        hemisphere(f"EyeGlint_{side}", (side * 0.0178, -0.0552, 0.0688), 0.0014, 0.0012, 0.0014,
                   m["ivory_gloss"], root, segments=8, rings_count=4, upper=True,
                   rotation=(-math.pi / 2.0, 0.0, 0.0))

    # Sculpted contoured folded wings with slight flare
    for side in (-1, 1):
        wing_specs = [
            (-0.018, 0.032, 0.006, 0.010),
            (0.004, 0.031, 0.012, 0.015),
            (0.026, 0.033, 0.011, 0.014),
            (0.044, 0.037, 0.005, 0.008),
        ]
        w_secs = []
        for y, z, rx, rz in wing_specs:
            cx = side * (0.038 - abs(y - 0.008) * 0.22)
            sec = [(cx + side * rx * math.cos(i * math.tau / 14), y, z + rz * math.sin(i * math.tau / 14))
                   for i in range(14)]
            w_secs.append(sec)
        loft(f"Wing_{side}", w_secs, m["gold"], root, smooth=True, split_angle=55.0)

    # Vintage leather aviator pilot's cap (matches lore!)
    cap_center = (0.0, -0.030, 0.068)
    hemisphere("AviatorCap", cap_center, 0.0275, 0.0275, 0.021, m["leather"], root,
               segments=24, rings_count=10, upper=True, cap=False, rotation=(-0.18, 0.0, 0.0))
    # Stitched center ridge along top of cap
    seam_pts = [
        (0.0, -0.030 + 0.027 * math.sin(a), 0.068 + 0.021 * math.cos(a))
        for a in (-0.95, -0.5, 0.0, 0.5, 0.95)
    ]
    sweep_tube("CapSeam", seam_pts, 0.0018, m["walnut"], root, sides=8)
    # Leather earflaps & brass chinstrap studs on both sides
    for side in (-1, 1):
        flap_pts = [
            (side * 0.0255, -0.031, 0.068),
            (side * 0.0275, -0.029, 0.061),
            (side * 0.0255, -0.027, 0.054),
        ]
        sweep_tube(f"EarFlap_{side}", flap_pts, [0.008, 0.007, 0.005],
                   m["leather"], root, sides=8, scale_y=0.35)
        lathe(f"StrapStud_{side}", [(0.0, 0.0), (0.0024, 0.0), (0.0024, 0.002), (0.0, 0.002)],
              m["brass"], root, pos=(side * 0.028, -0.029, 0.057), segments=10, axis="X")

    # Brass-rimmed pilot goggles pushed up on forehead
    torus("GoggleStrap", (0.0, -0.030, 0.075), 0.0268, 0.0022, m["dark"], root,
          major_seg=24, minor_seg=8, rotation=(-0.18, 0.0, 0.0))
    for side in (-1, 1):
        gx, gy, gz = side * 0.0115, -0.0525, 0.0785
        g_rot = (math.radians(-68.0), 0.0, -side * 0.24)
        torus(f"GoggleRim_{side}", (gx, gy, gz), 0.0082, 0.0022, m["brass"], root,
              major_seg=18, minor_seg=8, rotation=g_rot)
        lathe(f"GoggleLens_{side}", [(0.0, -0.001), (0.0075, -0.001), (0.0075, 0.0015), (0.0, 0.0022)],
              m["glass_reflect"], root, pos=(gx, gy, gz), segments=16, rotation=g_rot)
    sweep_tube("GoggleBridge", [(-0.004, -0.055, 0.0785), (0.0, -0.0565, 0.079), (0.004, -0.055, 0.0785)],
               0.0016, m["brass"], root, sides=8)


def build_ceramic_cat(root, m):
    """Hand-painted glossy porcelain sleeping/nestled cat figurine with collar bell and price tag."""
    # Curled porcelain body loft (compact height ~0.076m, facing -Y)
    body_specs = [
        (-0.032, 0.016, 0.012, 0.012, 0.012),
        (-0.022, 0.022, 0.028, 0.022, 0.022),
        (-0.004, 0.027, 0.034, 0.027, 0.027),
        (0.018, 0.028, 0.035, 0.027, 0.028),
        (0.036, 0.023, 0.028, 0.021, 0.023),
        (0.047, 0.015, 0.014, 0.012, 0.014),
    ]
    b_secs = []
    for y, zc, rx, rzt, rzb in body_specs:
        sec = []
        for i in range(22):
            a = i * math.tau / 22
            ca, sa = math.cos(a), math.sin(a)
            z = max(0.0005, zc + (rzt if sa >= 0 else rzb) * sa)
            sec.append((rx * ca, y, z))
        b_secs.append(sec)
    loft("CatBody", b_secs, m["porcelain"], root, smooth=True, split_angle=60.0)

    # Flat glazed base with faded cream price tag underneath (matches lore!)
    lathe("BasePad", [(0.0, 0.0), (0.028, 0.0), (0.030, 0.003), (0.0, 0.003)],
          m["porcelain"], root, pos=(0.0, 0.006, 0.0), segments=24)
    rounded_box("PriceTag", (0.003, 0.008, 0.0004), (0.018, 0.012, 0.0008), m["cream"], root, bevel=0.0002, segments=1)

    # Painted warm calico/terracotta decorative patches on back & flank
    hemisphere("CalicoPatchA", (0.020, 0.016, 0.043), 0.018, 0.020, 0.012, m["warm"], root,
               segments=16, rings_count=8, upper=True, cap=False, rotation=(0.25, 0.55, 0.0))
    hemisphere("CalicoPatchB", (-0.018, 0.025, 0.034), 0.015, 0.016, 0.010, m["brick"], root,
               segments=14, rings_count=7, upper=True, cap=False, rotation=(-0.2, -0.6, 0.0))

    # Gently tilted round cat head
    head = empty("CatHeadGroup", (0.0, -0.020, 0.052), root)
    head.rotation_euler = (0.14, 0.08, 0.0)
    displaced_sphere("Head", (0.0, 0.0, 0.0), 0.024, m["porcelain"], head,
                     segments=24, rings_count=14,
                     displace_fn=lambda x, y, z: 0.0025 * (x * x) - 0.002 * (z * z) + (0.002 if y < -0.5 and z < 0.0 else 0.0))
    # Calico ear-patch on forehead
    hemisphere("HeadSpot", (0.009, -0.004, 0.012), 0.014, 0.014, 0.010, m["warm"], head,
               segments=14, rings_count=7, upper=True, cap=False, rotation=(0.1, 0.35, 0.0))

    # Sculpted pointed ears with recessed pink inner-ear shells
    for side in (-1, 1):
        ear_secs = [
            [(side * 0.013 + 0.009 * math.cos(a), -0.002 + 0.007 * math.sin(a), 0.015)
             for a in (i * math.tau / 12 for i in range(12))],
            [(side * 0.016 + 0.006 * math.cos(a), -0.003 + 0.005 * math.sin(a), 0.023)
             for a in (i * math.tau / 12 for i in range(12))],
            [(side * 0.018 + 0.0015 * math.cos(a), -0.004 + 0.0015 * math.sin(a), 0.030)
             for a in (i * math.tau / 12 for i in range(12))],
        ]
        loft(f"Ear_{side}", ear_secs, m["porcelain"], head, smooth=True, split_angle=50.0)
        # Inner pink ear triangle
        extrude_poly(f"InnerEar_{side}", [(-0.004, 0.0), (0.004, 0.0), (0.0, 0.010)], 0.0, 0.0018,
                     m["rose"], head, pos=(side * 0.015, -0.0085, 0.0175),
                     rotation=(math.radians(82.0), side * 0.18, 0.0), smooth=True)

        # Serene sleeping curved closed eyes (hand-painted dark ink arcs)
        eye_pts = [
            (side * 0.006, -0.0225, 0.002),
            (side * 0.010, -0.0232, 0.0005),
            (side * 0.014, -0.0218, 0.0025),
        ]
        sweep_tube(f"SleepEye_{side}", eye_pts, 0.0012, m["dark"], head, sides=8)

        # Painted whiskers (2 subtle strokes per cheek)
        for wz in (-0.003, -0.006):
            sweep_tube(f"Whisker_{side}_{wz}",
                       [(side * 0.014, -0.020, wz), (side * 0.023, -0.015, wz - 0.001)],
                       0.0006, m["dark"], head, sides=6)

    # Tiny pink ceramic nose
    hemisphere("Nose", (0.0, -0.0242, -0.0025), 0.0036, 0.0025, 0.0026, m["rose"], head,
               segments=12, rings_count=6, upper=True, rotation=(-math.pi / 2.0, 0.0, 0.0))

    # Red collar & tiny brass bell around neck
    torus("Collar", (0.0, -0.018, 0.033), 0.020, 0.0032, m["brick"], root,
          major_seg=22, minor_seg=8, rotation=(0.35, 0.0, 0.0))
    displaced_sphere("Bell", (0.0, -0.036, 0.025), 0.0052, m["brass"], root, segments=14, rings_count=10)

    # Tucked front paws resting flush on z=0
    for side in (-1, 1):
        hemisphere(f"Paw_{side}", (side * 0.015, -0.028, 0.001), 0.011, 0.015, 0.011,
                   m["porcelain"], root, segments=16, rings_count=8, upper=True)

    # Gracefully curled smooth porcelain tail hugging the right flank
    tail_pts = [
        (0.0, 0.044, 0.012),
        (0.020, 0.042, 0.010),
        (0.034, 0.026, 0.009),
        (0.037, 0.004, 0.009),
        (0.030, -0.014, 0.010),
        (0.019, -0.021, 0.011),
    ]
    sweep_tube("Tail", tail_pts, [0.0085, 0.0082, 0.0076, 0.0068, 0.0058, 0.0045],
               m["porcelain"], root, sides=12)


def build_toy_train(root, m):
    """Die-cast vintage express steam locomotive with cowcatcher, brass bands, domes, and spoked wheels."""
    # Chamfered cast-iron chassis frame & front red buffer beam
    rounded_box("Chassis", (0.0, 0.002, 0.021), (0.058, 0.140, 0.014), m["dark"], root, bevel=0.0025, segments=2)
    rounded_box("FrontBufferBeam", (0.0, -0.068, 0.021), (0.064, 0.008, 0.016), m["brick"], root, bevel=0.0018, segments=2)
    rounded_box("RearBufferBeam", (0.0, 0.072, 0.021), (0.062, 0.007, 0.014), m["brick"], root, bevel=0.0015, segments=2)

    # Brass spring buffers front & back
    for side in (-1, 1):
        lathe(f"FrontBuffer_{side}", [(0.0, 0.0), (0.004, 0.0), (0.004, 0.007), (0.0065, 0.007), (0.0065, 0.009), (0.0, 0.009)],
              m["brass"], root, pos=(side * 0.020, -0.072, 0.021), segments=14, axis="Y",
              rotation=(math.pi / 2.0, 0.0, 0.0))
        lathe(f"RearBuffer_{side}", [(0.0, 0.0), (0.0035, 0.0), (0.0035, 0.005), (0.0055, 0.005), (0.0055, 0.007), (0.0, 0.007)],
              m["brass"], root, pos=(side * 0.020, 0.075, 0.021), segments=12, axis="Y")

    # Slanted ribbed front cowcatcher
    cc_pts = [(-0.026, -0.068), (0.026, -0.068), (0.0, -0.086)]
    extrude_poly("CowcatcherBase", cc_pts, 0.006, 0.004, m["dark"], root, bevel=0.001)
    for i in range(-3, 4):
        x0 = i * 0.0075
        sweep_tube(f"CowBar_{i}", [(x0, -0.068, 0.017), (x0 * 0.35, -0.081, 0.008)],
                   0.0014, m["steel"], root, sides=6)

    # Smooth enamel-red cylindrical boiler + black front smokebox + hinged smokebox door
    boiler_prof = [
        (0.0, -0.044), (0.022, -0.044), (0.0225, -0.042),
        (0.0225, 0.042), (0.022, 0.044), (0.0, 0.044),
    ]
    lathe("Boiler", boiler_prof, m["brick"], root, pos=(0.0, -0.016, 0.047), segments=26, axis="Y")
    lathe("Smokebox", [(0.0, -0.014), (0.023, -0.014), (0.023, 0.014), (0.0, 0.014)],
          m["dark"], root, pos=(0.0, -0.056, 0.047), segments=26, axis="Y")
    hemisphere("SmokeboxDoor", (0.0, -0.069, 0.047), 0.019, 0.019, 0.0055, m["dark"], root,
               segments=22, rings_count=7, upper=True, rotation=(math.pi / 2.0, 0.0, 0.0))

    # 3 raised brass boiler bands
    for by in (-0.040, -0.016, 0.008):
        torus(f"BoilerBand_{by}", (0.0, by, 0.047), 0.0226, 0.0014, m["brass"], root,
              major_seg=26, minor_seg=8, axis="Y")

    # Flared ribbed smokestack with brass rim
    stack_prof = [
        (0.010, 0.0), (0.008, 0.004), (0.0075, 0.014), (0.0115, 0.022),
        (0.012, 0.025), (0.0085, 0.025), (0.0065, 0.016), (0.0, 0.016),
    ]
    lathe("Smokestack", stack_prof, m["dark"], root, pos=(0.0, -0.054, 0.064), segments=20)
    torus("StackRim", (0.0, -0.054, 0.088), 0.0115, 0.0014, m["brass"], root, major_seg=20, minor_seg=8)

    # Brass steam dome & sand dome along boiler spine
    lathe("SteamDome", [(0.0, 0.0), (0.012, 0.0), (0.010, 0.004), (0.0095, 0.012), (0.0065, 0.016), (0.0, 0.017)],
          m["brass"], root, pos=(0.0, -0.024, 0.067), segments=20)
    lathe("SandDome", [(0.0, 0.0), (0.0095, 0.0), (0.0085, 0.009), (0.0055, 0.012), (0.0, 0.0125)],
          m["brass"], root, pos=(0.0, -0.002, 0.067), segments=18)

    # Brass headlamp with recessed glowing warm glass lens
    lathe("Headlamp", [(0.0, 0.0), (0.0075, 0.0), (0.0085, 0.008), (0.007, 0.010), (0.0, 0.010)],
          m["brass"], root, pos=(0.0, -0.070, 0.062), segments=18,
          rotation=(math.pi / 2.0, 0.0, 0.0))
    lathe("HeadlampLens", [(0.0, 0.0), (0.0062, 0.0), (0.0058, 0.002), (0.0, 0.0025)],
          m["moon_glow"], root, pos=(0.0, -0.0785, 0.062), segments=16,
          rotation=(math.pi / 2.0, 0.0, 0.0))

    # Engineer cab with arched overhanging roof, recessed windows & brass frames
    rounded_box("Cab", (0.0, 0.044, 0.053), (0.058, 0.044, 0.054), m["green"], root, bevel=0.003, segments=2)
    # Arched roof loft along Y
    roof_secs = []
    for y in (0.018, 0.070):
        sec = []
        for i in range(11):
            t = -1.0 + 2.0 * (i / 10.0)
            sec.append((t * 0.034, y, 0.080 + 0.007 * (1.0 - t * t)))
        for i in range(10, -1, -1):
            t = -1.0 + 2.0 * (i / 10.0)
            sec.append((t * 0.034, y, 0.077 + 0.007 * (1.0 - t * t)))
        roof_secs.append(sec)
    loft("CabRoof", roof_secs, m["dark"], root, smooth=True, split_angle=35.0)

    for side in (-1, 1):
        rounded_box(f"WinFrame_{side}", (side * 0.029, 0.044, 0.063), (0.004, 0.024, 0.021),
                    m["brass"], root, bevel=0.001, segments=2)
        rounded_box(f"WinGlass_{side}", (side * 0.030, 0.044, 0.063), (0.003, 0.019, 0.016),
                    m["glass_reflect"], root, bevel=0.0005, segments=1)
        # Brass handrail along boiler side
        sweep_tube(f"Handrail_{side}", [(side * 0.025, -0.058, 0.053), (side * 0.025, 0.022, 0.053)],
                   0.0013, m["brass"], root, sides=8)

        # 3 flanged iron wheels per side with cream inner rims, brass axle caps & connecting rod
        for wy in (-0.044, 0.0, 0.044):
            w_prof = [
                (0.0, -0.0045), (0.0155, -0.0045), (0.0155, -0.0025),
                (0.0135, -0.0025), (0.0135, 0.0045), (0.0, 0.0045),
            ]
            lathe(f"Wheel_{side}_{wy}", w_prof, m["dark"], root, pos=(side * 0.028, wy, 0.0155),
                  segments=22, axis="X")
            lathe(f"WheelHub_{side}_{wy}", [(0.0, 0.0), (0.0095, 0.0), (0.0095, 0.0025), (0.0, 0.0025)],
                  m["cream"], root, pos=(side * 0.032, wy, 0.0155), segments=18, axis="X")
            lathe(f"AxlePin_{side}_{wy}", [(0.0, 0.0), (0.0032, 0.0), (0.0032, 0.0045), (0.0, 0.0045)],
                  m["brass"], root, pos=(side * 0.0335, wy, 0.0155), segments=12, axis="X")
        rounded_box(f"SideRod_{side}", (side * 0.0365, 0.0, 0.0155), (0.003, 0.096, 0.0045),
                    m["steel"], root, bevel=0.0008, segments=2)


def build_terminal_souvenir(root, m):
    """Heavy beveled crystal glass cube on walnut/brass plinth with 3D laser-engraved airliner taking off."""
    # Stepped dark walnut display plinth (height 0.018m)
    rounded_box("PlinthBase", (0.0, 0.0, 0.006), (0.076, 0.076, 0.012), m["walnut"], root, bevel=0.0025, segments=3)
    rounded_box("PlinthStep", (0.0, 0.0, 0.014), (0.068, 0.068, 0.006), m["walnut"], root, bevel=0.0018, segments=2)
    rounded_box("BrassTrim", (0.0, 0.0, 0.0175), (0.064, 0.064, 0.003), m["brass"], root, bevel=0.0008, segments=2)
    # Engraved brass nameplate on front (-Y)
    rounded_box("Plaque", (0.0, -0.038, 0.006), (0.036, 0.0025, 0.0075), m["brass"], root, bevel=0.0006, segments=2)

    # 3D laser-engraved glowing frosted-white miniature airliner climbing at 25 deg takeoff inside the glass cube
    plane = empty("EngravedAirliner", (0.0, 0.0, 0.052), root)
    plane.rotation_euler = (math.radians(24.0), 0.0, math.radians(-28.0))

    # Tapered fuselage along Y (nose = -Y)
    fuse_prof = [
        (0.0, -0.025), (0.0025, -0.022), (0.0042, -0.015), (0.0046, -0.004),
        (0.0045, 0.012), (0.0032, 0.021), (0.0014, 0.026), (0.0, 0.027),
    ]
    lathe("AirlinerFuselage", fuse_prof, m["laser_frost"], plane, segments=18, axis="Y")

    # Swept main wings
    wing_l = [(-0.003, -0.004), (-0.024, 0.008), (-0.023, 0.012), (-0.003, 0.005)]
    wing_r = [(0.003, -0.004), (0.003, 0.005), (0.023, 0.012), (0.024, 0.008)]
    extrude_poly("WingL", wing_l, -0.001, 0.002, m["laser_frost"], plane, bevel=0.0004, bevel_segs=1)
    extrude_poly("WingR", wing_r, -0.001, 0.002, m["laser_frost"], plane, bevel=0.0004, bevel_segs=1)

    # Twin underwing jet engines
    for side in (-1, 1):
        lathe(f"Engine_{side}", [(0.0, -0.004), (0.0022, -0.004), (0.0024, 0.0), (0.0018, 0.004), (0.0, 0.004)],
              m["laser_frost"], plane, pos=(side * 0.011, 0.002, -0.0025), segments=12, axis="Y")

    # Horizontal stabilizers & vertical tailfin
    stab_l = [(-0.002, 0.018), (-0.011, 0.024), (-0.010, 0.0265), (-0.002, 0.024)]
    stab_r = [(0.002, 0.018), (0.002, 0.024), (0.010, 0.0265), (0.011, 0.024)]
    extrude_poly("StabL", stab_l, 0.0, 0.0014, m["laser_frost"], plane)
    extrude_poly("StabR", stab_r, 0.0, 0.0014, m["laser_frost"], plane)
    fin_pts = [(0.015, 0.002), (0.025, 0.002), (0.027, 0.012), (0.022, 0.012)]
    extrude_poly("TailFin", fin_pts, -0.0008, 0.0016, m["laser_frost"], plane,
                 rotation=(math.pi / 2.0, 0.0, math.pi / 2.0))

    # Subtle laser-etched takeoff climb trail arc below the airliner
    trail_pts = [
        (0.014, 0.022, 0.028),
        (0.008, 0.013, 0.034),
        (0.003, 0.005, 0.041),
    ]
    sweep_tube("ClimbTrail", trail_pts, [0.0008, 0.0011, 0.0014], m["laser_frost"], root, sides=8)

    # Heavy beveled crystal-clear glass cube (height 0.068m -> top at z = 0.087m)
    rounded_box("CrystalCube", (0.0, 0.0, 0.053), (0.066, 0.066, 0.068),
                m["crystal_glass"], root, bevel=0.0035, segments=3, split_angle=35.0)


def build_gold_bar(root, m):
    """Heavy 24K stamped gold bullion ingot with trapezoidal chamfered profile and mint hallmarks."""
    from modeling import outline

    # Classic trapezoidal ingot body (bottom 0.160 x 0.072m, top 0.136 x 0.052m, height 0.044m)
    profiles = [
        (0.000, 0.156, 0.068, 0.006),
        (0.003, 0.160, 0.072, 0.007),
        (0.039, 0.140, 0.055, 0.007),
        (0.043, 0.136, 0.052, 0.006),
        (0.044, 0.132, 0.048, 0.005),
    ]
    secs = [[(x, y, z) for x, y in outline(w, d, r, steps=3)] for z, w, d, r in profiles]
    loft("IngotBody", secs, m["gold_bullion"], root, closed_u=True, smooth=True, split_angle=42.0)

    # Raised top rim & sunken stamped minting bed
    rounded_box("StampBed", (0.0, 0.0, 0.0436), (0.114, 0.038, 0.0018),
                m["gold_recess"], root, bevel=0.0006, segments=2)

    # Mint hallmark crest (octagonal/diamond seal on left side of top face)
    crest_pts = [
        (-0.042, 0.0), (-0.034, 0.008), (-0.026, 0.0), (-0.034, -0.008),
    ]
    extrude_poly("MintCrestOuter", crest_pts, 0.0443, 0.0012, m["gold_bullion"], root, bevel=0.0003, bevel_segs=1)
    crest_inner = [
        (-0.038, 0.0), (-0.034, 0.004), (-0.030, 0.0), (-0.034, -0.004),
    ]
    extrude_poly("MintCrestInner", crest_inner, 0.0453, 0.0008, m["gold_recess"], root, bevel=0.0002, bevel_segs=1)

    # Embossed purity & serial bars ("999.9 FINE" stylized bullion relief bars)
    rounded_box("PurityBarTop", (0.012, 0.006, 0.0448), (0.052, 0.0045, 0.0012),
                m["gold_bullion"], root, bevel=0.0003, segments=1)
    rounded_box("PurityBarMid", (0.008, -0.001, 0.0448), (0.044, 0.0035, 0.0010),
                m["gold_bullion"], root, bevel=0.0003, segments=1)
    for i in range(4):
        rounded_box(f"SerialPip_{i}", (-0.008 + i * 0.011, -0.008, 0.0448), (0.006, 0.003, 0.0010),
                    m["gold_bullion"], root, bevel=0.0002, segments=1)

    # Subtle side pouring-mold seam ridge
    rounded_box("MoldLip", (0.0, 0.0, 0.0032), (0.1605, 0.0725, 0.0012),
                m["gold_recess"], root, bevel=0.0003, segments=1)
