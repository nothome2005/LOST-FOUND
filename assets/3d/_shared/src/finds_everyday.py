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
    knurled_cylinder("TwistCap", (0.0, 0.0, 0.171), 0.0225, 0.020, m["rubber_dark"], root, teeth=26, depth=0.0010)
    lathe("CapDome", [(0.0, 0.0), (0.021, 0.0), (0.0185, 0.004), (0.0, 0.0045)],
          m["rubber_dark"], root, pos=(0.0, 0.0, 0.181), segments=24)

    # Perpendicular loops interlock through the cap eye. The straight side
    # of the clip is a separate hinged gate.
    torus("CapLoop", (0, 0, 0.184), 0.008, 0.0024, m["rubber_dark"], root,
          major_seg=20, minor_seg=10, arc=math.pi, rotation=(math.pi / 2, 0, math.pi / 2))
    clip = []
    for i in range(13):
        a = math.pi * i / 12
        clip.append((0.011 * math.cos(a), 0, 0.206 + 0.011 * math.sin(a)))
    for i in range(11):
        a = math.pi + math.pi * i / 10
        clip.append((0.009 * math.cos(a), 0, 0.198 + 0.009 * math.sin(a)))
    clip.append((0.010, 0, 0.200))
    sweep_tube("Carabiner", clip, 0.0023, m["orange"], root, sides=12)
    sweep_tube("CarabinerGate", [(0.010, 0, 0.199), (0.011, 0, 0.207)],
               0.00255, m["rubber_dark"], root, sides=12)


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
    n_pts = pleats * 6
    canopy_specs = [
        (-0.112, 0.006, 0.0055),
        (-0.095, 0.014, 0.0115),
        (-0.065, 0.024, 0.0195),
        (-0.020, 0.027, 0.0220),
        (-0.006, 0.025, 0.0225),
        (0.000, 0.0238, 0.0220),
        (0.008, 0.0234, 0.0215),
        (0.016, 0.0238, 0.0220),
        (0.023, 0.0260, 0.0220),
        (0.034, 0.027, 0.0225),
        (0.056, 0.025, 0.0210),
        (0.064, 0.014, 0.0125),
    ]
    secs = []
    for y, r_out, r_in in canopy_specs:
        sec = []
        for i in range(n_pts):
            ang = i * math.tau / n_pts + 2.3 * y
            fold = (1.0, 0.91, 0.63, 0.26, 0.0, 0.71)[i % 6]
            r = r_in + fold * (r_out - r_in)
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
    lathe("FastenerStrap", [(0.0215, -0.008), (0.0242, -0.008),
          (0.0248, -0.007), (0.0248, 0.007), (0.0242, 0.008), (0.0215, 0.008)],
          m["dark"], root, pos=(0.0, 0.008, cz), segments=24, axis="Y", cap_bottom=False, cap_top=False)
    lathe("SnapButton", [(0.0, 0.0), (0.0045, 0.0), (0.0042, 0.0022), (0.0, 0.0025)],
          m["brass"], root, pos=(0.0, 0.008, cz + 0.0243), segments=14)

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
    cord_pts = []
    for i in range(28):
        a = math.tau * i / 28
        cord_pts.append((0.014 - 0.014 * math.cos(a), 0.126 + 0.012 * math.sin(a),
                         cz - 0.007 + 0.007 * math.cos(a) + 0.003 * math.sin(a)))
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
    """Fanned postcards with vintage travel artwork and a continuous elastic loop."""
    from modeling import paint_group
    paint_group("Printed stock", [m[k] for k in ("cream", "brick", "teal", "blue", "orange",
                                                 "yellow", "green", "dark")], 0.73)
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
        if idx == 0:
            # Address rules, perforated stamp border and postmark on the reverse.
            def ink(name, x, y, w, h, color="blue"):
                z = -0.0001 if name == "Perforation" else 0.0
                rounded_box(name, (x, y, z), (w, h, 0.0003), m[color], card, bevel=0)
            ink("Divider", 0.004, 0.0, 0.0008, 0.064)
            for row in range(4):
                ink(f"Address_{row}", 0.034, 0.002 - row * 0.009, 0.042, 0.0008)
            ink("Postage", 0.046, 0.024, 0.017, 0.021, "brick")
            for i in range(6):
                for sign in (-1, 1):
                    ink("Perforation", 0.046 + sign * 0.0084, 0.015 + 0.0035 * i, 0.0012, 0.0015, "cream")
            torus("Cancellation", (0.036, 0.020, -0.00032), 0.009, 0.00034, m["dark"], card,
                  major_seg=24, minor_seg=5)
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
    rounded_box("CaptionBand", (0.0, -0.031, 0.0027), (0.114, 0.012, 0.0006), m["cream"], top, bevel=0.0, segments=1)
    rounded_box("AirmailStamp", (-0.044, 0.025, 0.0026), (0.016, 0.012, 0.0005), m["brick"], top, bevel=0.0, segments=1)

    for i in range(4):
        rounded_box("Centerline", (-0.004 - i * 0.0004, -0.011 - i * 0.004, 0.0031),
                    (0.00075 + i * 0.00032, 0.0022, 0.0003), m["cream"], top, bevel=0)

    # Envelope of the rotated paper edges at the binding, inflated by the cord radius.
    x = -0.023
    radius = 0.00115
    corners = sorted((cy + (x - cx) * math.tan(a) + sign * 0.043 / math.cos(a), z + height)
                     for cx, cy, z, a in configs for sign in (-1, 1) for height in (0.0001, 0.0019))
    # A taut loop follows the convex hull of the cross-section. Include the
    # raised illustration where the cord crosses the face of the top card.
    corners.extend([(-0.034, 0.0096), (0.031, 0.0096)])
    corners.sort()

    def chain(points):
        result = []
        for y, z in points:
            while len(result) >= 2:
                ay, az = result[-2]
                by, bz = result[-1]
                if (by - ay) * (z - az) > (bz - az) * (y - ay):
                    break
                result.pop()
            result.append((y, z))
        return result[:-1]

    hull = chain(corners) + chain(reversed(corners))
    twine_pts = []
    for i, (y, z) in enumerate(hull):
        ay, az = hull[i - 1]
        by, bz = hull[(i + 1) % len(hull)]
        start = math.atan2(ay - y, z - az)
        span = (math.atan2(y - by, bz - z) - start) % math.tau
        steps = max(1, math.ceil(span / 0.25))
        for j in range(steps + 1):
            a = start + j * span / steps
            twine_pts.append((x, y + 0.0016 * math.cos(a), z + radius * math.sin(a)))
    sweep_tube("TwineBand", twine_pts, radius, m["warm"], root, sides=12, closed=True)

    # The stack is rigid, so all four cards can share one printed surface.
    for group in root.children:
        if group.type == "EMPTY":
            for piece in group.children:
                transform = group.matrix_basis @ piece.matrix_basis
                piece.parent = root
                piece.matrix_basis = transform


def build_folded_scarf(root, m):
    """A single continuous S-fold with a packed twill repeat and draped yarn ends."""
    import bpy

    # Interleave warp and weft in a two-over-two twill. Keep the tile in the
    # blend and GLB so a fresh build needs no generated source files on disk.
    wool = m["purple"]
    tile = bpy.data.images.new("Plum tartan", width=128, height=128, alpha=False)
    pixels = []

    def yarn(i):
        d = abs(i - 64)
        if d < 6 or 13 <= d <= 15:
            return (0.95, 0.86, 0.72)
        if 34 <= d <= 37:
            return (0.89, 0.60, 0.24)
        if d < 23 or d >= 53:
            return (0.30, 0.19, 0.34)
        return (0.56, 0.39, 0.55)

    for j in range(128):
        for i in range(128):
            warp = 0.74 if (i - j) % 4 < 2 else 0.26
            light = 0.96 + 0.04 * math.cos((i + j) * math.pi)
            pixels.extend(light * (a * warp + b * (1 - warp)) for a, b in zip(yarn(i), yarn(j)))
            pixels.append(1.0)
    tile.pixels.foreach_set(pixels)
    tile.pack()
    tex = wool.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = tile
    tex.location = (-400, 300)
    wool.node_tree.links.new(tex.outputs["Color"], wool.node_tree.nodes["Principled BSDF"].inputs["Base Color"])

    # Centreline in millimetres. Cross-sections turn with the fabric so the
    # pattern rolls over the outside bends instead of stretching up the sides.
    path = []
    for layer in range(3):
        sign = 1 if layer != 1 else -1
        for k in range(13):
            path.append((sign * (k - 6) * 8, 8 + 16 * layer, layer * math.pi))
        if layer < 2:
            for k in range(1, 10):
                a = math.pi * k / 10
                path.append((sign * (48 + 8 * math.sin(a)), 16 + 16 * layer - 8 * math.cos(a),
                             layer * math.pi + a))

    path = [(-52, 8, 0), (-50, 8, 0)] + path + [(-50, 40, math.tau), (-52, 40, math.tau)]

    # Rounded hems and a slightly crowned face, with the UV seam underneath.
    section = [(x, -7.6) for x in range(-60, 61, 10)]
    section += [(65, -6), (68, -3), (68, 2), (66, 5)]
    section += [(x, 7.6) for x in range(60, -61, -10)]
    section += [(-66, 5), (-68, 2), (-68, -3), (-65, -6)]
    rings = []
    for i, (y, z, angle) in enumerate(path):
        ring = []
        for x, depth in section:
            turn = math.sin(angle)
            end_distance = min(i, len(path) - i - 1)
            if end_distance < 2:
                depth *= (0.50, 0.88)[end_distance]
            # Ease the ends into rounded folds, with small relaxed diagonal creases.
            edge = (abs(x) / 68) ** 6
            shift = 2.7 * math.sin(i * 0.13)
            ripple = (0.9 * math.sin(0.14 * x + y * 0.08) + 0.6 * math.cos(0.18 * y - 0.05 * x))
            py = y - depth * turn + 0.04 * x - 4 * edge * y / 48
            pz = z + depth * math.cos(angle) + ripple * min(1, z / 38)
            ring.append(((x + shift) / 1000, py / 1000, max(0, pz) / 1000))
        rings.append(ring)
    cloth = loft("FoldedWool", rings, wool, root, split_angle=65)
    cloth["preserve_uvs"] = True
    uv = cloth.data.uv_layers.new(name="UVMap")
    n = len(section)
    across = [0.0]
    for k in range(n):
        across.append(across[-1] + math.dist(section[k], section[(k + 1) % n]))
    along = [0.0]
    for prev, cur in zip(path, path[1:]):
        along.append(along[-1] + math.dist(prev[:2], cur[:2]))
    for face in cloth.data.polygons:
        seam = any(v % n == n - 1 for v in face.vertices)
        for loop in face.loop_indices:
            row, col = divmod(cloth.data.loops[loop].vertex_index, n)
            if len(face.vertices) == n:
                u, v = section[col]
            else:
                u = across[n if seam and col == 0 else col]
                v = along[row]
            uv.data[loop].uv = (u / 49, v / 49)

    for i in range(17):
        x = (i - 8) * 0.0068
        wave = 0.0026 * math.sin(i * 2.4)
        tip = 0.080 + 0.003 * math.sin(i * 1.6)
        strand = [(x + 0.0026, -0.042, 0.040), (x + 0.0025, -0.054, 0.040),
                  (x + 0.002, -0.061, 0.035), (x + wave, -0.066, 0.023),
                  (x + wave, -0.068, 0.010), (x, -0.072, 0.0038),
                  (x - wave, -tip, 0.0016)]
        sweep_tube(f"Fringe_{i}", strand, [0.0021, 0.0024, 0.0022, 0.002, 0.002, 0.0022, 0.0018],
                   m[("cream", "purple_dark", "gold", "purple_dark")[i % 4]], root,
                   sides=8, scale_y=0.70, split_angle=65)


def build_ski_gloves(root, m):
    """Pair of insulated winter membrane gloves with ergonomic fingers, palm pads, cuffs, and interlocking clip."""
    for side in (-1, 1):
        g = empty(f"Glove_{side}", (side * 0.050, 0.0, 0.0), root)
        g.rotation_euler.z = side * 0.14

        # Tapered insulated windproof gauntlet cuff (dark membrane)
        # Start deep inside the sleeve, roll over the lip and return along
        # the outer shell. The first cap sits 26 mm behind the opening.
        cuff_specs = [
            (-0.044, 0.022, 0.010), (-0.053, 0.025, 0.012),
            (-0.066, 0.026, 0.012), (-0.069, 0.027, 0.013),
            (-0.070, 0.030, 0.016), (-0.069, 0.033, 0.018),
            (-0.065, 0.034, 0.019), (-0.050, 0.034, 0.020),
            (-0.037, 0.030, 0.017), (-0.032, 0.030, 0.017),
        ]
        def oval(y, rx, rz):
            return [(rx * math.cos(i * math.tau / 24), y, 0.020 + rz * math.sin(i * math.tau / 24))
                    for i in range(24)]

        cuff = loft("Cuff", [oval(*spec) for spec in cuff_specs], m["dark"], g, split_angle=65)
        cuff.data.materials.append(m["rubber_dark"])
        for poly in cuff.data.polygons:
            if poly.index < 3 * 24 or poly.index == (len(cuff_specs) - 1) * 24:
                poly.material_index = 1
        sweep_tube("WristCinch", oval(-0.037, 0.031, 0.0175), 0.0025,
                   m["rubber_dark"], g, sides=8, closed=True)
        pipe = [(0.034 * math.cos(a), -0.050, 0.020 + 0.020 * math.sin(a))
                for a in (math.pi * (0.20 + k * 0.05) for k in range(13))]
        sweep_tube("ReflectPipe", pipe, 0.0016, m["orange"], g, sides=8, scale_y=1.7)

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
                   m["dark"], g, segments=10, rings_count=5, upper=True, rotation=(-math.pi / 2, 0.0, -side * 0.37))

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
    roll = lathe("PaperRoll", roll_prof, m["paper_white"], root, segments=44,
                 cap_bottom=False, cap_top=False, split_angle=45.0)
    for vertex in roll.data.vertices:
        p = vertex.co
        if p.z > h / 2:
            a = math.atan2(p.y, p.x)
            p.z += 0.00031 * math.sin(5 * a + 480 * math.hypot(p.x, p.y))

    # The loose sheet starts buried in the roll and follows its cylindrical
    # surface before curling away, with a softer corner and a scalloped edge.
    def point(t, v, relief=0):
        free = max(0.0, (t - 0.44) / 0.56)
        a = -1.46 * t + 0.023 * t**6 * math.cos(v * math.tau * 5)
        radius = r_out - 0.0016 + 0.0025 * min(1, t * 4)
        radius += free**2 * (0.008 + 0.002 * math.sin(v * 9) + 0.003 * v) + relief
        z = 0.0016 + (h - 0.0032) * v + 0.00045 * math.sin(t * 11)
        return (radius * math.cos(a), radius * math.sin(a), z)

    sections = [[point(i / 24, v / 21) for v in range(22)] for i in range(25)]
    flap = loft("LooseSheet", sections, m["paper_white"], root, closed_u=False, split_angle=0)
    mod = flap.modifiers.new("Two plies", "SOLIDIFY")
    mod.thickness = 0.00072
    mod.offset = 0
    for k in range(10):
        v = (k + 0.5) / 10
        pts = [point(0.625, v + dv, 0.00032) for dv in (-0.029, 0, 0.029)]
        sweep_tube(f"PerfDash_{k}", pts, 0.00047, m["cream"], root, sides=6)
    # Shallow embossed lozenges on the attached part of the sheet.
    for k in range(6):
        v = (k + 0.5) / 6
        pts = [point(0.42 + 0.07 * math.cos(a)**3, v + 0.06 * math.sin(a)**3, 0.00030)
               for a in (i * math.tau / 12 for i in range(12))]
        sweep_tube(f"Quilt_{k}", pts, 0.00054, m["paper_white"], root, sides=6, closed=True)
