"""High-craft Blender builders for drinkware, soft goods, and stationery finds."""

import math
from pathlib import Path

from find_mesh import (
    cylindrical_label,
    extrude_poly,
    hemisphere,
    image_material,
    knurled_cylinder,
    lathe,
    loft,
    rounded_box,
    sweep_tube,
    torus,
)
from modeling import empty


def build_water_bottle(root, m):
    """Anodized aluminum sports canteen with volume ticks, ribbed twist cap, and orange carabiner."""
    # Curved aluminum bottle body (upright along +Z, height ~0.195m, lies flat in suitcase)
    body_prof = [
        (0.0, 0.002), (0.028, 0.002), (0.032, 0.006), (0.033, 0.015),
        (0.033, 0.130), (0.0315, 0.140), (0.026, 0.150), (0.020, 0.156),
        (0.0195, 0.164), (0.0, 0.164),
    ]
    lathe("BottleBody", body_prof, m["teal_metal"], root, segments=28)

    # Protective dark silicone bottom bumper boot
    boot_prof = [
        (0.0, 0.0), (0.030, 0.0), (0.0345, 0.003), (0.035, 0.022),
        (0.0332, 0.024), (0.0332, 0.005),
    ]
    lathe("BottomBoot", boot_prof, m["rubber_dark"], root, segments=28, cap_top=False)

    # Flat flush printed Alpine H2O label with volume graduation scale (replaces protruding blocks)
    label_tex = Path(__file__).resolve().parents[2] / "finds" / "water_bottle" / "src" / "water_bottle_label.png"
    label_mat = image_material("WaterBottle label wrap", label_tex, roughness=0.40, coat=0.25)
    cylindrical_label("BottleLabel", [(0.03326, 0.042), (0.03326, 0.112)], label_mat, root, segments=48)

    # Silicone seal ring & ribbed leakproof twist cap
    torus("SealRing", (0.0, 0.0, 0.157), 0.021, 0.0018, m["orange"], root, major_seg=24, minor_seg=8)
    knurled_cylinder("TwistCap", (0.0, 0.0, 0.171), 0.0225, 0.020, m["dark"], root, teeth=26, depth=0.0010)
    lathe("CapDome", [(0.0, 0.0), (0.021, 0.0), (0.0185, 0.004), (0.0, 0.0045)],
          m["dark"], root, pos=(0.0, 0.0, 0.181), segments=24)

    # Cap loop + D-shaped anodized orange climbing carabiner (matches lore!)
    torus("CapLoop", (0.0, 0.0, 0.188), 0.0075, 0.0024, m["dark"], root,
          major_seg=18, minor_seg=8, axis="Y", arc=math.pi * 1.2, start_angle=-0.3)
    carabiner_pts = [
        (0.0, 0.0, 0.193), (0.008, 0.0, 0.197), (0.013, 0.0, 0.207),
        (0.009, 0.0, 0.217), (-0.007, 0.0, 0.218), (-0.012, 0.0, 0.210),
        (-0.009, 0.0, 0.197), (0.0, 0.0, 0.193),
    ]
    sweep_tube("Carabiner", carabiner_pts, 0.0026, m["orange"], root, sides=10, closed=True)
    sweep_tube("CarabinerGate", [(0.011, 0.0, 0.201), (0.011, 0.0, 0.213)], 0.0020, m["steel"], root, sides=8)


def build_travel_mug(root, m):
    """Tapered stainless-steel & brick-red thermal tumbler with silicone grip, transit sticker, and sip lid."""
    # Brushed steel foot ring & tapered brick-red enameled body (upright +Z, height ~0.132m)
    foot_prof = [(0.0, 0.0), (0.029, 0.0), (0.0305, 0.003), (0.031, 0.012), (0.029, 0.012)]
    lathe("SteelFoot", foot_prof, m["steel"], root, segments=28)

    body_prof = [
        (0.029, 0.011), (0.031, 0.012), (0.036, 0.060),
        (0.0395, 0.112), (0.0385, 0.116), (0.036, 0.116),
    ]
    lathe("TumblerBody", body_prof, m["brick"], root, segments=28, cap_bottom=False)
    # Brushed steel upper rim band
    lathe("SteelRim", [(0.037, 0.111), (0.0402, 0.111), (0.0405, 0.118), (0.0375, 0.118)],
          m["steel"], root, segments=28, cap_bottom=False, cap_top=False)

    # Ribbed dark silicone grip sleeve around mid-section
    sleeve_prof = [
        (0.0345, 0.046), (0.0368, 0.048), (0.0382, 0.068),
        (0.0394, 0.086), (0.0378, 0.088),
    ]
    lathe("SiliconeSleeve", sleeve_prof, m["rubber_dark"], root, segments=28, cap_bottom=False, cap_top=False)
    for rz in (0.055, 0.063, 0.071, 0.079):
        rr = 0.0366 + (rz - 0.048) * 0.072
        torus(f"GripRib_{rz}", (0.0, 0.0, rz), rr, 0.0010, m["dark"], root, major_seg=28, minor_seg=6)

    # Angled airport "TRANSIT ZONE" decal sticker patch on lower front (-Y)
    rounded_box("TransitSticker", (0.0, -0.0332, 0.030), (0.026, 0.0018, 0.016), m["cream"], root,
                bevel=0.0004, segments=1, rotation=(-0.09, 0.18, 0.0))
    rounded_box("StickerStripe", (0.0, -0.0342, 0.032), (0.022, 0.0008, 0.0045), m["orange"], root,
                bevel=0.0002, segments=1, rotation=(-0.09, 0.18, 0.0))

    # Contoured leakproof commuter lid with recessed sip channel & hinged cream flip-lock slider
    lid_prof = [
        (0.0375, 0.116), (0.0418, 0.117), (0.0422, 0.125),
        (0.0395, 0.130), (0.034, 0.130), (0.032, 0.126), (0.0, 0.126),
    ]
    lathe("CommuterLid", lid_prof, m["dark"], root, segments=28, cap_bottom=False)
    rounded_box("SipSlider", (0.0, -0.012, 0.1295), (0.016, 0.032, 0.0048), m["cream"], root,
                bevel=0.0014, segments=2)
    rounded_box("SliderThumb", (0.0, -0.022, 0.1322), (0.013, 0.006, 0.0026), m["orange"], root,
                bevel=0.0008, segments=2)
    lathe("VentHole", [(0.0, 0.0), (0.0022, 0.0), (0.0022, 0.0015), (0.0, 0.0015)],
          m["rubber_dark"], root, pos=(0.0, 0.016, 0.126), segments=10)


def build_travel_umbrella(root, m):
    """Compact stormproof furled umbrella with 8 fluted pleats, snap strap, auto-open button, and wrist cord."""
    cz = 0.027
    # 8-gore fluted pleated furled canopy lofted along Y (tip = -Y, handle = +Y)
    pleats = 8
    n_pts = pleats * 2
    canopy_specs = [
        (-0.112, 0.006, 0.0055),
        (-0.095, 0.014, 0.0115),
        (-0.065, 0.024, 0.0195),
        (-0.020, 0.027, 0.0220),
        (0.025, 0.027, 0.0225),
        (0.056, 0.025, 0.0210),
        (0.064, 0.014, 0.0125),
    ]
    secs = []
    for y, r_out, r_in in canopy_specs:
        sec = []
        for i in range(n_pts):
            ang = i * math.tau / n_pts
            r = r_out if i % 2 == 0 else r_in
            sec.append((r * math.cos(ang), y, cz + r * math.sin(ang)))
        secs.append(sec)
    loft("PleatedCanopy", secs, m["brick"], root, smooth=True, split_angle=52.0)

    # Brushed-steel tip ferrule & top cap
    tip_prof = [
        (0.0, -0.125), (0.0035, -0.125), (0.0045, -0.122),
        (0.0068, -0.110), (0.0, -0.110),
    ]
    lathe("TipFerrule", tip_prof, m["steel"], root, pos=(0.0, 0.0, cz), segments=16, axis="Y")

    # Wrap-around dark velcro fastener strap with brass snap button
    lathe("FastenerStrap", [(0.024, -0.008), (0.0278, -0.008), (0.0278, 0.008), (0.024, 0.008)],
          m["dark"], root, pos=(0.0, 0.008, cz), segments=24, axis="Y", cap_bottom=False, cap_top=False)
    lathe("SnapButton", [(0.0, 0.0), (0.0045, 0.0), (0.0042, 0.0022), (0.0, 0.0025)],
          m["brass"], root, pos=(0.0, 0.008, cz + 0.0272), segments=14)

    # Telescopic metal collar & ergonomic matte-rubberized handle with auto-open button
    lathe("ShaftCollar", [(0.0, 0.060), (0.012, 0.060), (0.012, 0.078), (0.0, 0.078)],
          m["steel"], root, pos=(0.0, 0.0, cz), segments=18, axis="Y")
    handle_prof = [
        (0.0, 0.076), (0.0125, 0.076), (0.0145, 0.084), (0.0155, 0.105),
        (0.0145, 0.124), (0.010, 0.130), (0.0, 0.131),
    ]
    lathe("RubberHandle", handle_prof, m["rubber_dark"], root, pos=(0.0, 0.0, cz), segments=22, axis="Y")
    # Recessed metallic auto-open push button (matches lore!)
    rounded_box("AutoOpenBezel", (0.0, 0.089, cz + 0.0142), (0.009, 0.013, 0.003), m["dark"], root, bevel=0.001, segments=2)
    rounded_box("AutoOpenBtn", (0.0, 0.089, cz + 0.0156), (0.0062, 0.0095, 0.0026), m["steel"], root, bevel=0.001, segments=2)
    # Looped wrist lanyard cord from handle end
    cord_pts = [
        (0.0, 0.129, cz), (0.010, 0.138, cz - 0.004), (0.024, 0.134, cz - 0.010),
        (0.026, 0.118, cz - 0.014), (0.014, 0.112, cz - 0.014), (0.002, 0.126, cz - 0.003),
    ]
    sweep_tube("WristCord", cord_pts, 0.0018, m["dark"], root, sides=8, closed=True)


def build_pocket_notebook(root, m):
    """Moleskine-style hardcover travel notebook with ribbed pages, rounded spine, elastic band, and ribbon."""
    # Layered warm-ivory page block with subtle page-edge ribs
    rounded_box("PageBlock", (0.002, 0.0, 0.0115), (0.098, 0.144, 0.016), m["cream"], root, bevel=0.0018, segments=2)
    for pz in (0.0065, 0.0095, 0.0125, 0.0155):
        rounded_box(f"PageRib_{pz}", (0.0025, 0.0, pz), (0.0988, 0.1446, 0.0007), m["warm"], root, bevel=0.0002, segments=1)

    # Overhanging rounded petrol-teal hardcover boards
    for z in (0.002, 0.021):
        rounded_box(f"Cover_{z}", (0.0, 0.0, z), (0.106, 0.152, 0.0038), m["teal"], root, bevel=0.0014, segments=2)
    # Subtle debossed cover frame & leather corner protectors
    rounded_box("CoverFrame", (0.002, 0.0, 0.0228), (0.090, 0.136, 0.0008), m["teal_dark"], root, bevel=0.0003, segments=1)
    rounded_box("CoverInner", (0.002, 0.0, 0.0231), (0.084, 0.130, 0.0007), m["teal"], root, bevel=0.0003, segments=1)

    # Rounded dark leatherette spine with raised binding ribs
    lathe("Spine", [(0.0, -0.076), (0.0118, -0.076), (0.0118, 0.076), (0.0, 0.076)],
          m["leather_dark"], root, pos=(-0.049, 0.0, 0.0115), segments=18, axis="Y")
    for sy in (-0.052, -0.018, 0.018, 0.052):
        torus(f"SpineRib_{sy}", (-0.049, sy, 0.0115), 0.0118, 0.0010, m["dark"], root,
              major_seg=16, minor_seg=6, axis="Y")

    # Wrap-around dark elastic closure band
    band_pts = [
        (0.032, -0.0765, 0.0234), (0.032, 0.0765, 0.0234),
        (0.032, 0.0772, 0.0115), (0.032, 0.0765, 0.0004),
        (0.032, -0.0765, 0.0004), (0.032, -0.0772, 0.0115),
    ]
    sweep_tube("ElasticBand", band_pts, 0.0038, m["dark"], root, sides=8, closed=True, scale_y=0.32)

    # Cream front title plate with subtle ruled ink lines
    rounded_box("TitlePlate", (-0.008, 0.024, 0.0236), (0.044, 0.026, 0.0010), m["cream"], root, bevel=0.0003, segments=1)
    for ly in (0.018, 0.024, 0.030):
        rounded_box(f"PlateLine_{ly}", (-0.008, ly, 0.0242), (0.034, 0.0012, 0.0004), m["dark"], root, bevel=0.0001, segments=1)

    # Brick-red silk ribbon bookmark curling gently out of the bottom edge (-Y)
    rib_pts = [
        (0.012, -0.066, 0.009), (0.014, -0.079, 0.007),
        (0.019, -0.089, 0.003), (0.024, -0.095, 0.0015),
    ]
    sweep_tube("BookmarkRibbon", rib_pts, 0.0042, m["brick"], root, sides=8, scale_y=0.22)


def build_postcard_set(root, m):
    """Fanned stack of 4 vintage airport postcards tied with twine, featuring a retro travel-poster top card."""
    configs = [
        (-0.010, 0.006, 0.000, -0.22),
        (-0.004, 0.002, 0.0022, 0.14),
        (0.004, -0.002, 0.0044, -0.07),
        (0.010, -0.005, 0.0066, 0.03),
    ]
    for idx, (cx, cy, cz, yaw) in enumerate(configs):
        card = empty(f"Card_{idx}", (cx, cy, cz), root)
        card.rotation_euler.z = yaw
        rounded_box("Paper", (0.0, 0.0, 0.0010), (0.130, 0.086, 0.0018), m["cream"], card, bevel=0.0004, segments=1)
        # Vintage postage stamp corner on lower fanned cards
        if idx < 3:
            rounded_box("Stamp", (0.048, 0.027, 0.0020), (0.015, 0.019, 0.0004),
                        m["brick"] if idx % 2 == 0 else m["teal"], card, bevel=0.0001, segments=1)

    # Top hero postcard travel-poster artwork
    top = card
    rounded_box("SkyUpper", (0.0, 0.014, 0.0020), (0.114, 0.044, 0.0005), m["blue"], top, bevel=0.0, segments=1)
    rounded_box("SkySunset", (0.0, -0.008, 0.0021), (0.114, 0.022, 0.0005), m["orange"], top, bevel=0.0, segments=1)
    # Golden setting sun
    lathe("Sun", [(0.0, 0.0), (0.011, 0.0), (0.011, 0.0006), (0.0, 0.0006)],
          m["yellow"], top, pos=(0.032, 0.014, 0.0022), segments=18)
    # Layered mountain range & runway strip
    extrude_poly("Mountains", [(-0.057, -0.028), (-0.036, 0.008), (-0.012, -0.006),
                               (0.012, 0.018), (0.034, -0.002), (0.057, -0.018), (0.057, -0.028)],
                 0.0023, 0.0005, m["green"], top)
    extrude_poly("Runway", [(-0.032, -0.028), (-0.004, -0.008), (0.006, -0.008), (0.022, -0.028)],
                 0.0026, 0.0004, m["dark"], top)
    # Miniature climbing silhouette airliner on poster
    extrude_poly("PosterPlane", [(-0.018, 0.014), (-0.002, 0.022), (0.004, 0.022),
                                 (-0.006, 0.014), (0.002, 0.007), (-0.004, 0.007)],
                 0.0026, 0.0005, m["cream"], top)
    # Bottom cream caption banner + red airmail stamp
    rounded_box("CaptionBand", (0.0, -0.031, 0.0025), (0.114, 0.012, 0.0006), m["cream"], top, bevel=0.0, segments=1)
    rounded_box("AirmailStamp", (-0.044, 0.025, 0.0026), (0.016, 0.012, 0.0005), m["brick"], top, bevel=0.0, segments=1)

    # Thin cream twine band tying the stack together
    twine_pts = [
        (-0.028, -0.045, 0.0095), (-0.028, 0.045, 0.0095),
        (-0.028, 0.046, 0.0045), (-0.028, 0.045, 0.0004),
        (-0.028, -0.045, 0.0004), (-0.028, -0.046, 0.0045),
    ]
    sweep_tube("TwineBand", twine_pts, 0.0014, m["warm"], root, sides=6, closed=True)


def build_folded_scarf(root, m):
    """Soft pillowy folded woolen scarf with organic rounded fold bends, tartan stripes, and yarn fringes."""
    def pillow_layer(name, pos, yaw, w, d, h, mat):
        # Smooth organic pillowed fabric slab via 4-ring loft with slightly rounded edges
        secs = []
        n = 20
        profile = [(0.0, 0.88), (h * 0.25, 0.99), (h * 0.72, 1.0), (h, 0.86)]
        for z, s in profile:
            sec = []
            for i in range(n):
                a = i * math.tau / n
                ca, sa = math.cos(a), math.sin(a)
                # Superellipse for soft rectangular pillow silhouette
                sx = math.copysign(abs(ca) ** 0.55, ca) * (w * 0.5 * s)
                sy = math.copysign(abs(sa) ** 0.55, sa) * (d * 0.5 * s)
                # Subtle organic cloth ripple
                ripple = 0.0012 * math.sin(sx * 42.0 + sy * 35.0)
                sec.append((sx, sy, z + ripple))
            secs.append(sec)
        obj = loft(name, secs, mat, root, pos=pos, smooth=True, split_angle=60.0)
        obj.rotation_euler.z = yaw
        return obj

    # 3 softly stacked folded woolen layers
    pillow_layer("FoldBot", (0.0, -0.006, 0.000), 0.04, 0.136, 0.106, 0.016, m["purple"])
    pillow_layer("FoldMid", (0.002, 0.005, 0.015), -0.06, 0.138, 0.108, 0.016, m["purple"])
    pillow_layer("FoldTop", (-0.002, -0.003, 0.030), 0.10, 0.134, 0.104, 0.016, m["purple"])

    # Soft tucked U-bend fold spines connecting layers seamlessly on alternating sides
    bend1_pts = [(-0.060, -0.040, 0.015), (-0.064, 0.0, 0.016), (-0.060, 0.040, 0.015)]
    sweep_tube("FoldBendL", bend1_pts, 0.0095, m["purple"], root, sides=12, scale_y=0.72)
    bend2_pts = [(0.060, -0.038, 0.030), (0.064, 0.0, 0.031), (0.060, 0.038, 0.030)]
    sweep_tube("FoldBendR", bend2_pts, 0.0095, m["purple"], root, sides=12, scale_y=0.72)

    # Woven warm cream & gold tartan stripes conforming cleanly across the top layer
    for sx, mat_key in ((-0.042, "cream"), (-0.028, "gold"), (0.016, "cream"), (0.028, "gold"), (0.042, "cream")):
        rounded_box(f"Stripe_{sx}", (sx, -0.003, 0.0472), (0.0055, 0.090, 0.0018),
                    m[mat_key], root, bevel=0.0006, segments=2, rotation=(0.0, 0.0, 0.10))
    for sy in (-0.025, 0.021):
        rounded_box(f"CrossStripe_{sy}", (-0.002, sy, 0.0468), (0.114, 0.0045, 0.0016),
                    m["cream"], root, bevel=0.0005, segments=2, rotation=(0.0, 0.0, 0.10))

    # 11 organically varied twisted yarn fringe tassels draping from the front/back edge
    for i in range(11):
        t = (i / 10.0) - 0.5
        x0 = t * 0.108
        wiggle = math.sin(i * 1.9) * 0.005
        length_var = 0.006 * math.cos(i * 2.3)
        pts = [
            (x0, 0.046, 0.036),
            (x0 + wiggle * 0.5, 0.060, 0.026),
            (x0 + wiggle, 0.072 + length_var, 0.013),
            (x0 + wiggle * 1.2, 0.078 + length_var, 0.004),
        ]
        sweep_tube(f"Fringe_{i}", pts, [0.0022, 0.0020, 0.0019, 0.0016],
                   m["cream"] if i % 3 != 1 else m["gold"], root, sides=7)


def build_ski_gloves(root, m):
    """Pair of insulated winter membrane gloves with ergonomic fingers, palm pads, cuffs, and interlocking clip."""
    for side in (-1, 1):
        g = empty(f"Glove_{side}", (side * 0.050, 0.0, 0.0), root)
        g.rotation_euler.z = side * 0.14

        # Tapered insulated windproof gauntlet cuff (dark membrane)
        cuff_specs = [
            (-0.068, 0.032, 0.018),
            (-0.050, 0.034, 0.020),
            (-0.032, 0.030, 0.017),
        ]
        c_secs = []
        for y, rx, rz in cuff_specs:
            sec = [(rx * math.cos(i * math.tau / 16), y, 0.020 + rz * math.sin(i * math.tau / 16)) for i in range(16)]
            c_secs.append(sec)
        loft("Cuff", c_secs, m["dark"], g, smooth=True, split_angle=55.0)
        # Cinched wrist strap & bright orange reflective piping
        torus("WristCinch", (0.0, -0.036, 0.020), 0.027, 0.0032, m["rubber_dark"], g,
              major_seg=20, minor_seg=8, axis="Y")
        rounded_box("ReflectPipe", (0.0, -0.048, 0.039), (0.050, 0.007, 0.0038), m["orange"], g, bevel=0.0014, segments=2)

        # Contoured padded blue palm & knuckle bolster
        palm_specs = [
            (-0.034, 0.032, 0.017),
            (-0.012, 0.038, 0.021),
            (0.012, 0.039, 0.020),
            (0.028, 0.035, 0.016),
        ]
        p_secs = []
        for y, rx, rz in palm_specs:
            sec = [(rx * math.cos(i * math.tau / 18), y, 0.021 + rz * math.sin(i * math.tau / 18)) for i in range(18)]
            p_secs.append(sec)
        loft("Palm", p_secs, m["blue"], g, smooth=True, split_angle=55.0)
        rounded_box("KnucklePad", (0.0, 0.012, 0.039), (0.056, 0.015, 0.006), m["dark"], g, bevel=0.0025, segments=2)

        # 4 articulated gently curved fingers with reinforced dark grip tips
        fingers = [
            (-0.025, 0.034, 0.0085),
            (-0.008, 0.044, 0.0092),
            (0.009, 0.046, 0.0092),
            (0.026, 0.038, 0.0085),
        ]
        for idx, (fx, flen, fr) in enumerate(fingers):
            x = side * fx
            f_pts = [
                (x, 0.024, 0.021),
                (x, 0.024 + flen * 0.55, 0.023),
                (x, 0.024 + flen, 0.018),
            ]
            sweep_tube(f"Finger_{idx}", f_pts, [fr, fr * 0.92, fr * 0.72], m["blue"], g, sides=10)
            hemisphere(f"FingerTip_{idx}", (x, 0.024 + flen, 0.018), fr * 0.78, fr * 0.78, fr * 0.72,
                       m["dark"], g, segments=10, rings_count=5, upper=True, rotation=(-math.pi / 2.0, 0.0, 0.0))

        # Sculpted opposable thumb angled outward
        t_pts = [
            (side * 0.032, -0.014, 0.019),
            (side * 0.044, 0.002, 0.021),
            (side * 0.050, 0.016, 0.018),
        ]
        sweep_tube("Thumb", t_pts, [0.011, 0.0095, 0.0075], m["blue"], g, sides=10)
        hemisphere("ThumbTip", (side * 0.050, 0.016, 0.018), 0.008, 0.008, 0.0075,
                   m["dark"], g, segments=10, rings_count=5, upper=True)

    # Interlocking black plastic glove clip linking the two cuffs (matches lore!)
    rounded_box("GloveClip", (0.0, -0.056, 0.022), (0.024, 0.010, 0.008), m["rubber_dark"], root, bevel=0.002, segments=2)
    sweep_tube("ClipStrapL", [(-0.028, -0.054, 0.022), (-0.010, -0.056, 0.022)], 0.0025, m["dark"], root, sides=6)
    sweep_tube("ClipStrapR", [(0.028, -0.054, 0.022), (0.010, -0.056, 0.022)], 0.0025, m["dark"], root, sides=6)


def build_toiletry_pouch(root, m):
    """Structured waxed-canvas dopp kit with pillowy lofted body, leather corners, front zip pocket, and grab loop."""
    # Pillowy lofted waxed-canvas pouch body (length ~0.175m along X, height ~0.080m)
    pouch_specs = [
        (0.000, 0.074, 0.039),
        (0.012, 0.086, 0.046),
        (0.038, 0.088, 0.047),
        (0.064, 0.084, 0.042),
        (0.078, 0.076, 0.030),
        (0.081, 0.068, 0.022),
    ]
    n = 24
    secs = []
    for z, rx, ry in pouch_specs:
        sec = []
        for i in range(n):
            a = i * math.tau / n
            ca, sa = math.cos(a), math.sin(a)
            x = math.copysign(abs(ca) ** 0.55, ca) * rx
            y = math.copysign(abs(sa) ** 0.55, sa) * ry
            sec.append((x, y, z))
        secs.append(sec)
    loft("PouchBody", secs, m["purple"], root, smooth=True, split_angle=55.0)

    # Contrast caramel-leather bottom reinforcement corners & front stitched brand patch
    for sx in (-1, 1):
        rounded_box(f"LeatherCorner_{sx}", (sx * 0.075, 0.0, 0.012), (0.026, 0.082, 0.022),
                    m["leather"], root, bevel=0.006, segments=3)
    rounded_box("BrandPatch", (-0.036, -0.046, 0.044), (0.036, 0.004, 0.018), m["cream"], root, bevel=0.001, segments=2)

    # Secondary front zippered compartment pocket (matches "multiple zippered compartments" lore!)
    rounded_box("FrontPocket", (0.016, -0.044, 0.032), (0.074, 0.012, 0.042), m["purple_dark"], root, bevel=0.004, segments=3)
    sweep_tube("FrontZipper", [(-0.018, -0.050, 0.049), (0.050, -0.050, 0.049)], 0.0022, m["brass"], root, sides=8)
    rounded_box("FrontPull", (0.044, -0.053, 0.047), (0.012, 0.003, 0.005), m["steel"], root, bevel=0.0008, segments=1)

    # Top main brass-toothed zipper track & leather pull tab
    top_zip_pts = [(-0.068, 0.0, 0.077), (-0.054, 0.0, 0.082), (0.054, 0.0, 0.082), (0.068, 0.0, 0.077)]
    sweep_tube("TopZipperTape", top_zip_pts, 0.0042, m["dark"], root, sides=8, scale_y=0.55)
    sweep_tube("TopZipperTeeth", top_zip_pts, 0.0024, m["brass"], root, sides=8)
    rounded_box("MainSlider", (0.034, 0.0, 0.084), (0.010, 0.008, 0.005), m["steel"], root, bevel=0.001, segments=2)
    rounded_box("LeatherPull", (0.048, -0.007, 0.083), (0.020, 0.007, 0.003), m["leather"], root,
                bevel=0.001, segments=2, rotation=(0.0, 0.12, -0.35))

    # Riveted side webbing carry strap loop
    loop_pts = [
        (0.083, -0.016, 0.048), (0.102, -0.014, 0.042),
        (0.106, 0.0, 0.040), (0.102, 0.014, 0.042), (0.083, 0.016, 0.048),
    ]
    sweep_tube("CarryLoop", loop_pts, 0.0042, m["leather"], root, sides=8, scale_y=0.5)
    for sy in (-0.016, 0.016):
        lathe(f"Rivet_{sy}", [(0.0, 0.0), (0.0028, 0.0), (0.0024, 0.0022), (0.0, 0.0025)],
              m["brass"], root, pos=(0.084, sy, 0.048), segments=10, axis="X")


def build_toilet_paper(root, m):
    """Standard 2-ply toilet paper roll with kraft cardboard core and trailing perforated sheet."""
    r_in = 0.0205
    r_mid = 0.0225
    r_out = 0.0525
    h = 0.100

    # Inner hollow kraft cardboard tube (slightly proud by 0.4mm at ends for crisp silhouette)
    core_prof = [
        (r_in, 0.0), (r_mid, 0.0), (r_mid, h), (r_in, h), (r_in, 0.0),
    ]
    lathe("CardboardCore", core_prof, m["cardboard"], root, segments=28, cap_bottom=False, cap_top=False)

    # Spiral seam line inside cardboard core
    core_seam = [
        ((r_in - 0.0003) * math.cos(t), (r_in - 0.0003) * math.sin(t), 0.006 + (t / (math.tau * 1.4)) * (h - 0.012))
        for t in [i * (math.tau * 1.4) / 24.0 for i in range(25)]
    ]
    sweep_tube("CoreSpiralSeam", core_seam, 0.0005, m["warm"], root, sides=6)

    # Main rolled paper body with concentric layer ridges on top and bottom faces
    roll_prof = [
        (r_mid, 0.0008),
        (0.028, 0.0010), (0.030, 0.0004), (0.032, 0.0010),
        (0.037, 0.0004), (0.039, 0.0010), (0.044, 0.0004), (0.046, 0.0010),
        (0.0505, 0.0006), (r_out, 0.0025),
        (r_out, h - 0.0025), (0.0505, h - 0.0006),
        (0.046, h - 0.0010), (0.044, h - 0.0004), (0.039, h - 0.0010),
        (0.037, h - 0.0004), (0.032, h - 0.0010), (0.030, h - 0.0004),
        (0.028, h - 0.0010), (r_mid, h - 0.0008),
        (r_mid, 0.0008),
    ]
    lathe("PaperRoll", roll_prof, m["paper_white"], root, segments=36, cap_bottom=False, cap_top=False, split_angle=45.0)

    # Loose trailing paper sheet peeling tangentially off the roll and draping onto the floor
    flap_pts = [
        (r_out - 0.0008, 0.0),
        (r_out + 0.0006, -0.018),
        (r_out - 0.0015, -0.038),
        (r_out - 0.0110, -0.056),
        (r_out - 0.0280, -0.068),
    ]
    thickness = 0.0016
    flap_secs = []
    for i, (px, py) in enumerate(flap_pts):
        nx = 1.0 if i < 2 else 0.65
        ny = 0.0 if i < 2 else -0.75
        d = math.hypot(nx, ny)
        nx, ny = nx / d, ny / d
        flap_secs.append([
            (px, py, 0.0015),
            (px + nx * thickness, py + ny * thickness, 0.0015),
            (px + nx * thickness, py + ny * thickness, h - 0.0015),
            (px, py, h - 0.0015),
        ])
    loft("LooseSheet", flap_secs, m["paper_white"], root, closed_u=True, smooth=True, split_angle=50.0)

    # Subtle perforated tear-line dashes across the loose sheet
    px_tear, py_tear = flap_pts[2]
    for k in range(7):
        tz = 0.008 + k * ((h - 0.016) / 6.0)
        rounded_box(f"PerfDash_{k}", (px_tear + 0.0009, py_tear, tz), (0.0008, 0.0010, 0.0065),
                    m["cream"], root, bevel=0.0002, segments=1)
