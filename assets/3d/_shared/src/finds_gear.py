"""High-craft Blender builders for travel gear, optics, and timepieces."""

import math

from find_mesh import (
    aviator_lens_2d,
    extrude_poly,
    hemisphere,
    knurled_cylinder,
    lathe,
    loft,
    rounded_box,
    sweep_tube,
    torus,
)


def build_travel_camera(root, m):
    """1980s 35mm SLR camera with pentaprism, telescoping lens, dials, and front facing -Y."""
    from instrument_print import Print, decal

    m = dict(m, dark=m["leather_dark"], brass=m["steel"], brick=m["leather"])
    # Central textured dark leatherette body wrap
    rounded_box("BodyWrap", (0.0, 0.0, 0.036), (0.132, 0.042, 0.054), m["leather_dark"], root, bevel=0.004, segments=3)
    # Brushed satin-silver top & bottom plates
    rounded_box("TopPlate", (0.0, 0.0, 0.064), (0.134, 0.044, 0.012), m["steel"], root, bevel=0.003, segments=3)
    rounded_box("BottomPlate", (0.0, 0.0, 0.005), (0.134, 0.044, 0.010), m["steel"], root, bevel=0.0025, segments=2)

    # Sculpted right-hand ergonomic grip (photographer's right = -X when lens faces -Y)
    rounded_box("ErgonomicGrip", (-0.052, -0.016, 0.035), (0.026, 0.020, 0.052), m["leather"], root, bevel=0.006, segments=3)

    # Characteristic SLR angled pentaprism hump centered on top
    prism_secs = [
        [(-0.024, -0.020, 0.068), (0.024, -0.020, 0.068), (0.024, 0.018, 0.068), (-0.024, 0.018, 0.068)],
        [(-0.018, -0.016, 0.080), (0.018, -0.016, 0.080), (0.018, 0.015, 0.080), (-0.018, 0.015, 0.080)],
        [(-0.011, -0.011, 0.085), (0.011, -0.011, 0.085), (0.011, 0.012, 0.085), (-0.011, 0.012, 0.085)],
    ]
    loft("Pentaprism", prism_secs, m["steel"], root, smooth=True, split_angle=35.0)
    # Metal hot-shoe mount on top of pentaprism
    rounded_box("HotShoe", (0.0, 0.001, 0.0865), (0.017, 0.016, 0.003), m["dark"], root, bevel=0.0006, segments=1)

    # Multi-step telescoping SLR lens facing -Y (Godot +Z!)
    lx, lz = 0.004, 0.036
    # Chrome bayonet mount ring
    lathe("MountRing", [(0.022, 0.0), (0.028, 0.0), (0.028, 0.005), (0.025, 0.006), (0.022, 0.006)],
          m["steel"], root, pos=(lx, -0.021, lz), segments=28, rotation=(math.pi / 2.0, 0.0, 0.0))
    # Rear lens barrel
    lathe("LensBase", [(0.020, 0.0), (0.0255, 0.0), (0.0255, 0.016), (0.024, 0.018), (0.020, 0.018)],
          m["dark"], root, pos=(lx, -0.025, lz), segments=28, rotation=(math.pi / 2.0, 0.0, 0.0))
    # Knurled tactile focus ring
    knurled_cylinder("FocusRing", (lx, -0.038, lz), 0.0265, 0.014, m["dark"], root,
                     teeth=32, depth=0.0012, rotation=(math.pi / 2.0, 0.0, 0.0))
    # Satin-silver aperture accent ring + red index dot
    torus("ApertureRing", (lx, -0.030, lz), 0.0256, 0.0014, m["steel"], root,
          major_seg=28, minor_seg=8, axis="Y")
    hemisphere("IndexDot", (lx, -0.030, lz + 0.0265), 0.0018, 0.0018, 0.0014, m["brick"], root,
               segments=10, rings_count=5, upper=True)
    # Front tapered lens hood / filter ring
    hood_prof = [
        (0.024, 0.0), (0.026, 0.0), (0.026, 0.011), (0.0245, 0.012),
        (0.021, 0.012), (0.0195, 0.005), (0.0195, 0.0),
    ]
    lathe("LensHood", hood_prof, m["dark"], root, pos=(lx, -0.044, lz), segments=28,
          rotation=(math.pi / 2.0, 0.0, 0.0), cap_bottom=False, cap_top=False)
    # Recessed dark multi-coated curved glass lens element
    hemisphere("LensGlass", (lx, -0.049, lz), 0.0195, 0.0195, 0.0045, m["glass_reflect"], root,
               segments=24, rings_count=8, upper=True, rotation=(math.pi / 2.0, 0.0, 0.0))

    # Top controls: shutter speed dial, shutter release, film advance lever (left of viewer = -X)
    knurled_cylinder("ShutterDial", (-0.035, 0.0, 0.073), 0.009, 0.006, m["dark"], root, teeth=18, depth=0.0007)
    lathe("ShutterCollar", [(0.0, 0.0), (0.0065, 0.0), (0.0065, 0.004), (0.005, 0.006), (0.0, 0.006)],
          m["steel"], root, pos=(-0.052, -0.006, 0.070), segments=16)
    lathe("ShutterButton", [(0.0, 0.0), (0.0042, 0.0), (0.0042, 0.0035), (0.003, 0.0042), (0.0, 0.0042)],
          m["brick"], root, pos=(-0.052, -0.006, 0.074), segments=16)
    sweep_tube("AdvanceLever", [(-0.035, 0.002, 0.073), (-0.046, 0.012, 0.074), (-0.058, 0.016, 0.074)],
               0.0025, m["steel"], root, sides=8, scale_y=0.5)

    # Film rewind crank on opposite side (+X)
    lathe("RewindKnob", [(0.0, 0.0), (0.0095, 0.0), (0.0095, 0.007), (0.0085, 0.008), (0.0, 0.008)],
          m["steel"], root, pos=(0.046, 0.0, 0.070), segments=18)
    rounded_box("RewindArm", (0.041, -0.002, 0.0785), (0.016, 0.0045, 0.0025), m["dark"], root, bevel=0.0005, segments=1)

    # Steel strap lugs on sides & optical viewfinder eyepiece on back (+Y)
    for side in (-1, 1):
        torus(f"StrapLug_{side}", (side * 0.068, 0.0, 0.052), 0.0045, 0.0014, m["brass"], root,
              major_seg=14, minor_seg=6, axis="Y")
    rounded_box("ViewfinderEyepiece", (0.0, 0.022, 0.068), (0.018, 0.006, 0.012), m["dark"], root, bevel=0.0015, segments=2)
    rounded_box("ViewfinderGlass", (0.0, 0.0245, 0.068), (0.012, 0.002, 0.008), m["glass_reflect"], root, bevel=0.0004, segments=1)
    for side in (-1, 1):
        rounded_box("EyecupSide", (side*.0073, .025, .068), (.0025, .004, .010),
                    m["dark"], root, bevel=.0007, segments=2)
        rounded_box("EyecupRim", (0, .025, .068+side*.005), (.015, .004, .002),
                    m["dark"], root, bevel=.0007, segments=2)

    # Slide-in film carton end in the rear reminder holder.
    rounded_box("MemoFrame", (.004, .021, .034), (.047, .004, .035), m["steel"], root,
                bevel=.0015, segments=2)
    rounded_box("MemoSlot", (.004, .023, .034), (.044, .001, .032), m["dark"], root,
                bevel=.0004, segments=1)
    memo = Print(256, 176, "F5DCAC")
    memo.rect(0, 0, 256, 42, "A63932")
    memo.text(128, 7, "SUN / 35MM", 4, "FFF6DB", centered=True)
    memo.text(13, 59, "400", 8, "302725")
    memo.text(170, 59, "ISO", 4, "302725")
    memo.text(170, 99, "36", 4, "A63932")
    for i in range(3):
        memo.rect(0, 140+i*12, 256, 9, ("F2A630", "E36929", "B3362E")[i])
    decal(root, "FilmMemo", memo.ink("Film stock"), (.004, .02365, .034), .037, .026,
          rotation=(math.pi/2, 0, math.pi))
    rounded_box("ThumbPad", (-.052, .021, .035), (.021, .005, .041),
                m["leather"], root, bevel=.002, segments=2)
    for i in range(6):
        rounded_box("ThumbRib", (-.052, .0235, .023+i*.0048), (.016, .0016, .0019),
                    m["leather"], root, bevel=.0006, segments=1)
    knurled_cylinder("ModeWheel", (-.030, .022, .044), .009, .005, m["steel"], root,
                     teeth=18, depth=.00085, axis="Y")
    lathe("ModeInset", [(.0067, 0), (.0067, .001)], m["dark"], root,
          pos=(-.030, .024, .044), segments=20, axis="Y")
    rounded_box("ModePointer", (-.030, .025, .048), (.0015, .0008, .004),
                m["brick"], root, bevel=.0002, segments=1)
    for z in (.022, .031):
        lathe("Selector", [(.0037, 0), (.0037, .002), (.003, .003)], m["steel"], root,
              pos=(-.030, .0208, z), segments=14, axis="Y")
    for z in (.023, .046):
        lathe("FilmDoorHinge", [(.002, 0), (.002, .016)], m["steel"], root,
              pos=(.058, .021, z-.008), segments=10)
    # Self-timer lever on front face
    rounded_box("SelfTimer", (0.044, -0.0225, 0.040), (0.0045, 0.003, 0.016), m["steel"], root, bevel=0.0008, segments=1)


def build_alarm_clock(root, m):
    """Vintage mechanical twin-bell alarm clock with brass bells, ball feet, and hands set to 06:15."""
    m = dict(m, steel=m["brass"])
    cz = 0.054
    # Turned brass ball feet (instead of boxy slabs)
    for side in (-1, 1):
        foot_prof = [
            (0.0, 0.0), (0.0055, 0.0), (0.0082, 0.004), (0.0082, 0.009),
            (0.0055, 0.013), (0.0045, 0.017), (0.0, 0.017),
        ]
        lathe(f"BrassFoot_{side}", foot_prof, m["brass"], root, pos=(side * 0.029, 0.0, 0.0),
              segments=16, rotation=(0.0, -side * 0.32, 0.0))

    # Smooth rounded petrol-teal enamel drum casing (axis Y, front dial = -Y)
    body_prof = [
        (0.0, -0.018), (0.042, -0.018), (0.048, -0.014), (0.049, -0.008),
        (0.049, 0.010), (0.047, 0.016), (0.041, 0.019), (0.0, 0.019),
    ]
    lathe("ClockBody", body_prof, m["teal"], root, pos=(0.0, 0.0, cz), segments=32, axis="Y")

    # Stepped brushed-brass front bezel ring
    torus("FrontBezel", (0.0, -0.017, cz), 0.045, 0.0045, m["brass"], root,
          major_seg=32, minor_seg=10, axis="Y")
    # Recessed warm ivory dial face
    lathe("DialFace", [(0.0, -0.002), (0.0425, -0.002), (0.0425, 0.002), (0.0, 0.002)],
          m["cream"], root, pos=(0.0, -0.0185, cz), segments=32, axis="Y")

    # 12 crisp hour markers (bolder at 12, 3, 6, 9)
    for i in range(12):
        ang = i * math.tau / 12.0
        major = (i % 3 == 0)
        w = 0.0032 if major else 0.0018
        h = 0.0075 if major else 0.0042
        r = 0.0355 if major else 0.0368
        rounded_box(f"Tick_{i}", (r * math.sin(ang), -0.0205, cz + r * math.cos(ang)),
                    (w, 0.0014, h), m["dark"], root, bevel=0.0003, segments=1,
                    rotation=(0.0, ang, 0.0))

    # Hands pointing to 06:15 (matches lore!)
    # Hour hand pointing just past 6 (187.5 deg clockwise from 12)
    h_ang = math.radians(187.5)
    rounded_box("HourHand", (0.010 * math.sin(h_ang), -0.0215, cz + 0.010 * math.cos(h_ang)),
                (0.0036, 0.0016, 0.022), m["dark"], root, bevel=0.0004, segments=1,
                rotation=(0.0, h_ang, 0.0))
    # Minute hand pointing to 3 (90 deg clockwise from 12)
    m_ang = math.radians(90.0)
    rounded_box("MinuteHand", (0.0145 * math.sin(m_ang), -0.0222, cz + 0.0145 * math.cos(m_ang)),
                (0.0026, 0.0014, 0.031), m["dark"], root, bevel=0.0004, segments=1,
                rotation=(0.0, m_ang, 0.0))
    # Thin brick-red alarm pointer hand pointing to 10:30 (315 deg)
    a_ang = math.radians(315.0)
    rounded_box("AlarmHand", (0.0105 * math.sin(a_ang), -0.0228, cz + 0.0105 * math.cos(a_ang)),
                (0.0014, 0.0010, 0.023), m["brick"], root, bevel=0.0002, segments=1,
                rotation=(0.0, a_ang, 0.0))
    # Brass center cap nut
    lathe("CenterCap", [(0.0, 0.0), (0.0035, 0.0), (0.0032, 0.0035), (0.0, 0.004)],
          m["brass"], root, pos=(0.0, -0.021, cz), segments=14, rotation=(math.pi / 2.0, 0.0, 0.0))

    # Twin smooth hemispherical brass bells on angled posts
    for side in (-1, 1):
        lathe(f"BellPost_{side}", [(0.0, 0.0), (0.003, 0.0), (0.003, 0.015), (0.0, 0.015)],
              m["steel"], root, pos=(side * 0.026, 0.0, cz + 0.041), segments=12,
              rotation=(0.0, side * 0.56, 0.0))
        hemisphere(f"Bell_{side}", (side * 0.033, 0.0, cz + 0.047), 0.019, 0.019, 0.014,
                   m["brass"], root, segments=28, rings_count=8, upper=True,
                   rotation=(0.0, side * 0.56, 0.0))
        lathe(f"BellNut_{side}", [(0.0, 0.0), (0.0032, 0.0), (0.0025, 0.0035), (0.0, 0.0035)],
              m["steel"], root, pos=(side * 0.0405, 0.0, cz + 0.058), segments=12,
              rotation=(0.0, side * 0.56, 0.0))

    # Central chrome striker hammer & looped wire top handle
    lathe("HammerStem", [(0.0, 0.0), (0.002, 0.0), (0.002, 0.015), (0.0, 0.015)],
          m["steel"], root, pos=(0.0, 0.0, cz + 0.047), segments=10)
    hemisphere("HammerHead", (0.0, 0.0, cz + 0.062), 0.0055, 0.0045, 0.0045, m["steel"], root,
               segments=14, rings_count=6, upper=True)
    handle_pts = [
        (-0.020, 0.0, cz + 0.045),
        (-0.019, 0.0, cz + 0.064),
        (-0.010, 0.0, cz + 0.071),
        (0.010, 0.0, cz + 0.071),
        (0.019, 0.0, cz + 0.064),
        (0.020, 0.0, cz + 0.045),
    ]
    sweep_tube("TopHandle", handle_pts, 0.0022, m["steel"], root, sides=10)

    # Rear service plate, recessed battery door and slide switch.
    lathe("RearSeam", [(.038, .018), (.038, .0196)], m["dark"], root,
          pos=(0, 0, cz), segments=36, axis="Y")
    lathe("RearPlate", [(.037, .0192), (.036, .0203)], m["teal"], root,
          pos=(0, 0, cz), segments=36, axis="Y")
    rounded_box("BatterySeam", (0, .0204, .034), (.046, .0014, .015), m["dark"], root,
                bevel=.0006, segments=2)
    rounded_box("BatteryDoor", (0, .0209, .034), (.0435, .0016, .0125), m["teal"], root,
                bevel=.0007, segments=2)
    for i in range(3):
        rounded_box("DoorGrip", (0, .0218, .031+i*.0026), (.013, .0009, .001),
                    m["teal"], root, bevel=.0003, segments=1)
    rounded_box("AlarmSlot", (0, .0204, .077), (.023, .002, .007), m["dark"], root,
                bevel=.0009, segments=2)
    rounded_box("AlarmSwitch", (-.006, .022, .077), (.009, .005, .006), m["brick"], root,
                bevel=.001, segments=2)
    for side in (-1, 1):
        x = side*.014
        lathe("CrownBase", [(.009, 0), (.009, .002), (.007, .003)], m["dark"], root,
              pos=(x, .020, .057), segments=20, axis="Y")
        knurled_cylinder("Crown", (x, .026, .057), .0073, .008, m["brass"], root,
                         teeth=17, depth=.0009, axis="Y")
        lathe("CrownCap", [(.006, 0), (.005, .0015)], m["brass"], root,
              pos=(x, .0299, .057), segments=18, axis="Y")
        rounded_box("CrownIndex", (x, .0315, .060), (.0014, .0004, .003),
                    m["brick" if side < 0 else "dark"], root, bevel=.0001, segments=1)
        for z in (.045, .068):
            lathe("PlateScrew", [(.0023, 0), (.002, .0012)], m["brass"], root,
                  pos=(side*.028, .020, z), segments=12, axis="Y")
            rounded_box("ScrewSlot", (side*.028, .0212, z), (.003, .0003, .0006),
                        m["dark"], root, bevel=.00008, segments=1, rotation=(0, side*.65, 0))


def build_flashlight(root, m):
    """Aviation anodized aluminum flashlight with knurled grip, cooling fins, reflector, and tail loop."""
    cz = 0.025
    # Main turned aluminum barrel along Y
    barrel_prof = [
        (0.0, -0.070), (0.016, -0.070), (0.018, -0.067), (0.018, -0.056),
        (0.0165, -0.054), (0.0165, 0.018), (0.0185, 0.022), (0.0185, 0.032), (0.0, 0.032),
    ]
    lathe("Barrel", barrel_prof, m["dark"], root, pos=(0.0, 0.0, cz), segments=24, axis="Y")

    # Knurled textured grip sleeve along handle
    knurled_cylinder("KnurledGrip", (0.0, -0.024, cz), 0.0182, 0.052, m["blue"], root,
                     teeth=28, depth=0.0011, axis="Y")
    # Decorative grip groove rings
    for gy in (-0.046, -0.002):
        torus(f"GripRing_{gy}", (0.0, gy, cz), 0.0180, 0.0014, m["steel"], root,
              major_seg=24, minor_seg=8, axis="Y")

    # Octagonal anti-roll collar near head
    lathe("AntiRollCollar", [(0.017, -0.005), (0.022, -0.005), (0.022, 0.005), (0.017, 0.005)],
          m["dark"], root, pos=(0.0, 0.022, cz), segments=8, axis="Y", split_angle=25.0)

    # Anodized aviation-orange flared head with machined cooling fins
    head_prof = [
        (0.018, 0.028), (0.020, 0.030), (0.023, 0.036), (0.025, 0.046),
        (0.025, 0.058), (0.022, 0.058), (0.018, 0.042), (0.008, 0.036), (0.0, 0.036),
    ]
    lathe("FlaredHead", head_prof, m["orange"], root, pos=(0.0, 0.0, cz), segments=26, axis="Y",
          cap_bottom=False, cap_top=False)
    for fy in (0.035, 0.040, 0.045):
        torus(f"CoolFin_{fy}", (0.0, fy, cz), 0.0242, 0.0013, m["dark"], root,
              major_seg=26, minor_seg=8, axis="Y")

    # Crenellated dark bezel crown + parabolic chrome reflector + glowing warm LED emitter
    bezel_prof = [
        (0.022, 0.056), (0.0258, 0.056), (0.0258, 0.066), (0.0235, 0.068),
        (0.0205, 0.068), (0.0205, 0.060),
    ]
    lathe("BezelCrown", bezel_prof, m["dark"], root, pos=(0.0, 0.0, cz), segments=26, axis="Y",
          cap_bottom=False, cap_top=False)
    lathe("ReflectorCone", [(0.004, 0.046), (0.0195, 0.063), (0.0205, 0.063), (0.005, 0.045)],
          m["steel"], root, pos=(0.0, 0.0, cz), segments=24, axis="Y", cap_bottom=False, cap_top=False)
    hemisphere("LEDEmitter", (0.0, 0.047, cz), 0.0055, 0.0045, 0.0055, m["moon_glow"], root,
               segments=14, rings_count=7, upper=True, rotation=(-math.pi / 2.0, 0.0, 0.0))
    lathe("GlassLens", [(0.0, 0.064), (0.0202, 0.064), (0.0202, 0.0655), (0.0, 0.0655)],
          m["crystal_glass"], root, pos=(0.0, 0.0, cz), segments=24, axis="Y")

    # Side thumb power switch + recessed tail button + lanyard loop
    rounded_box("SwitchMount", (0.0, 0.012, cz + 0.018), (0.012, 0.018, 0.005), m["dark"], root, bevel=0.0015, segments=2)
    rounded_box("PowerButton", (0.0, 0.012, cz + 0.021), (0.0085, 0.012, 0.004), m["brick"], root, bevel=0.0015, segments=2)
    lathe("TailButton", [(0.0, 0.0), (0.009, 0.0), (0.009, 0.003), (0.007, 0.004), (0.0, 0.004)],
          m["brick"], root, pos=(0.0, -0.070, cz), segments=16, rotation=(math.pi / 2.0, 0.0, 0.0))
    torus("LanyardRing", (0.0, -0.072, cz - 0.010), 0.006, 0.0015, m["steel"], root,
          major_seg=16, minor_seg=6, axis="X")


def build_headphones(root, m):
    """Foldable studio monitor headphones with padded headband, toroidal cushions, and coiled cable plug."""
    # Smooth arched headband lying flat in XY at z=0.024
    n_arc = 21
    arc = []
    for i in range(n_arc):
        t = i / (n_arc - 1)
        ang = t * math.pi
        arc.append((0.080 * math.cos(ang), 0.082 * math.sin(ang) - 0.018, 0.024))
    sweep_tube("HeadbandOuter", arc, 0.0085, m["leather_dark"], root, sides=12, scale_y=1.6)
    # Soft inner blue stitched cushion pad
    inner_arc = [(x * 0.89, (y + 0.018) * 0.88 - 0.018, z) for x, y, z in arc[4:-4]]
    sweep_tube("HeadbandPad", inner_arc, 0.0065, m["blue"], root, sides=10, scale_y=1.4)

    for side in (-1, 1):
        # Brushed steel slider arm + hinged yoke
        slider_pts = [
            (side * 0.080, -0.018, 0.024),
            (side * 0.080, -0.036, 0.024),
        ]
        sweep_tube(f"Slider_{side}", slider_pts, 0.0042, m["steel"], root, sides=10, scale_y=1.3)
        # Twin fork arms arch clear of the shell and terminate on the trim.
        for zoff in (-0.016, 0.016):
            yoke_pts = [
                (side * 0.080, -0.036, 0.024),
                (side * 0.082, -0.039, 0.024 + zoff * 0.42),
                (side * 0.083, -0.044, 0.024 + zoff * 0.80),
                (side * 0.083, -0.050, 0.024 + zoff),
                (side * 0.080, -0.058, 0.024 + zoff),
            ]
            sweep_tube(f"Yoke_{side}_{zoff}", yoke_pts, 0.0024, m["steel"], root, sides=8)

        cup_pos = (side * 0.060, -0.058, 0.024)
        hemisphere(f"EarCup_{side}", cup_pos, 0.024, 0.032, 0.021, m["blue"], root,
                   segments=24, rings_count=8, upper=True,
                   rotation=(0.0, side * math.pi / 2.0, 0.0))
        # Raised bezel seats on the dome with its face beyond the shell apex.
        lathe(f"CupMesh_{side}", [(0, 0.012), (0.0165, 0.012), (0.0165, 0.0205),
              (0.0145, 0.022), (0, 0.022)], m["dark"], root, pos=cup_pos, segments=24,
              rotation=(0, side * math.pi / 2, 0))
        torus(f"CupTrim_{side}", (side * 0.080, -0.058, 0.024), 0.016, 0.0017, m["steel"], root,
              major_seg=24, minor_seg=8, axis="X")

        # Local coordinates of the channel lettering, read from outside.
        strokes = [[(-4, 6), (-4, -6), (4, -6)]] if side < 0 else [
            [(-4, -6), (-4, 6), (2, 6), (4, 4), (4, 2), (2, 0), (-4, 0)], [(0, 0), (4, -6)]]
        for stroke in strokes:
            pts = [(side * 0.08225, -0.058 + side * u / 1000, 0.024 + v / 1000) for u, v in stroke]
            sweep_tube("Channel", pts, 0.001, m["steel"], root, sides=6)

        # Compressed leatherette wrinkles gather along the inner seam.
        cushion = torus(f"EarCushion_{side}", (side * 0.052, -0.057, 0.024),
                        0.020, 0.0095, m["leather_dark"], root,
                        major_seg=60, minor_seg=10, axis="X", split_angle=65)
        for vertex in cushion.data.vertices:
            p = vertex.co
            a = math.atan2(p.y, p.x)
            gather = math.sin(18 * a + 1.1 * math.sin(5 * a))
            p.z *= 1 + 0.073 * gather
            p.x *= 0.81 + 0.016 * gather
            p.y *= 1.08 + 0.019 * gather
        # Inner acoustic driver fabric disc
        lathe(f"DriverMesh_{side}", [(0.0, -0.002), (0.017, -0.002), (0.017, 0.002), (0.0, 0.002)],
              m["dark"], root, pos=(side * 0.055, -0.057, 0.023), segments=18, axis="X")

    # Thick coiled monitor cable stub + gold-plated 3.5mm jack plug curled neatly beside left cup
    cable_pts = [
        (-0.062, -0.078, 0.016),
        (-0.054, -0.092, 0.009),
        (-0.034, -0.095, 0.006),
        (-0.016, -0.086, 0.006),
        (-0.004, -0.090, 0.006),
    ]
    sweep_tube("MonitorCable", cable_pts, 0.0028, m["dark"], root, sides=8)
    lathe("JackBarrel", [(0.0, 0.0), (0.0042, 0.0), (0.0042, 0.014), (0.0032, 0.016), (0.0, 0.016)],
          m["dark"], root, pos=(-0.004, -0.090, 0.006), segments=12, axis="X")
    lathe("JackTip", [(0.0, 0.0), (0.0018, 0.0), (0.0018, 0.012), (0.0008, 0.014), (0.0, 0.014)],
          m["brass"], root, pos=(0.012, -0.090, 0.006), segments=10, axis="X")


def build_compass(root, m):
    """Ornate brass pocket compass with milled bezel, compass rose, magnetized needle, and pocket chain."""
    # Stepped milled brass casing
    case_prof = [
        (0.0, 0.0), (0.031, 0.0), (0.034, 0.002), (0.035, 0.005),
        (0.035, 0.012), (0.0335, 0.015), (0.0295, 0.015), (0.029, 0.012), (0.0, 0.012),
    ]
    lathe("BrassCase", case_prof, m["brass"], root, segments=32)
    knurled_cylinder("MilledEdge", (0.0, 0.0, 0.0085), 0.0355, 0.006, m["brass"], root, teeth=36, depth=0.0008)
    torus("TopBezel", (0.0, 0.0, 0.015), 0.031, 0.0022, m["brass"], root, major_seg=32, minor_seg=8)

    # Recessed cream compass rose dial
    lathe("DialPlate", [(0.0, 0.0), (0.029, 0.0), (0.029, 0.002), (0.0, 0.002)],
          m["cream"], root, pos=(0.0, 0.0, 0.012), segments=28)

    # 8-point compass rose star embossed on dial
    star_pts = []
    for i in range(16):
        ang = i * math.tau / 16.0
        r = 0.018 if i % 2 == 0 else 0.0055
        star_pts.append((r * math.sin(ang), r * math.cos(ang)))
    extrude_poly("CompassRose", star_pts, 0.0138, 0.0008, m["warm"], root)

    # 12 radial ticks (North in brick red, others dark)
    for i in range(12):
        ang = i * math.tau / 12.0
        major = (i % 3 == 0)
        mat_tick = m["brick"] if i == 0 else m["dark"]
        rounded_box(f"Tick_{i}", (0.0245 * math.sin(ang), 0.0245 * math.cos(ang), 0.0144),
                    (0.0022 if major else 0.0012, 0.0055 if major else 0.0032, 0.0008),
                    mat_tick, root, bevel=0.0002, segments=1, rotation=(0.0, 0.0, -ang))

    # Beveled diamond two-tone red/blue magnetized needle + brass pivot
    extrude_poly("NorthNeedle", [(-0.0038, 0.0), (0.0, 0.022), (0.0038, 0.0)],
                 0.0150, 0.0014, m["brick"], root, bevel=0.0003, bevel_segs=1, rotation=(0.0, 0.0, -0.52))
    extrude_poly("SouthNeedle", [(0.0038, 0.0), (0.0, -0.022), (-0.0038, 0.0)],
                 0.0150, 0.0014, m["blue"], root, bevel=0.0003, bevel_segs=1, rotation=(0.0, 0.0, -0.52))
    lathe("CenterPin", [(0.0, 0.0), (0.0032, 0.0), (0.0026, 0.0035), (0.0, 0.004)],
          m["brass"], root, pos=(0.0, 0.0, 0.015), segments=14)

    # Knurled stem crown & bail ring at -Y
    lathe("Stem", [(0.0, 0.0), (0.004, 0.0), (0.004, 0.007), (0.0, 0.007)],
          m["brass"], root, pos=(0.0, -0.035, 0.009), segments=14, rotation=(math.pi / 2.0, 0.0, 0.0))
    knurled_cylinder("Crown", (0.0, -0.043, 0.009), 0.0062, 0.0045, m["brass"], root,
                     teeth=16, depth=0.0006, rotation=(math.pi / 2.0, 0.0, 0.0))
    torus("BailRing", (0.0, -0.047, 0.009), 0.0085, 0.0018, m["brass"], root, major_seg=20, minor_seg=8)

    # Miniature interlocking draped brass pocket chain resting beside the compass (matches lore!)
    chain_pts = [
        (0.008, -0.048), (0.014, -0.047), (0.020, -0.045), (0.026, -0.042),
        (0.031, -0.037), (0.036, -0.032), (0.039, -0.026), (0.041, -0.019), (0.041, -0.012),
    ]
    for idx in range(len(chain_pts) - 1):
        p0, p1 = chain_pts[idx], chain_pts[idx + 1]
        mid = ((p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5, 0.0032)
        ang = math.atan2(p1[1] - p0[1], p1[0] - p0[0])
        torus(f"ChainLink_{idx}", mid, 0.0044, 0.0011, m["brass"], root,
              major_seg=12, minor_seg=6, rotation=(0.65 if idx % 2 else 0.12, 0.0, ang))


def build_sunglasses(root, m):
    """Polarized teardrop aviator sunglasses with polished gold wire frames and double bridge."""
    for side in (-1, 1):
        cx = side * 0.034
        lens_pts = aviator_lens_2d(w=0.056, h=0.042, side=side, count=40)
        # Beveled polarized teardrop lens
        extrude_poly(f"Lens_{side}", lens_pts, 0.011, 0.0026, m["glass_reflect"], root,
                     pos=(cx, 0.0, 0.0), rotation=(-0.08, 0.0, 0.0), bevel=0.0006, bevel_segs=1)
        # Thin polished gold wire rim around teardrop perimeter
        rim_pts = [(cx + x, y + 0.001, 0.0123 - y * 0.08) for x, y in lens_pts]
        sweep_tube(f"GoldRim_{side}", rim_pts, 0.0018, m["gold_metal"], root, sides=8, closed=True)

        # Oval pads on curved wire feet, canted to hug the nose.
        pad = [(0.0027 * math.cos(i * math.tau / 16), 0.0055 * math.sin(i * math.tau / 16))
               for i in range(16)]
        extrude_poly(f"NosePad_{side}", pad, -0.0014, 0.0028, m["cream"], root,
                     pos=(side * 0.0066, 0.001, 0.006), rotation=(0, side * 0.68, -side * 0.18),
                     bevel=0.0009, bevel_segs=2)
        foot = [(side * 0.007, 0.005, 0.012), (side * 0.005, 0.005, 0.010),
                (side * 0.005, 0.003, 0.008), (side * 0.007, 0.001, 0.006)]
        sweep_tube("PadArm", foot, 0.00085, m["gold_metal"], root, sides=8)

        # Offset the two folded temples so the tips pass each other.
        dy = side * 0.0026
        arm_pts = [
            (side * 0.061, 0.008, 0.012),
            (side * 0.064, 0.010, 0.010),
            (side * 0.0645, 0.013, 0.008),
            (side * 0.062, 0.016 + dy * 0.5, 0.0065),
            (side * 0.057, 0.018 + dy, 0.0055),
            (side * 0.048, 0.019 + dy, 0.005),
            (side * 0.005, 0.019 + dy, 0.0045),
        ]
        sweep_tube(f"TempleArm_{side}", arm_pts, 0.0015, m["gold_metal"], root, sides=10)
        tip_pts = [(side * (0.006 - 0.034 * t), 0.019 + dy - 0.005 * t**3, 0.0045 - 0.001 * t)
                   for t in (k / 8 for k in range(9))]
        sweep_tube(f"EarTip_{side}", tip_pts, [0.002, 0.0023, 0.0024, 0.0024, 0.0024,
                   0.0023, 0.0021, 0.0018, 0.0011], m["leather_dark"], root, sides=10)
        rounded_box(f"Hinge_{side}", (side * 0.061, 0.008, 0.012), (0.005, 0.0045, 0.003),
                    m["gold_metal"], root, bevel=0.0007, segments=2)

    # Classic aviator double nose bridge (brow bar + lower bridge)
    sweep_tube("BrowBar", [(-0.018, 0.015, 0.012), (0.0, 0.017, 0.0135), (0.018, 0.015, 0.012)],
               0.0016, m["gold_metal"], root, sides=8)
    sweep_tube("NoseBridge", [(-0.008, 0.005, 0.012), (0.0, 0.008, 0.014), (0.008, 0.005, 0.012)],
               0.0015, m["gold_metal"], root, sides=8)


def build_wristwatch(root, m):
    """Swiss chronograph wristwatch with subdials, pushers, curved lugs, and stitched leather strap."""
    # Sculpted brushed-brass watch case + stepped dark tachymeter bezel
    case_prof = [
        (0.0, 0.001), (0.020, 0.001), (0.0235, 0.004), (0.024, 0.011),
        (0.0225, 0.014), (0.0195, 0.014), (0.019, 0.012), (0.0, 0.012),
    ]
    lathe("WatchCase", case_prof, m["brass"], root, segments=32)
    torus("TachymeterBezel", (0.0, 0.0, 0.0142), 0.0212, 0.0022, m["dark"], root, major_seg=32, minor_seg=8)
    lathe("DialFace", [(0.0, 0.0), (0.0192, 0.0), (0.0192, 0.0018), (0.0, 0.0018)],
          m["cream"], root, pos=(0.0, 0.0, 0.0122), segments=28)

    # 3 miniature recessed chronograph subdials (at 3, 6, 9 o'clock)
    for sx, sy in ((-0.0085, 0.0), (0.0085, 0.0), (0.0, -0.0085)):
        torus(f"Subdial_{sx}_{sy}", (sx, sy, 0.0141), 0.0042, 0.0005, m["dark"], root, major_seg=14, minor_seg=6)
        rounded_box(f"SubHand_{sx}_{sy}", (sx, sy + 0.0012, 0.0143), (0.0007, 0.0032, 0.0005),
                    m["brick"], root, bevel=0.0001, segments=1)

    # 12 dial indices
    for i in range(12):
        ang = i * math.tau / 12.0
        major = (i % 3 == 0)
        rounded_box(f"Index_{i}", (0.0165 * math.sin(ang), 0.0165 * math.cos(ang), 0.0144),
                    (0.0014 if major else 0.0008, 0.0032 if major else 0.0020, 0.0006),
                    m["dark"], root, bevel=0.0001, segments=1, rotation=(0.0, 0.0, -ang))

    # Hour, minute, and slender sweeping red second hand
    rounded_box("HourHand", (-0.0042, 0.0028, 0.0148), (0.0018, 0.010, 0.0008), m["dark"], root,
                bevel=0.0002, segments=1, rotation=(0.0, 0.0, 0.98))
    rounded_box("MinuteHand", (0.0045, 0.0062, 0.0153), (0.0014, 0.015, 0.0007), m["dark"], root,
                bevel=0.0002, segments=1, rotation=(0.0, 0.0, -0.62))
    rounded_box("SecondHand", (0.001, -0.005, 0.0158), (0.0007, 0.016, 0.0005), m["brick"], root,
                bevel=0.0001, segments=1, rotation=(0.0, 0.0, 0.25))
    lathe("PinCap", [(0.0, 0.0), (0.0018, 0.0), (0.0015, 0.0024), (0.0, 0.0026)],
          m["brass"], root, pos=(0.0, 0.0, 0.0142), segments=12)

    # Fluted crown + 2 chronograph pushers on +X side
    knurled_cylinder("Crown", (0.0255, 0.0, 0.0085), 0.0038, 0.0045, m["brass"], root,
                     teeth=14, depth=0.0005, axis="X")
    for py in (-0.011, 0.011):
        lathe(f"Pusher_{py}", [(0.0, 0.0), (0.0022, 0.0), (0.0022, 0.004), (0.0028, 0.004), (0.0028, 0.0055), (0.0, 0.0055)],
              m["brass"], root, pos=(0.0215, py, 0.0085), segments=12,
              rotation=(0.0, math.pi / 2.0, math.atan2(py, 0.0215)))

    # 4 sculpted curved lugs
    for sx in (-1, 1):
        for sy in (-1, 1):
            rounded_box(f"Lug_{sx}_{sy}", (sx * 0.0135, sy * 0.024, 0.0065), (0.0045, 0.011, 0.006),
                        m["brass"], root, bevel=0.0012, segments=2, rotation=(sy * 0.18, 0.0, 0.0))

    # Tapered supple caramel leather straps with slight organic arch, keeper loop, holes & steel pin buckle
    def make_strap(name, sign, length, tip_taper=False):
        ys = [sign * (0.022 + t * length) for t in (0.0, 0.25, 0.55, 0.82, 1.0)]
        secs = []
        for idx, y in enumerate(ys):
            w = 0.0115 * (1.0 - 0.16 * (idx / 4.0))
            if tip_taper and idx == 4:
                w *= 0.45
            z_bot = 0.001 + 0.0025 * math.sin((idx / 4.0) * math.pi)
            h = 0.0042 if idx < 4 else 0.0032
            secs.append([
                (-w, y, z_bot), (w, y, z_bot),
                (w * 0.94, y, z_bot + h), (-w * 0.94, y, z_bot + h),
            ])
        loft(name, secs, m["leather"], root, smooth=True, split_angle=40.0)

    make_strap("UpperStrap", 1.0, 0.066, tip_taper=False)
    make_strap("LowerStrap", -1.0, 0.072, tip_taper=True)
    # Keeper loop on upper strap
    rounded_box("StrapKeeper", (0.0, 0.044, 0.0052), (0.024, 0.007, 0.0072), m["walnut"], root, bevel=0.0012, segments=2)
    # Punched buckle holes along lower strap
    for hy in (-0.045, -0.056, -0.067, -0.078):
        lathe(f"Hole_{hy}", [(0.0, 0.0), (0.0016, 0.0), (0.0016, 0.0012), (0.0, 0.0012)],
              m["dark"], root, pos=(0.0, hy, 0.0062), segments=10)
    # Steel pin buckle frame + tongue at end of upper strap
    buckle_pts = [
        (-0.012, 0.084, 0.004), (-0.012, 0.098, 0.004),
        (0.012, 0.098, 0.004), (0.012, 0.084, 0.004),
    ]
    sweep_tube("BuckleFrame", buckle_pts, 0.0020, m["steel"], root, sides=8, closed=True)
    sweep_tube("BuckleTongue", [(0.0, 0.084, 0.005), (0.0, 0.098, 0.0055)], 0.0012, m["steel"], root, sides=6)
