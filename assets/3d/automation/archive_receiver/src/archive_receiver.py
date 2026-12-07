"""Build the modular pitched-roof Archive Receiver, straight MainBranch, and Overhead Return Gantry."""

import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "_source"))

from equipment_models import (
    a_frame_leg,
    bolts,
    box,
    caged_beacon,
    drum,
    gauge_dial,
    hazard_strip,
    join_scene_meshes,
    label,
    materials,
    pivot,
    rod,
)

# Coordinate mapping (ArchiveLiftSystem at world (-2.50, 0, -4.75), rotated 180 deg Y):
#   Blender bx = -2.50 - world_x
#   Blender by = world_z + 4.75
#   Blender bz = world_y
# Key landmarks:
#   ArchiveReceiver Core: (0.0, 0.0, 0.0)       -> world (-2.50, 0, -4.75)
#   MainBranch:           bx=0, by in [0.96, 2.35] -> world X=-2.50, Z in [-3.79, -2.40]
#   LiftTower Base:       (-5.15, 1.33, 0)      -> world (+2.65, 0, -3.42)
#   Overhead Bridge:      bz=3.35, by=1.33, bx in [-5.15, 0.0] -> world Y=3.35, Z=-3.42
#   Drop Chute:           (0.0, 0.30, 1.82..3.35) -> world (-2.50, 1.82..3.35, -4.45)

ROLLER_TOP = 0.770
BRIDGE_Z = 3.350
LIFT_X = -5.15
LIFT_Y = 1.33
DROP_Y = 0.30


def _straight_roller_section(prefix, x_center, y0, y1, z_top=ROLLER_TOP, with_legs=True, leg_y_fracs=(0.5,)):
    length = abs(y1 - y0)
    y_mid = 0.5 * (y0 + y1)
    for sx in (-1, 1):
        x = x_center + sx * 0.475
        box(f"{prefix}Channel", (x, y_mid, z_top - 0.10), (0.072, length, 0.17), "enamel", 0.005)
        box(f"{prefix}Flange", (x, y_mid, z_top - 0.185), (0.090, length - 0.02, 0.024), "cast_iron", 0.003)
        box(f"{prefix}Skirt", (x, y_mid, z_top + 0.024), (0.046, length, 0.076), "steel", 0.004)
        box(f"{prefix}Cap", (x, y_mid, z_top + 0.070), (0.056, length, 0.022), "ochre", 0.005, segments=2)
    box(f"{prefix}Pan", (x_center, y_mid, z_top - 0.09), (0.88, length - 0.02, 0.048), "steel", 0.004)
    count = max(2, int(round(length / 0.108)))
    for i in range(count):
        y = y0 + (i + 0.5) * (length / count)
        drum(f"{prefix}Roller", (x_center, y, z_top - 0.028), 0.028, 0.84, "steel", "X", 16, 0.002)
    if with_legs:
        for f in leg_y_fracs:
            ly = y0 + (y1 - y0) * f
            for sx in (-1, 1):
                a_frame_leg((x_center + sx * 0.475, ly), z_top - 0.185, -sx, 0.064, 0.16, "enamel")
            box(f"{prefix}CrossTie", (x_center, ly, 0.22), (0.90, 0.052, 0.052), "cast_iron", 0.003)
            box(f"{prefix}BedCross", (x_center, ly, z_top - 0.14), (0.90, 0.064, 0.068), "cast_iron", 0.003)


def create_receiver_core():
    # Authentic pitched-roof 1980s Airport Automated Baggage Shaft Housing
    for sx in (-1, 1):
        x = sx * 0.69
        box("ShaftSill", (x, 0.06, 0.075), (0.30, 2.24, 0.15), "cast_iron", 0.006)
        if sx == 1:
            box("SideWall", (x, -0.04, 0.90), (0.17, 2.04, 1.66), "enamel", 0.008)
            # Bolted hinged inspection hatch + lever handle + louver vents (West wall side)
            box("AccessPanel", (x + sx * 0.095, -0.22, 0.92), (0.026, 1.06, 0.92), "ochre", 0.005)
            box("AccessFrame", (x + sx * 0.090, -0.22, 0.92), (0.020, 1.12, 0.98), "cast_iron", 0.004)
            box("PanelLatch", (x + sx * 0.120, 0.10, 0.93), (0.036, 0.16, 0.032), "brass", 0.003)
            for z_v in (0.58, 0.66, 0.74, 0.82, 0.90):
                box("VentLouver", (x + sx * 0.115, -0.54, z_v), (0.024, 0.24, 0.020), "cast_iron", 0.002)
        else:
            # East aisle-facing wall (sx = -1) with open East Side Intake Portal at by in [-0.18, +0.78], bz in [0.77, 1.42]
            box("SideWallLower", (x, -0.04, 0.42), (0.17, 2.04, 0.70), "enamel", 0.006)
            box("SideWallUpper", (x, -0.04, 1.575), (0.17, 2.04, 0.31), "enamel", 0.006)
            box("SideWallRearPier", (x, -0.62, 1.095), (0.17, 0.88, 0.65), "enamel", 0.006)
            box("SideWallFrontPier", (x, 0.88, 1.095), (0.17, 0.20, 0.65), "enamel", 0.006)
            # Portal surround frame, rubber curtain flaps, and side-entry slide pan
            box("SidePortalHeader", (x - 0.06, DROP_Y, 1.46), (0.10, 1.08, 0.12), "ochre", 0.005)
            for py in (-0.21, 0.81):
                box("SidePortalPost", (x - 0.06, py, 1.095), (0.09, 0.08, 0.66), "ochre", 0.004)
            for i in range(6):
                fy = -0.10 + i * 0.16
                box("SideIntakeFlap", (x - 0.05, fy, 1.24), (0.018, 0.145, 0.34), "rubber", 0.002)
            box("SideEntryPan", (x + 0.06, DROP_Y, ROLLER_TOP - 0.055), (0.28, 0.90, 0.048), "steel", 0.004)
        # Corner structural angle-iron exo-posts
        for y_p in (-1.04, 0.94):
            box("ExoPost", (x + sx * 0.06, y_p, 0.92), (0.075, 0.075, 1.72), "cast_iron", 0.004)
        hazard_strip("SideBaseHazard", (x + sx * 0.10, -0.04, 0.22), 1.68, 0.055, 0.012, "Y", 10)
        box("FacePost", (x, 0.94, 0.94), (0.16, 0.11, 1.68), "ochre", 0.005)

    box("RearWall", (0, -1.07, 0.94), (1.44, 0.12, 1.68), "enamel", 0.006)
    # Pitched industrial roof bonnet (matches hangar aesthetic!)
    box("BonnetBase", (0, -0.06, 1.74), (1.56, 2.14, 0.10), "cast_iron", 0.006)
    box("BonnetSlopeL", (-0.38, -0.06, 1.82), (0.80, 2.10, 0.06), "enamel", 0.005, (0, -0.14, 0))
    box("BonnetSlopeR", (0.38, -0.06, 1.82), (0.80, 2.10, 0.06), "enamel", 0.005, (0, 0.14, 0))
    box("BonnetRidge", (0, -0.06, 1.875), (0.18, 2.12, 0.045), "ochre", 0.005)

    # Flanged Top Intake Collar at (0, DROP_Y, 1.84) for Overhead Return Drop Chute!
    box("TopIntakeCollar", (0, DROP_Y, 1.84), (1.06, 1.06, 0.14), "cast_iron", 0.005)
    box("TopIntakeRim", (0, DROP_Y, 1.915), (1.12, 1.12, 0.030), "ochre", 0.004)
    caged_beacon((0.56, 0.86, 1.82), "amber", 0.88)

    # Front header marquee + hooded green lamp + brass gauge
    box("InputHeader", (0, 0.945, 1.56), (1.40, 0.15, 0.30), "ochre", 0.006)
    box("Nameplate", (0, 1.028, 1.57), (0.74, 0.024, 0.130), "cast_iron", 0.004)
    stencil = label("ARCHIVE  /  A01", (0, 1.044, 1.547), 0.072, True)
    stencil.rotation_euler.z = math.pi
    drum("StatusBezel", (-0.50, 1.032, 1.57), 0.048, 0.028, "cast_iron", "Y", 18)
    drum("StatusLamp", (-0.50, 1.050, 1.57), 0.032, 0.020, "green", "Y", 16)
    gauge_dial((0.50, 1.032, 1.57), 0.038, "Y", sign=+1.0)

    # Front strip curtain + internal throat rollers + DriveRoller pivot (keep exact name!)
    for i in range(7):
        cx = (i - 3) * 0.155
        box("IntakeFlap", (cx, 0.92, 1.24), (0.142, 0.018, 0.36), "rubber", 0.002)
    box("RubberCurtain", (0, -0.88, 1.05), (1.20, 0.028, 1.16), "rubber", 0.003)

    _straight_roller_section("Throat", 0.0, -0.38, 0.96, ROLLER_TOP, with_legs=False)
    drive = drum("ShaftFeedDrum", (0, 1.06, 0.721), 0.048, 1.08, "rubber", "X", 22)
    stripe = box("DrumGrip", (0, 1.06, 0.768), (1.00, 0.015, 0.012), "steel", 0.002)
    pivot("DriveRoller", (0, 1.06, 0.721), [drive, stripe])

    for x in (-0.56, 0.56):
        box("DropLiner", (x, -0.62, -0.25), (0.055, 0.76, 1.90), "steel", 0.004)
    box("DropLinerRear", (0, -0.98, -0.25), (1.16, 0.055, 1.90), "steel", 0.004)
    box("DropLinerFront", (0, -0.26, -0.60), (1.16, 0.055, 1.20), "steel", 0.004)
    box("ShaftShadow", (0, -0.62, -1.15), (1.14, 0.74, 0.09), "rubber", 0.004)


def create_main_branch():
    # Razor-straight 1.39m roller bridge along bx=0, by in [0.96, 2.35] (world X=-2.50, Z in [-3.79, -2.40])
    _straight_roller_section("Main", 0.0, 0.96, 2.35, ROLLER_TOP, with_legs=True, leg_y_fracs=(0.50,))
    box("ConveyorCouplingFlange", (0.0, 2.35, 0.67), (0.98, 0.038, 0.17), "cast_iron", 0.003)


def _build_lift_tower_and_overhead_bridge():
    # 1. Right-Side Vertical Lift Tower at (LIFT_X=-5.15, LIFT_Y=1.33, z=0..3.65) -> world (2.65, 0..3.65, -3.42)
    half = 0.49
    # Heavy bolted baseplate & hazard safety skirt
    box("LiftBasePlate", (LIFT_X, LIFT_Y, 0.020), (1.10, 1.10, 0.040), "cast_iron", 0.005)
    hazard_strip("LiftBaseHazardW", (LIFT_X + half + 0.02, LIFT_Y, 0.14), 0.94, 0.065, 0.014, "Y", 6)
    hazard_strip("LiftBaseHazardS", (LIFT_X, LIFT_Y + half + 0.02, 0.14), 0.94, 0.065, 0.014, "X", 6)

    # 4 corner structural angle posts rising to Z = 3.65
    for sx in (-1, 1):
        for sy in (-1, 1):
            px = LIFT_X + sx * half
            py = LIFT_Y + sy * half
            box("LiftCornerPost", (px, py, 1.825), (0.072, 0.072, 3.65), "enamel", 0.004)
            box("LiftPostFoot", (px, py, 0.06), (0.12, 0.12, 0.08), "cast_iron", 0.003)

    # Horizontal steel cage tie rings at spaced heights (open cage so player watches bags rise!)
    for z_ring in (0.58, 1.48, 2.35, 3.20, 3.62):
        for sy in (-1, 1):
            box("LiftRingX", (LIFT_X, LIFT_Y + sy * half, z_ring), (0.98, 0.048, 0.056), "cast_iron", 0.003)
        for sx in (-1, 1):
            # Leave West (+X Blender) bridge exit open at z_ring = 3.62? Keep top frame at 3.62 clear above bags!
            if sx == 1 and abs(z_ring - 3.20) < 0.1:
                continue
            box("LiftRingY", (LIFT_X + sx * half, LIFT_Y, z_ring), (0.048, 0.98, 0.056), "cast_iron", 0.003)

    # Diagonal X-bracing on East (-X Blender) wall-facing side and North (-Y Blender) side
    for z0, z1 in ((0.58, 1.48), (1.48, 2.35), (2.35, 3.20)):
        rod("LiftBraceE1", (LIFT_X - half, LIFT_Y - half, z0), (LIFT_X - half, LIFT_Y + half, z1), 0.014, "steel", 8)
        rod("LiftBraceE2", (LIFT_X - half, LIFT_Y + half, z0), (LIFT_X - half, LIFT_Y - half, z1), 0.014, "steel", 8)
        rod("LiftBraceN1", (LIFT_X - half, LIFT_Y - half, z0), (LIFT_X + half, LIFT_Y - half, z1), 0.014, "steel", 8)
        rod("LiftBraceN2", (LIFT_X + half, LIFT_Y - half, z0), (LIFT_X - half, LIFT_Y - half, z1), 0.014, "steel", 8)

    # Vertical lift guide rails inside shaft + entry roller deck at z = 0.770
    for sy in (-0.42, 0.42):
        box("LiftGuideRail", (LIFT_X - 0.44, LIFT_Y + sy, 2.05), (0.036, 0.046, 2.75), "steel", 0.003)
    box("LiftEntryPan", (LIFT_X, LIFT_Y, ROLLER_TOP - 0.09), (0.88, 0.92, 0.048), "steel", 0.004)
    for i in range(8):
        y = LIFT_Y - 0.38 + i * 0.108
        drum("LiftEntryRoller", (LIFT_X, y, ROLLER_TOP - 0.028), 0.026, 0.82, "steel", "X", 14, 0.002)
    # South coupling flange at by = LIFT_Y + 0.49 = 1.82 mating InlineOpener / WorkshopFull!
    box("LiftSouthFlange", (LIFT_X, LIFT_Y + half, 0.685), (0.98, 0.036, 0.16), "cast_iron", 0.003)
    # Aisle-facing (+X Blender) nameplate on lift tower
    box("LiftSignPlate", (LIFT_X + half + 0.016, LIFT_Y, 1.48), (0.020, 0.62, 0.12), "cast_iron", 0.004)
    label("ARCHIVE LIFT", (LIFT_X + half + 0.030, LIFT_Y, 1.465), 0.044, True, rot_z=math.pi / 2)

    # Top winch drive motor housing & pulley drum at z = 3.65..3.98
    box("WinchDeck", (LIFT_X, LIFT_Y, 3.66), (1.06, 1.06, 0.050), "cast_iron", 0.005)
    box("WinchMotorBox", (LIFT_X - 0.14, LIFT_Y, 3.82), (0.46, 0.56, 0.28), "ochre", 0.008)
    drum("WinchDrum", (LIFT_X + 0.22, LIFT_Y, 3.80), 0.12, 0.48, "cast_iron", "Y", 18)
    caged_beacon((LIFT_X + 0.36, LIFT_Y + 0.36, 3.685), "amber", 0.78)

    # 2. Overhead Gantry Bridge at BRIDGE_Z = 3.35m (underside 3.20m -> cleanly above FlightBoard & 100% walk-under!)
    # Runs straight West from LiftTower (bx = -4.66) to above MainBranch (bx = +0.475) along by = LIFT_Y (1.33)
    bx0, bx1 = LIFT_X + half, 0.475
    b_len = bx1 - bx0
    bx_mid = 0.5 * (bx0 + bx1)
    for sy in (-1, 1):
        y = LIFT_Y + sy * 0.475
        # Leave North (-Y) side open at corner (bx in [-0.475, +0.475]) for the 90-deg turn to Drop Chute!
        if sy == -1:
            seg_len = (-0.475) - bx0
            seg_mid = 0.5 * (bx0 + (-0.475))
            box("BridgeGirderN", (seg_mid, y, BRIDGE_Z - 0.085), (seg_len, 0.068, 0.14), "enamel", 0.005)
            box("BridgeRailN", (seg_mid, y, BRIDGE_Z + 0.045), (seg_len, 0.048, 0.085), "ochre", 0.004)
        else:
            box("BridgeGirderS", (bx_mid, y, BRIDGE_Z - 0.085), (b_len, 0.068, 0.14), "enamel", 0.005)
            box("BridgeRailS", (bx_mid, y, BRIDGE_Z + 0.045), (b_len, 0.048, 0.085), "ochre", 0.004)
    # West end bumper on bridge corner at bx = +0.475
    box("BridgeCornerEnd", (0.475, LIFT_Y, BRIDGE_Z - 0.085), (0.068, 0.98, 0.14), "enamel", 0.005)
    box("BridgeCornerCap", (0.475, LIFT_Y, BRIDGE_Z + 0.045), (0.056, 0.98, 0.085), "ochre", 0.004)
    # Bridge pan + brushed steel rollers along X
    box("BridgePan", (bx_mid, LIFT_Y, BRIDGE_Z - 0.080), (b_len, 0.88, 0.044), "steel", 0.004)
    r_count = int(round(b_len / 0.135))
    for i in range(r_count):
        rx = bx0 + (i + 0.5) * (b_len / r_count)
        drum("BridgeRoller", (rx, LIFT_Y, BRIDGE_Z - 0.024), 0.024, 0.84, "steel", "Y", 14, 0.002)

    # Side truss ribs + 2 pairs of slim vertical ceiling suspension rods up into hangar roof (ZERO floor columns!)
    for hx in (-3.25, -1.35):
        box("HangerBeam", (hx, LIFT_Y, BRIDGE_Z - 0.165), (0.085, 1.06, 0.052), "cast_iron", 0.004)
        for sy in (-1, 1):
            hy = LIFT_Y + sy * 0.50
            rod("CeilingHangerRod", (hx, hy, BRIDGE_Z - 0.15), (hx, hy, 4.62), 0.016, "steel", 10)
            drum("HangerTurnbuckle", (hx, hy, BRIDGE_Z + 0.35), 0.026, 0.12, "brass", "Z", 12)

    # 90-degree North turn bridge stub from by = LIFT_Y - 0.475 (0.855) to DROP_Y - 0.475 (-0.175) along bx = 0.0
    stub_y0, stub_y1 = DROP_Y - 0.475, LIFT_Y - 0.475
    stub_len = stub_y1 - stub_y0
    stub_mid = 0.5 * (stub_y0 + stub_y1)
    for sx in (-1, 1):
        box("TurnGirder", (sx * 0.475, stub_mid, BRIDGE_Z - 0.085), (0.068, stub_len, 0.14), "enamel", 0.005)
        box("TurnRail", (sx * 0.475, stub_mid, BRIDGE_Z + 0.045), (0.048, stub_len, 0.085), "ochre", 0.004)
    box("TurnEndRail", (0.0, stub_y0, BRIDGE_Z + 0.045), (0.98, 0.056, 0.085), "ochre", 0.004)
    box("TurnPan", (0.0, stub_mid, BRIDGE_Z - 0.080), (0.88, stub_len, 0.044), "steel", 0.004)

    # 3. Vertical Drop Chute descending cleanly from Bridge (z = 3.20) onto ArchiveReceiver Top Collar (z = 1.92)!
    z_bot, z_top = 1.92, BRIDGE_Z - 0.14
    z_mid = 0.5 * (z_bot + z_top)
    chute_h = z_top - z_bot
    for sx in (-1, 1):
        for sy in (-1, 1):
            box("DropPost", (sx * 0.47, DROP_Y + sy * 0.47, z_mid), (0.068, 0.068, chute_h), "enamel", 0.004)
    # Ribbed sheet-metal side panels (open front/rear slots so descending bag is visible!)
    for sx in (-1, 1):
        box("DropSidePanel", (sx * 0.475, DROP_Y, z_mid), (0.032, 0.88, chute_h - 0.08), "enamel", 0.004)
    for z_band in (z_bot + 0.06, z_mid, z_top - 0.06):
        box("DropBandN", (0.0, DROP_Y - 0.475, z_band), (0.98, 0.044, 0.064), "cast_iron", 0.003)
        box("DropBandS", (0.0, DROP_Y + 0.475, z_band), (0.98, 0.044, 0.064), "cast_iron", 0.003)
    hazard_strip("DropHazard", (0.0, DROP_Y + 0.502, z_bot + 0.14), 0.84, 0.055, 0.012, "X", 6)


def create_workshop_press():
    _build_lift_tower_and_overhead_bridge()


def create_workshop_full():
    # When Chute is installed WITHOUT InlineOpener, add the 1.00m straight floor roller link
    # bridging Chute north flange (by = 2.83, world Z = -1.92) to LiftTower south flange (by = 1.82, world Z = -2.92)!
    _build_lift_tower_and_overhead_bridge()
    _straight_roller_section("WkLink", LIFT_X, LIFT_Y + 0.49, 2.83, ROLLER_TOP, with_legs=True, leg_y_fracs=(0.50,))
    box("WkUpstreamFlange", (LIFT_X, 2.83, 0.685), (0.98, 0.036, 0.16), "cast_iron", 0.003)


def create_main_inner_cap():
    # Bolted steel hatch cover sealing Top Intake Collar when Workshop is NOT installed
    box("TopHatchPlate", (0.0, DROP_Y, 1.945), (1.06, 1.06, 0.036), "cast_iron", 0.005)
    box("TopHatchRib", (0.0, DROP_Y, 1.972), (0.86, 0.12, 0.024), "ochre", 0.003)
    bolts(1.970, [(-0.44, DROP_Y - 0.44), (0.44, DROP_Y - 0.44), (-0.44, DROP_Y + 0.44), (0.44, DROP_Y + 0.44)], 0.014, mat="brass")


def create_workshop_inner_cap():
    # Bolted heavy louvered steel front shutter sealing Front Mouth when MainBranch is NOT installed
    box("FrontShutterPlate", (0.0, 0.96, 1.08), (1.16, 0.044, 0.72), "cast_iron", 0.005)
    for z_l in (0.86, 0.96, 1.06, 1.16, 1.26):
        box("ShutterRib", (0.0, 0.99, z_l), (0.92, 0.020, 0.028), "enamel", 0.002)
    hazard_strip("ShutterHazard", (0.0, 0.995, 0.76), 1.02, 0.055, 0.012, "X", 8)


def create_auto_branch():
    # Left-Side Automated Processing Station return roller branch:
    # Straight run along bx = -1.28 (world X = -1.22), by in [+0.78, +2.34] (world Z in [-3.97, -2.41]),
    # plus 90-degree corner turning West (+bx) into ArchiveReceiver East Side Intake Portal at (-0.69, +0.30)!
    ax = -1.28
    _straight_roller_section("AutoMain", ax, 0.78, 2.34, ROLLER_TOP, with_legs=True, leg_y_fracs=(0.50,))
    box("AutoSouthFlange", (ax, 2.34, 0.67), (0.98, 0.038, 0.17), "cast_iron", 0.003)

    # 90-degree corner deck spanning bx in [-1.755, -0.69], by in [-0.175, +0.775] (centered y = DROP_Y = +0.30)
    cx0, cx1 = ax - 0.475, -0.69
    cy0, cy1 = DROP_Y - 0.475, DROP_Y + 0.475
    cx_mid, cy_mid = 0.5 * (cx0 + cx1), DROP_Y
    c_w = cx1 - cx0
    c_l = cy1 - cy0
    # Outer East rail (bx = cx0)
    box("AutoCornerChannelE", (cx0, cy_mid, ROLLER_TOP - 0.10), (0.072, c_l, 0.17), "enamel", 0.005)
    box("AutoCornerSkirtE", (cx0, cy_mid, ROLLER_TOP + 0.024), (0.046, c_l, 0.076), "steel", 0.004)
    box("AutoCornerCapE", (cx0, cy_mid, ROLLER_TOP + 0.070), (0.056, c_l, 0.022), "ochre", 0.005)
    # Outer North rail (by = cy0)
    box("AutoCornerChannelN", (cx_mid, cy0, ROLLER_TOP - 0.10), (c_w, 0.072, 0.17), "enamel", 0.005)
    box("AutoCornerSkirtN", (cx_mid, cy0, ROLLER_TOP + 0.024), (c_w, 0.046, 0.076), "steel", 0.004)
    box("AutoCornerCapN", (cx_mid, cy0, ROLLER_TOP + 0.070), (c_w, 0.056, 0.022), "ochre", 0.005)
    # Short inner South rail connecting straight section inner edge (ax + 0.475 = -0.805) to receiver wall (-0.69)
    in_x_mid = 0.5 * ((ax + 0.475) + cx1)
    in_w = cx1 - (ax + 0.475)
    box("AutoCornerChannelS", (in_x_mid, cy1, ROLLER_TOP - 0.10), (in_w + 0.06, 0.072, 0.17), "enamel", 0.005)
    box("AutoCornerCapS", (in_x_mid, cy1, ROLLER_TOP + 0.070), (in_w + 0.06, 0.056, 0.022), "ochre", 0.005)
    # Diagonal 45-degree corner bumper guiding bags smoothly into the West turn
    box("AutoCornerBumper", (cx0 + 0.14, cy0 + 0.14, ROLLER_TOP + 0.048), (0.38, 0.044, 0.068), "ochre", 0.004, (0, 0, -math.pi / 4))

    # Corner pan + West-feeding rollers (axes along Y)
    box("AutoCornerPan", (cx_mid, cy_mid, ROLLER_TOP - 0.09), (c_w - 0.04, c_l - 0.08, 0.048), "steel", 0.004)
    r_count = 8
    for i in range(r_count):
        rx = cx0 + 0.08 + (i + 0.5) * ((c_w - 0.12) / r_count)
        drum("AutoCornerRoller", (rx, cy_mid, ROLLER_TOP - 0.028), 0.028, 0.84, "steel", "Y", 16, 0.002)

    # Support legs under the corner
    for ly in (cy0 + 0.06, cy1 - 0.06):
        a_frame_leg((cx0 + 0.02, ly), ROLLER_TOP - 0.185, +1, 0.064, 0.16, "enamel")
    a_frame_leg((cx1 - 0.10, cy0 + 0.06), ROLLER_TOP - 0.185, -1, 0.064, 0.16, "enamel")
    box("AutoCornerTieE", (cx0 + 0.02, cy_mid, 0.22), (0.052, c_l - 0.12, 0.052), "cast_iron", 0.003)
    box("AutoCornerTieN", (cx_mid, cy0 + 0.06, 0.22), (c_w - 0.16, 0.052, 0.052), "cast_iron", 0.003)


def create_auto_side_cap():
    # Bolted ochre/cast-iron access door sealing East Side Intake Portal when AutoBranch is NOT installed
    box("AutoSideCapPlate", (-0.775, DROP_Y, 1.095), (0.044, 1.02, 0.72), "ochre", 0.005)
    box("AutoSideCapFrame", (-0.768, DROP_Y, 1.095), (0.032, 1.08, 0.78), "cast_iron", 0.004)
    box("AutoSideCapLatch", (-0.805, DROP_Y + 0.34, 1.10), (0.034, 0.14, 0.032), "brass", 0.003)
    for z_l in (0.90, 1.02, 1.14, 1.26):
        box("AutoSideCapRib", (-0.802, DROP_Y - 0.14, z_l), (0.020, 0.56, 0.026), "cast_iron", 0.002)
    hazard_strip("AutoSideCapHazard", (-0.802, DROP_Y, 0.78), 0.94, 0.052, 0.012, "Y", 8)


RECEIVER_PARTS = {
    "archive_receiver": create_receiver_core,
    "archive_receiver_main": create_main_branch,
    "archive_receiver_auto": create_auto_branch,
    "archive_receiver_workshop_full": create_workshop_full,
    "archive_receiver_workshop_press": create_workshop_press,
    "archive_receiver_cap_main": create_main_inner_cap,
    "archive_receiver_cap_workshop": create_workshop_inner_cap,
    "archive_receiver_cap_auto": create_auto_side_cap,
}


def export_part(part_name, dest_dir):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials()
    RECEIVER_PARTS[part_name]()
    join_scene_meshes()
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.preferences.filepaths.save_version = 0
    dest = Path(dest_dir)
    (dest / "src").mkdir(parents=True, exist_ok=True)
    gdignore = dest / "src" / ".gdignore"
    if not gdignore.exists():
        gdignore.write_text("", encoding="utf-8")
    for image in bpy.data.images:
        if image.filepath:
            image.filepath = bpy.path.relpath(image.filepath, start=str(dest / "src"))
    bpy.ops.wm.save_as_mainfile(filepath=str(dest / "src" / f"{part_name}.blend"))
    bpy.ops.export_scene.gltf(
        filepath=str(dest / f"{part_name}.glb"),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_image_format="NONE",
    )


if __name__ == "__main__":
    for name in RECEIVER_PARTS:
        target = HERE.parents[1] / name if name != "archive_receiver" else HERE.parent
        export_part(name, target)
    print("EXPORTED ALL 6 ARCHIVE RECEIVER PARTS SUCCESSFULLY")
