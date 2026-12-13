"""Generate workbench tool cup and retro magnifying glass clutter in Blender."""

import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from find_mesh import hemisphere, knurled_cylinder, lathe, rounded_box, torus
from modeling import build_asset, cylinder, empty, material


def _orient_from_segment(parent, name, start, end):
    """Create an Empty at start whose local +Z axis points strictly toward end."""
    delta = Vector(end) - Vector(start)
    length = delta.length
    holder = empty(name, start, parent)
    holder.rotation_mode = "QUATERNION"
    holder.rotation_quaternion = delta.normalized().to_track_quat("Z", "Y")
    return holder, length


def _build_pencil(parent, name, start, end, length, body_mat, wood_mat, brass_mat, eraser_mat, lead_mat, *, point_up=True):
    """Build a detailed hexagonal pencil with crimped brass ferrule, eraser, and sharpened tip."""
    holder, _ = _orient_from_segment(parent, name, start, end)
    r_shaft = 0.0041

    if point_up:
        # Eraser at bottom (0), sharpened graphite tip at top (length)
        eraser_z0 = 0.0
        ferrule_z0 = 0.009
        body_z0, body_z1 = 0.021, length - 0.024
        cone_z0, cone_z1 = length - 0.024, length - 0.008
        lead_z0, lead_z1 = length - 0.008, length
        eraser_prof = [
            (0.0033, eraser_z0),
            (0.0038, eraser_z0 + 0.003),
            (0.0039, ferrule_z0 + 0.001),
        ]
        ferrule_prof = [
            (0.0042, ferrule_z0),
            (0.0045, ferrule_z0 + 0.002),
            (0.0042, ferrule_z0 + 0.004),
            (0.0045, ferrule_z0 + 0.006),
            (0.0042, ferrule_z0 + 0.008),
            (0.0045, ferrule_z0 + 0.010),
            (0.0042, ferrule_z0 + 0.012),
        ]
        cone_r0, cone_r1 = r_shaft * 0.96, 0.0014
        lead_r0, lead_r1 = 0.0014, 0.00025
    else:
        # Graphite tip at bottom (0), crimped ferrule & pink eraser sticking up
        lead_z0, lead_z1 = 0.0, 0.007
        cone_z0, cone_z1 = 0.007, 0.023
        body_z0, body_z1 = 0.023, length - 0.021
        ferrule_z0 = length - 0.021
        eraser_z0 = length - 0.009
        eraser_prof = [
            (0.0039, eraser_z0 - 0.001),
            (0.0038, length - 0.003),
            (0.0032, length - 0.0008),
            (0.0016, length),
        ]
        ferrule_prof = [
            (0.0042, ferrule_z0),
            (0.0045, ferrule_z0 + 0.002),
            (0.0042, ferrule_z0 + 0.004),
            (0.0045, ferrule_z0 + 0.006),
            (0.0042, ferrule_z0 + 0.008),
            (0.0045, ferrule_z0 + 0.010),
            (0.0042, ferrule_z0 + 0.012),
        ]
        cone_r0, cone_r1 = 0.0014, r_shaft * 0.96
        lead_r0, lead_r1 = 0.00025, 0.0014

    body_len = body_z1 - body_z0
    cone_len = cone_z1 - cone_z0
    lead_len = lead_z1 - lead_z0

    cylinder(f"{name}_HexBarrel", (0.0, 0.0, 0.5 * (body_z0 + body_z1)), r_shaft, body_len, body_mat, holder, sides=6)
    cylinder(f"{name}_WoodCone", (0.0, 0.0, 0.5 * (cone_z0 + cone_z1)), cone_r0, cone_len, wood_mat, holder, sides=14, upper=cone_r1)
    cylinder(f"{name}_GraphiteTip", (0.0, 0.0, 0.5 * (lead_z0 + lead_z1)), lead_r0, lead_len, lead_mat, holder, sides=12, upper=lead_r1)
    lathe(f"{name}_Ferrule", ferrule_prof, brass_mat, holder, segments=16, split_angle=32.0)
    lathe(f"{name}_Eraser", eraser_prof, eraser_mat, holder, segments=16, split_angle=40.0)


def _build_screwdriver(parent, name, start, end, length, handle_mat, collar_mat, shaft_mat, tip_mat, *, handle_r=0.0082, handle_len=0.056):
    """Build a vintage fluted-handle inspection screwdriver with chrome shaft and blade tip."""
    holder, _ = _orient_from_segment(parent, name, start, end)
    shaft_r = 0.0023
    collar_z0 = length - handle_len - 0.009
    handle_z0 = length - handle_len

    # Flattened chisel blade tip at bottom
    rounded_box(
        f"{name}_Blade",
        (0.0, 0.0, 0.0065),
        (0.0052, 0.0015, 0.013),
        tip_mat,
        holder,
        bevel=0.0004,
        segments=2,
    )
    # Polished chrome cylindrical shaft
    shaft_len = collar_z0 - 0.009
    cylinder(
        f"{name}_Shaft",
        (0.0, 0.0, 0.009 + 0.5 * shaft_len),
        shaft_r,
        shaft_len,
        shaft_mat,
        holder,
        sides=14,
    )
    # Bolster ferrule collar connecting shaft to handle
    collar_prof = [
        (shaft_r + 0.0012, collar_z0),
        (handle_r * 0.72, collar_z0 + 0.003),
        (handle_r * 0.78, collar_z0 + 0.007),
        (handle_r * 0.68, handle_z0 + 0.001),
    ]
    lathe(f"{name}_Collar", collar_prof, collar_mat, holder, segments=18, split_angle=32.0)

    # Ergonomic waisted handle body with dome pommel
    h_prof = [
        (handle_r * 0.68, handle_z0),
        (handle_r * 0.94, handle_z0 + handle_len * 0.14),
        (handle_r * 0.86, handle_z0 + handle_len * 0.34),
        (handle_r * 0.76, handle_z0 + handle_len * 0.50),
        (handle_r * 0.96, handle_z0 + handle_len * 0.72),
        (handle_r * 1.00, handle_z0 + handle_len * 0.86),
        (handle_r * 0.82, length - 0.0035),
        (handle_r * 0.45, length - 0.0008),
        (0.0008, length),
    ]
    lathe(f"{name}_HandleCore", h_prof, handle_mat, holder, segments=20, split_angle=42.0)

    # Six fluted grip ribs wrapping the handle silhouette
    rib_len = handle_len * 0.74
    rib_zc = handle_z0 + handle_len * 0.52
    for idx in range(6):
        ang = idx * math.tau / 6.0
        rr = handle_r * 0.86
        rib = rounded_box(
            f"{name}_Flute{idx}",
            (rr * math.cos(ang), rr * math.sin(ang), rib_zc),
            (0.0024, 0.0024, rib_len),
            handle_mat,
            holder,
            bevel=0.0007,
            segments=2,
        )
        rib.rotation_euler.z = ang


def _build_tool_cup(root, cx, cy, brass, brass_aged, interior, yellow, blue, wood_raw, eraser, graphite, red, teal, chrome, dark_steel):
    """Build a genuinely hollow lathe-turned brass cup populated with non-overlapping tools."""
    cup_root = empty("ToolCupGroup", (cx, cy, 0.0), root)

    # Lathe profile winding: outer bottom -> outer wall UP -> rolled top lip -> inner wall DOWN -> inner cavity bottom
    cup_profile = [
        (0.0330, 0.0020),
        (0.0368, 0.0020),
        (0.0376, 0.0060),
        (0.0358, 0.0085),
        (0.0358, 0.0110),
        (0.0394, 0.0700),
        (0.0384, 0.0715),  # Lower machined decorative groove
        (0.0384, 0.0740),
        (0.0396, 0.0755),
        (0.0402, 0.0820),
        (0.0390, 0.0835),  # Upper machined decorative groove
        (0.0390, 0.0860),
        (0.0404, 0.0875),
        (0.0410, 0.0955),
        (0.0428, 0.0975),  # Rolled top rim lip
        (0.0424, 0.1002),
        (0.0382, 0.1004),
        (0.0365, 0.0972),  # Inner mouth bevel
        (0.0315, 0.0130),  # Tapered inner wall down into cavity
        (0.0285, 0.0105),
        (0.0010, 0.0105),  # Inner cup floor center
    ]
    lathe("CupBody", cup_profile, brass, cup_root, segments=32, split_angle=35.0, cap_bottom=True, cap_top=True)

    # Non-slip rubber foot pad & deep felt floor liner inside the hollow cup
    cylinder("CupFootPad", (0.0, 0.0, 0.0012), 0.0345, 0.0024, interior, cup_root, sides=28)
    cylinder("CupInnerFelt", (0.0, 0.0, 0.0118), 0.0308, 0.0030, interior, cup_root, sides=28)

    # Twisting hyperboloid bundle keeps every tool separated cleanly from neighbors and cup rim
    # Base points sit on felt pad (z = 0.015), upper lean targets stay inside r <= 0.028 at z = 0.096 (< 0.0365 inner mouth)
    _build_pencil(
        cup_root,
        "YellowPencil",
        start=(0.015, 0.006, 0.015),
        end=(-0.015, 0.021, 0.096),
        length=0.164,
        body_mat=yellow,
        wood_mat=wood_raw,
        brass_mat=brass,
        eraser_mat=eraser,
        lead_mat=graphite,
        point_up=True,
    )
    _build_pencil(
        cup_root,
        "BluePencil",
        start=(-0.007, 0.014, 0.015),
        end=(-0.020, -0.017, 0.096),
        length=0.152,
        body_mat=blue,
        wood_mat=wood_raw,
        brass_mat=brass,
        eraser_mat=eraser,
        lead_mat=graphite,
        point_up=False,
    )
    _build_screwdriver(
        cup_root,
        "RedScrewdriver",
        start=(-0.015, -0.007, 0.014),
        end=(0.017, -0.020, 0.096),
        length=0.168,
        handle_mat=red,
        collar_mat=brass_aged,
        shaft_mat=chrome,
        tip_mat=dark_steel,
        handle_r=0.0086,
        handle_len=0.056,
    )
    _build_screwdriver(
        cup_root,
        "TealScrewdriver",
        start=(0.007, -0.015, 0.014),
        end=(0.021, 0.017, 0.096),
        length=0.148,
        handle_mat=teal,
        collar_mat=brass_aged,
        shaft_mat=chrome,
        tip_mat=dark_steel,
        handle_r=0.0072,
        handle_len=0.048,
    )


def _build_magnifying_glass(root, mx, my, yaw_deg, gunmetal, brass, brass_aged, glass, wood):
    """Build a connected retro brass-trimmed magnifying glass resting flat inside the tabletop footprint."""
    mag_root = empty("MagnifierGroup", (mx, my, 0.0), root)
    mag_root.rotation_euler.z = math.radians(yaw_deg)

    # Cast-gunmetal hollow stepped bezel (outer dia ~8.9 cm, inner aperture ~7.3 cm, height 1.6 cm)
    bezel_profile = [
        (0.0365, 0.0012),
        (0.0422, 0.0000),
        (0.0442, 0.0020),
        (0.0446, 0.0052),
        (0.0434, 0.0064),  # Center decorative waist groove
        (0.0434, 0.0096),
        (0.0446, 0.0108),
        (0.0442, 0.0140),
        (0.0422, 0.0160),
        (0.0365, 0.0148),
        (0.0360, 0.0108),  # Inner retaining ledge clamping glass rim
        (0.0352, 0.0096),
        (0.0352, 0.0064),
        (0.0360, 0.0052),
        (0.0365, 0.0012),
    ]
    lathe("MagBezel", bezel_profile, gunmetal, mag_root, pos=(0.0, 0.0, 0.0), segments=36, split_angle=35.0, cap_bottom=False, cap_top=False)

    # Turned brass top & bottom accent bezel trim rings
    torus("MagRimTop", (0.0, 0.0, 0.0150), 0.0394, 0.0016, brass, mag_root, major_seg=36, minor_seg=10)
    torus("MagRimBottom", (0.0, 0.0, 0.0010), 0.0394, 0.0016, brass, mag_root, major_seg=36, minor_seg=10)

    # Convex translucent biconvex optical lens seated cleanly inside the bezel groove (alpha=0.25)
    lens_profile = [
        (0.0002, 0.0038),
        (0.0160, 0.0044),
        (0.0280, 0.0056),
        (0.0362, 0.0066),
        (0.0365, 0.0080),
        (0.0362, 0.0094),
        (0.0280, 0.0104),
        (0.0160, 0.0116),
        (0.0002, 0.0122),
    ]
    lathe("MagLens", lens_profile, glass, mag_root, pos=(0.0, 0.0, 0.0), segments=36, split_angle=45.0, cap_bottom=True, cap_top=True)

    # Tangential lug block welding bezel rim cleanly to handle collar along local +Y
    rounded_box("MagLug", (0.0, 0.0445, 0.0080), (0.0170, 0.0120, 0.0135), brass_aged, mag_root, bevel=0.0018, segments=2)

    # Turned brass ferrule + ergonomic walnut wooden handle + brass end pommel aligned along local +Y
    # Cant +1.2 deg upward so the fuller 9.2 mm handle palm swell clears y=0 tabletop cleanly while bezel & pommel touch z=0
    handle_axis = empty("MagHandleAxis", (0.0, 0.0, 0.0080), mag_root)
    handle_axis.rotation_euler = (-math.pi / 2.0 + math.radians(1.2), 0.0, 0.0)

    ferrule_profile = [
        (0.0068, 0.0410),
        (0.0098, 0.0445),
        (0.0102, 0.0480),
        (0.0082, 0.0500),
        (0.0072, 0.0585),
        (0.0096, 0.0600),
        (0.0096, 0.0630),
        (0.0074, 0.0642),
    ]
    lathe("MagFerrule", ferrule_profile, brass, handle_axis, segments=24, split_angle=35.0)

    handle_profile = [
        (0.0072, 0.0628),
        (0.0084, 0.0690),
        (0.0080, 0.0820),
        (0.0092, 0.1060),
        (0.0096, 0.1240),
        (0.0088, 0.1365),
        (0.0072, 0.1380),
    ]
    lathe("MagHandle", handle_profile, wood, handle_axis, segments=24, split_angle=40.0)

    pommel_profile = [
        (0.0074, 0.1370),
        (0.0086, 0.1385),
        (0.0082, 0.1420),
        (0.0056, 0.1450),
        (0.0005, 0.1462),
    ]
    lathe("MagPommel", pommel_profile, brass, handle_axis, segments=24, split_angle=36.0)


def build_workbench_clutter(root):
    brass = material("CupBrass", "B58A42", 0.36, 0.68)
    brass_aged = material("CupBrassAged", "78592C", 0.48, 0.56)
    interior = material("CupInterior", "171614", 0.92, 0.04)
    gunmetal = material("MagnifierBezel", "2F3331", 0.40, 0.72)
    chrome = material("ChromeShaft", "C2C6C0", 0.22, 0.88)
    dark_steel = material("BladeSteel", "303331", 0.44, 0.72)
    glass = material("MagnifierLens", "D4EDF2", 0.05, 0.02, alpha=0.25, coat=1.0)
    wood = material("HandleWood", "6F462A", 0.60, 0.02)
    wood_raw = material("PencilWood", "C99B6B", 0.78)
    eraser = material("PencilEraser", "D66B70", 0.84)
    graphite = material("PencilGraphite", "242628", 0.36, 0.22)
    red = material("DriverRed", "BD3D2E", 0.38)
    yellow = material("PencilYellow", "E3AB34", 0.58)
    blue = material("PencilBlue", "3E6F8D", 0.56)
    teal = material("DriverTeal", "417E86", 0.40)

    # Tool cup on green cutting mat (world Z ~ 0.685, comfortably clear of mat edge at Z=0.73)
    _build_tool_cup(
        root,
        cx=0.095,
        cy=-0.022,
        brass=brass,
        brass_aged=brass_aged,
        interior=interior,
        yellow=yellow,
        blue=blue,
        wood_raw=wood_raw,
        eraser=eraser,
        graphite=graphite,
        red=red,
        teal=teal,
        chrome=chrome,
        dark_steel=dark_steel,
    )

    # Retro magnifying glass centered cleanly on wooden desk margin (world Z ~ 0.815, handle angled safely along open wood)
    _build_magnifying_glass(
        root,
        mx=-0.035,
        my=-0.042,
        yaw_deg=14.0,
        gunmetal=gunmetal,
        brass=brass,
        brass_aged=brass_aged,
        glass=glass,
        wood=wood,
    )


build_asset(source, build_workbench_clutter)
