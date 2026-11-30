"""Generate a detailed retro-industrial airport baggage tug in Blender."""

import math
from pathlib import Path
import sys

import bpy

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, empty, material, mesh, rings, tube


def _glass_material(name, hex_color, alpha=0.35, roughness=0.08, emission=0.0):
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing
    mat = material(name, hex_color, roughness=roughness, metallic=0.05, emission=emission)
    mat.blend_method = "BLEND"
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Alpha"].default_value = alpha
    return mat


def _wheel_arch(name, cx, cy, z_center, radius, width, mat, parent, segments=8):
    """Build a curved wheel fender arch hugging the tire cleanly."""
    span = math.radians(122.0)
    start = -span * 0.5
    thick = 0.028
    half_w = width * 0.5
    vertices = []
    faces = []
    for i in range(segments + 1):
        a = start + span * (i / segments)
        sx = math.sin(a)
        sz = math.cos(a)
        for r in (radius, radius + thick):
            px = cx + sx * r
            pz = z_center + sz * r
            vertices.append((px, cy - half_w, pz))
            vertices.append((px, cy + half_w, pz))

    for i in range(segments):
        b = i * 4
        n = (i + 1) * 4
        # Outer skin, inner skin, side faces
        faces.append((b + 2, n + 2, n + 3, b + 3))
        faces.append((b + 0, b + 1, n + 1, n + 0))
        faces.append((b + 0, n + 0, n + 2, b + 2))
        faces.append((b + 1, b + 3, n + 3, n + 1))

    # Front & rear end caps
    faces.append((0, 2, 3, 1))
    last = segments * 4
    faces.append((last + 0, last + 1, last + 3, last + 2))
    return mesh(name, vertices, faces, mat, (0, 0, 0), parent)


def _tug_wheel(root, m, x, y):
    side = 1.0 if y > 0 else -1.0
    cz = 0.30
    # Tire carcass and tread blocks
    cylinder("Tire", (x, y, cz), 0.292, 0.205, m["rubber"], root, axis="Y", sides=22)
    cylinder("TireSidewall", (x, y + side * 0.008, cz), 0.240, 0.212, m["bakelite"], root, axis="Y", sides=22)
    for i in range(18):
        ang = i * math.tau / 18.0
        tx = x + math.cos(ang) * 0.292
        tz = cz + math.sin(ang) * 0.292
        lug = box("TreadLug", (tx, y, tz), (0.046, 0.190, 0.018), m["rubber"], root, bevel=0.003,
                  rotation=(0, -ang + math.pi * 0.5, 0))
        lug["merge_name"] = "TugBodyMesh"

    # Deep steel rim & lug nuts
    cylinder("WheelRim", (x, y + side * 0.015, cz), 0.162, 0.205, m["steel"], root, axis="Y", sides=16)
    cylinder("WheelDish", (x, y + side * 0.022, cz), 0.132, 0.205, m["steel_dark"], root, axis="Y", sides=14)
    cylinder("HubCap", (x, y + side * 0.032, cz), 0.054, 0.215, m["steel"], root, axis="Y", sides=12)
    for i in range(6):
        a = i * math.tau / 6.0
        cylinder("Lug", (x + math.cos(a) * 0.092, y + side * 0.030, cz + math.sin(a) * 0.092),
                 0.015, 0.212, m["bakelite"], root, axis="Y", sides=6)


def _build_baggage_tug(root):
    m = {
        "ochre": material("equipment_ochre", "D69A32", 0.48, 0.08),
        "ochre_trim": material("TugTrimYellow", "B87F24", 0.54, 0.10),
        "steel_dark": material("Workbench coated steel", "364042", 0.56, 0.28),
        "steel": material("equipment_steel", "9C9A90", 0.40, 0.52),
        "rubber": material("equipment_rubber", "232523", 0.85, 0.02),
        "bakelite": material("equipment_bakelite", "2A2B28", 0.56, 0.08),
        "seat_blue": material("equipment_enamel", "466778", 0.62, 0.06),
        "white_light": material("TugHeadlight", "FFF5DF", 0.18, 0.0, emission=0.9),
        "amber_lit": material("TugBeaconAmber", "FF921E", 0.20, 0.0, emission=1.1),
        "lamp_red": material("TugTailRed", "CC241C", 0.24, 0.0, emission=0.45),
        "plate_white": material("TugPlateWhite", "ECE6D6", 0.65, 0.0),
        "glass": _glass_material("TugWindshield", "9FC4CC", alpha=0.28, roughness=0.06),
        "mirror_glass": material("TugMirrorGlass", "C2D6DA", 0.06, 0.90),
    }

    # 1. Heavy steel chassis & underbelly
    box("Chassis", (0.04, 0.0, 0.34), (2.34, 0.92, 0.14), m["steel_dark"], root, bevel=0.018)
    box("BellyPan", (0.04, 0.0, 0.265), (1.72, 0.78, 0.05), m["bakelite"], root, bevel=0.01)
    for ax in (-0.82, 0.82):
        cylinder("AxleBeam", (ax, 0.0, 0.30), 0.048, 0.94, m["bakelite"], root, axis="Y", sides=10)

    # 2. Front engine hood (keeps HoodShell name for test compatibility)
    hood = empty("HoodBody", (0.0, 0.0, 0.61), root)
    hood.rotation_euler = (math.radians(90), 0, math.radians(90))
    rings("HoodShell", [
        (0.28, 0.94, 0.38, 0.08),
        (0.56, 0.94, 0.39, 0.09),
        (0.94, 0.90, 0.36, 0.09),
        (1.16, 0.82, 0.28, 0.08),
        (1.25, 0.74, 0.21, 0.06),
    ], m["ochre"], (0, 0, 0), hood)

    # Hood top intake louvers & raised center spine
    box("HoodCenterPad", (0.76, 0.0, 0.812), (0.72, 0.34, 0.018), m["ochre_trim"], root, bevel=0.005)
    for i in range(5):
        box(f"HoodLouver_{i}", (0.64 + i * 0.06, 0.0, 0.824), (0.022, 0.26, 0.008), m["bakelite"], root, bevel=0.002)

    # Front grille frame & horizontal slats
    box("GrilleFrame", (1.255, 0.0, 0.565), (0.036, 0.44, 0.16), m["bakelite"], root, bevel=0.006)
    for gz in (0.51, 0.545, 0.58, 0.615):
        box("GrilleSlat", (1.272, 0.0, gz), (0.012, 0.39, 0.014), m["steel"], root, bevel=0.002)

    # Front recessed headlights + amber turn signals
    for y in (-0.29, 0.29):
        cylinder("HeadlightPod", (1.245, y, 0.655), 0.072, 0.048, m["steel_dark"], root, axis="X", sides=14)
        cylinder("HeadlightRim", (1.268, y, 0.655), 0.066, 0.020, m["steel"], root, axis="X", sides=14)
        cylinder("HeadlightGlass", (1.275, y, 0.655), 0.056, 0.012, m["white_light"], root, axis="X", sides=14)
    for y in (-0.37, 0.37):
        box("TurnSignal", (1.245, y, 0.535), (0.030, 0.085, 0.042), m["amber_lit"], root, bevel=0.004)

    # Heavy front rubber/steel bumper + over-riders + tow hook
    box("FrontBumper", (1.285, 0.0, 0.425), (0.11, 1.04, 0.13), m["rubber"], root, bevel=0.022)
    box("FrontBumperCore", (1.265, 0.0, 0.425), (0.09, 1.08, 0.09), m["steel_dark"], root, bevel=0.012)
    for y in (-0.28, 0.28):
        box("BumperGuard", (1.335, y, 0.435), (0.045, 0.065, 0.16), m["rubber"], root, bevel=0.010)
    box("TowHookFront", (1.32, 0.0, 0.325), (0.09, 0.11, 0.055), m["steel_dark"], root, bevel=0.008)
    cylinder("FrontTowPin", (1.345, 0.0, 0.33), 0.016, 0.09, m["steel"], root, sides=8)

    # 3. Rear body tub (keeps TubShell name for test compatibility)
    tub = empty("RearTub", (0.0, 0.0, 0.54), root)
    tub.rotation_euler = (math.radians(90), 0, math.radians(90))
    rings("TubShell", [
        (-1.08, 0.92, 0.28, 0.08),
        (-0.98, 0.94, 0.32, 0.08),
        (0.24, 0.94, 0.32, 0.08),
        (0.32, 0.90, 0.26, 0.07),
    ], m["ochre"], (0, 0, 0), tub)

    # Cab floor & non-slip mat
    box("FloorPan", (-0.30, 0.0, 0.695), (1.14, 0.84, 0.036), m["steel_dark"], root, bevel=0.006)
    box("FloorMat", (-0.18, 0.0, 0.716), (0.76, 0.72, 0.010), m["rubber"], root, bevel=0.003)

    # 4. Wheels, curved wheel arches, side running boards & mudflaps
    for wx in (-0.82, 0.82):
        for wy in (-0.52, 0.52):
            _tug_wheel(root, m, wx, wy)
            _wheel_arch("WheelArch", wx, wy, 0.30, 0.365, 0.245, m["ochre_trim"], root)
            # Inner fender apron connecting arch to chassis
            box("ArchSkirt", (wx, wy * 0.84, 0.56), (0.58, 0.08, 0.22), m["steel_dark"], root, bevel=0.006)

    for sy in (-1.0, 1.0):
        # Continuous side running board between front and rear arches
        box("RunningBoard", (0.0, sy * 0.52, 0.385), (0.98, 0.21, 0.042), m["steel_dark"], root, bevel=0.008)
        box("StepGrip", (0.0, sy * 0.54, 0.410), (0.72, 0.14, 0.010), m["rubber"], root, bevel=0.003)
        # Rear mudflap
        box("MudFlap", (-1.13, sy * 0.52, 0.27), (0.024, 0.21, 0.26), m["rubber"], root, bevel=0.004)
        # Side reflector marker
        box("SideMarker", (1.06, sy * 0.475, 0.64), (0.09, 0.015, 0.032), m["amber_lit"], root, bevel=0.003)

    # 5. Operator seat with pedestal, bolsters & armrests
    box("SeatPedestal", (-0.44, 0.0, 0.765), (0.38, 0.40, 0.10), m["steel_dark"], root, bevel=0.012)
    box("SeatCushion", (-0.42, 0.0, 0.86), (0.50, 0.54, 0.11), m["seat_blue"], root, bevel=0.036)
    box("SeatBack", (-0.70, 0.0, 1.09), (0.12, 0.52, 0.44), m["seat_blue"], root, bevel=0.036,
        rotation=(0, math.radians(-8), 0))
    box("SeatBackShell", (-0.76, 0.0, 1.08), (0.04, 0.54, 0.42), m["ochre_trim"], root, bevel=0.016,
        rotation=(0, math.radians(-8), 0))
    for ay in (-0.28, 0.28):
        box("ArmrestBracket", (-0.54, ay, 0.94), (0.05, 0.04, 0.14), m["steel_dark"], root, bevel=0.004)
        box("ArmrestPad", (-0.44, ay, 1.01), (0.28, 0.06, 0.045), m["bakelite"], root, bevel=0.012)

    # 6. Dashboard facing driver (-X), gauges, pedals, gear lever & proper steering column
    dash = empty("DashBody", (0.0, 0.0, 0.81), root)
    dash.rotation_euler = (math.radians(90), 0, math.radians(90))
    rings("DashShell", [
        (0.14, 0.78, 0.20, 0.05),
        (0.26, 0.82, 0.25, 0.05),
        (0.36, 0.74, 0.20, 0.04),
    ], m["ochre_trim"], (0, 0, 0), dash)

    # Angled gauge cluster facing driver (-X)
    box("DashPod", (0.19, 0.0, 0.90), (0.09, 0.44, 0.12), m["bakelite"], root, bevel=0.010,
        rotation=(0, math.radians(-18), 0))
    for gy in (-0.12, 0.0, 0.12):
        cylinder("GaugeBezel", (0.148, gy, 0.91), 0.036, 0.018, m["steel"], root, axis="X", sides=14)
        cylinder("GaugeFace", (0.142, gy, 0.91), 0.029, 0.012, m["plate_white"], root, axis="X", sides=14)

    # Pedals and hand levers
    for py, pw in ((-0.12, 0.055), (-0.01, 0.085)):
        tube("PedalStem", [(0.24, py, 0.82), (0.16, py, 0.74)], 0.008, m["steel_dark"], root, sides=6)
        box("PedalPad", (0.15, py, 0.745), (0.075, pw, 0.016), m["rubber"], root, bevel=0.003,
            rotation=(0, math.radians(28), 0))
    tube("GearShifter", [(-0.14, -0.24, 0.71), (-0.08, -0.24, 0.92)], 0.010, m["steel"], root, sides=6)
    cylinder("ShiftKnob", (-0.08, -0.24, 0.935), 0.022, 0.036, m["bakelite"], root, sides=10)
    tube("Handbrake", [(-0.28, -0.26, 0.71), (-0.34, -0.26, 0.86)], 0.009, m["bakelite"], root, sides=6)

    # Steering column extending BACK toward driver (-X)
    tube("SteeringColumn", [(0.26, 0.0, 0.84), (0.03, 0.0, 1.05)], 0.024, m["steel_dark"], root, sides=10)
    wheel = empty("SteeringWheel", (0.01, 0.0, 1.07), root)
    wheel.rotation_euler.y = math.radians(-52)
    ring = tube("SteeringWheelMesh", [(math.cos(a * math.tau / 18) * 0.155, math.sin(a * math.tau / 18) * 0.155, 0)
                                      for a in range(18)], 0.018, m["rubber"], wheel, sides=8, closed=True)
    ring["merge_name"] = "SteeringWheelMesh"
    for a in (0, 2.094, 4.189):
        sp = box("SteerSpoke", (math.cos(a) * 0.075, math.sin(a) * 0.075, 0), (0.135, 0.024, 0.018),
                 m["steel_dark"], wheel, bevel=0.004, rotation=(0, 0, a))
        sp["merge_name"] = "SteeringWheelMesh"
    hub = cylinder("SteerHub", (0, 0, 0), 0.036, 0.038, m["bakelite"], wheel, sides=10)
    hub["merge_name"] = "SteeringWheelMesh"

    # 7. ROPS canopy cage, framed windshield with wiper, mirrors, roof & amber beacon
    for x in (-0.98, 0.28):
        for y in (-0.45, 0.45):
            tube("CanopyPost", [(x, y, 0.66), (x, y, 1.75)], 0.026, m["steel_dark"], root, sides=8)
    for y in (-0.45, 0.45):
        tube("RoofSideRail", [(-0.98, y, 1.74), (0.28, y, 1.74)], 0.022, m["steel_dark"], root, sides=8)
    for x in (-0.98, 0.28):
        tube("RoofCrossRail", [(x, -0.45, 1.74), (x, 0.45, 1.74)], 0.022, m["steel_dark"], root, sides=8)

    # Windshield frame & glass
    box("WindshieldBottom", (0.28, 0.0, 0.96), (0.042, 0.88, 0.045), m["steel_dark"], root, bevel=0.005)
    box("WindshieldTop", (0.28, 0.0, 1.72), (0.042, 0.88, 0.042), m["steel_dark"], root, bevel=0.005)
    box("WindshieldGlass", (0.28, 0.0, 1.34), (0.010, 0.84, 0.73), m["glass"], root, bevel=0.0)
    # Windshield wiper & interior mirror
    tube("WiperArm", [(0.305, -0.10, 0.98), (0.305, 0.08, 1.30)], 0.007, m["bakelite"], root, sides=6)
    box("WiperBlade", (0.308, 0.08, 1.32), (0.010, 0.014, 0.34), m["rubber"], root, bevel=0.002,
        rotation=(math.radians(-30), 0, 0))
    box("InteriorMirror", (0.22, 0.0, 1.66), (0.024, 0.16, 0.048), m["bakelite"], root, bevel=0.005)

    # Side mirrors on bent tubular brackets
    for sy in (-1.0, 1.0):
        tube("MirrorArm", [(0.28, sy * 0.45, 1.50), (0.34, sy * 0.59, 1.56)], 0.011, m["steel_dark"], root, sides=6)
        box("MirrorHousing", (0.34, sy * 0.61, 1.56), (0.032, 0.095, 0.165), m["bakelite"], root, bevel=0.006)
        box("MirrorGlass", (0.322, sy * 0.61, 1.56), (0.008, 0.075, 0.145), m["mirror_glass"], root, bevel=0.002)

    # Molded canopy roof + warning beacon + rear work light
    box("CanopyRim", (-0.35, 0.0, 1.76), (1.52, 1.08, 0.036), m["ochre_trim"], root, bevel=0.012)
    box("CanopyRoof", (-0.35, 0.0, 1.805), (1.48, 1.04, 0.058), m["ochre"], root, bevel=0.024)
    cylinder("BeaconBase", (-0.30, 0.0, 1.848), 0.068, 0.028, m["bakelite"], root, sides=14)
    cylinder("BeaconLens", (-0.30, 0.0, 1.895), 0.054, 0.078, m["amber_lit"], root, sides=14, upper=0.044)
    box("WorkLight", (-1.05, 0.0, 1.70), (0.085, 0.17, 0.10), m["steel_dark"], root, bevel=0.008)
    box("WorkLightGlass", (-1.095, 0.0, 1.70), (0.016, 0.14, 0.074), m["white_light"], root, bevel=0.003)

    # 8. Exhaust stack with heat shield, fuel cap & heavy rear tow hitch
    tube("Exhaust", [(-0.02, -0.43, 0.68), (-0.02, -0.43, 1.28), (-0.08, -0.43, 1.34)], 0.032, m["steel_dark"], root, sides=10)
    box("HeatShield", (-0.02, -0.39, 0.96), (0.085, 0.055, 0.34), m["steel"], root, bevel=0.006)
    cylinder("FuelCap", (-0.90, 0.31, 0.705), 0.044, 0.028, m["steel"], root, sides=12)

    # Rear bumper, tail lights, license plate & heavy E-hitch tow coupling
    box("RearBumper", (-1.13, 0.0, 0.425), (0.10, 1.04, 0.12), m["rubber"], root, bevel=0.020)
    box("HitchPlate", (-1.14, 0.0, 0.35), (0.18, 0.38, 0.12), m["steel_dark"], root, bevel=0.010)
    tube("TowBar", [(-1.20, 0.0, 0.34), (-1.48, 0.0, 0.30), (-1.48, 0.0, 0.21)], 0.032, m["steel_dark"], root, sides=8)
    cylinder("TowPin", (-1.48, 0.0, 0.265), 0.046, 0.11, m["steel"], root, sides=10)
    box("RearPlate", (-1.095, 0.0, 0.545), (0.018, 0.28, 0.11), m["plate_white"], root, bevel=0.003)
    for y in (-0.31, 0.31):
        box("TailLightHousing", (-1.08, y, 0.595), (0.032, 0.14, 0.075), m["bakelite"], root, bevel=0.005)
        box("TailLightRed", (-1.094, y * 0.90, 0.595), (0.012, 0.068, 0.052), m["lamp_red"], root, bevel=0.002)
        box("TailLightAmber", (-1.094, y * 1.12, 0.595), (0.012, 0.048, 0.052), m["amber_lit"], root, bevel=0.002)


build_asset(source, _build_baggage_tug)
