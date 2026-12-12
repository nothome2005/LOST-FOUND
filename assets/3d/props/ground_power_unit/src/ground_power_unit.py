"""Build a detailed towable GPU-04 ground power unit for the service yard."""

import math
from pathlib import Path
import sys

import bpy

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material, mesh, tube


def _translucent_material(name, hex_color, alpha=0.72, roughness=0.06, emission=0.35, coat=1.0):
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing
    return material(name, hex_color, roughness=roughness, metallic=0.05,
                    emission=emission, alpha=alpha, coat=coat)


def _uv_quad(name, bl, br, tr, tl, mat, parent, uv_rect=(0.0, 0.0, 1.0, 1.0)):
    """Create a single-sided UV-mapped quad preserved during export."""
    u0, v0, u1, v1 = uv_rect
    obj = mesh(name, [bl, br, tr, tl], [(0, 1, 2, 3)], mat, (0, 0, 0), parent)
    uv_layer = obj.data.uv_layers.new(name="UVMap")
    for loop, uv in zip(uv_layer.data, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
        loop.uv = uv
    obj["preserve_uvs"] = True
    return obj


def _uv_disc_y(name, cx, y, cz, radius, mat, parent, sides=24):
    """Create a circular disc facing -Y with exact [0, 1] circular UVs."""
    vertices = [(cx, y, cz)]
    uvs = [(0.5, 0.5)]
    for i in range(sides):
        ang = i * math.tau / sides
        c, s = math.cos(ang), math.sin(ang)
        vertices.append((cx + radius * c, y, cz + radius * s))
        uvs.append((0.5 + 0.48 * c, 0.5 + 0.48 * s))
    faces = [(0, 1 + i, 1 + (i + 1) % sides) for i in range(sides)]
    obj = mesh(name, vertices, faces, mat, (0, 0, 0), parent)
    uv_layer = obj.data.uv_layers.new(name="UVMap")
    for poly in obj.data.polygons:
        for loop_idx in poly.loop_indices:
            v_idx = obj.data.loops[loop_idx].vertex_index
            uv_layer.data[loop_idx].uv = uvs[v_idx]
    obj["preserve_uvs"] = True
    return obj


def _gpu_wheel(root, m, x, y):
    """Build a rugged airfield tire with tread lugs, dished steel rim, and lug nuts."""
    side = 1.0 if x > 0 else -1.0
    cz = 0.217

    # Main tire carcass & recessed dark sidewall
    cylinder(f"Tire_{side}_{y}", (x, y, cz), 0.214, 0.155, m["rubber"], root, sides=24, axis="X")
    cylinder(f"TireSidewall_{side}_{y}", (x + side * 0.008, y, cz), 0.172, 0.160, m["charcoal"], root, sides=24, axis="X")

    # Chunky tread lugs around circumference
    lug_count = 16
    for i in range(lug_count):
        ang = i * math.tau / lug_count
        ly = y + math.cos(ang) * 0.212
        lz = cz + math.sin(ang) * 0.212
        box(f"TreadLug_{side}_{y}_{i}", (x, ly, lz), (0.146, 0.036, 0.015), m["rubber"], root,
            bevel=0.003, rotation=(ang - math.pi * 0.5, 0.0, 0.0))

    # Dished steel wheel rim, dark inner dish, hub cap, and 6 lug nuts
    cylinder(f"WheelRim_{side}_{y}", (x + side * 0.015, y, cz), 0.122, 0.152, m["steel"], root, sides=16, axis="X")
    cylinder(f"WheelDish_{side}_{y}", (x + side * 0.021, y, cz), 0.095, 0.152, m["steel_dark"], root, sides=14, axis="X")
    cylinder(f"HubCap_{side}_{y}", (x + side * 0.030, y, cz), 0.040, 0.160, m["steel"], root, sides=12, axis="X")
    for i in range(6):
        a = i * math.tau / 6.0
        cylinder(f"LugNut_{side}_{y}_{i}",
                 (x + side * 0.028, y + math.cos(a) * 0.068, cz + math.sin(a) * 0.068),
                 0.011, 0.158, m["charcoal"], root, sides=6, axis="X")


def _side_hinge(root, m, side, y, z):
    """Build a sculpted steel door hinge with mounting plates and barrel pin."""
    x_wall = side * 0.526
    box(f"HingePlateA_{side}_{z}", (x_wall, y - 0.020, z), (0.012, 0.034, 0.044), m["steel"], root, bevel=0.002)
    box(f"HingePlateB_{side}_{z}", (x_wall + side * 0.004, y + 0.020, z), (0.012, 0.034, 0.044), m["steel"], root, bevel=0.002)
    cylinder(f"HingePin_{side}_{z}", (x_wall + side * 0.008, y, z), 0.010, 0.056, m["steel_dark"], root, sides=10, axis="Z")


def build_ground_power_unit(root):
    m = {
        "ochre": material("equipment_ochre", "D69A32", 0.52, 0.12),
        "steel_dark": material("Workbench coated steel", "364042", 0.56, 0.35),
        "steel": material("equipment_steel", "9C9A90", 0.42, 0.55),
        "rubber": material("equipment_rubber", "232523", 0.86, 0.02),
        "charcoal": material("GpuCharcoal", "1C1E1E", 0.80, 0.05),
        "bakelite": material("GpuDarkRecess", "161818", 0.78, 0.08),
        "hazard": material("archive_hazard_stripes", "D89A2B", 0.56, 0.15),
        "decal_hv": material("gpu_decal_hv", "E8B426", 0.62, 0.05),
        "decal_lf": material("gpu_decal_lf", "A84226", 0.68, 0.05),
        "decal_id": material("gpu_decal_id", "222220", 0.65, 0.05),
        "gauge_dial": material("gpu_gauge_dial", "EDEAE0", 0.08, 0.05, coat=1.0),
        "beacon_core": material("GpuBeaconCore", "FFAE2B", 0.25, 0.0, emission=1.15),
        "beacon_glass": _translucent_material("GpuBeaconGlass", "FF7A12", alpha=0.72, roughness=0.06, emission=0.25),
        "lamp_green": material("GpuLampGreen", "32CC58", 0.22, 0.0, emission=0.35),
        "lamp_amber": material("GpuLampAmber", "F0A020", 0.22, 0.0, emission=0.35),
        "lamp_red": material("GpuLampRed", "D83228", 0.22, 0.0, emission=0.25),
        "estop_red": material("GpuEmergencyRed", "C82018", 0.32, 0.05),
        "tail_red": material("GpuTailRed", "A3261E", 0.24, 0.08),
    }

    # 1. Heavy trailer chassis, axles, bumpers & hazard stripe side skirts
    box("ChassisMain", (0.0, 0.0, 0.31), (1.14, 2.04, 0.145), m["steel_dark"], root, bevel=0.024)
    box("ChassisLowerDeck", (0.0, 0.0, 0.245), (0.86, 1.72, 0.055), m["bakelite"], root, bevel=0.010)
    box("FrontBumper", (0.0, -1.00, 0.305), (1.16, 0.07, 0.155), m["steel_dark"], root, bevel=0.018)
    box("RearBumper", (0.0, 1.00, 0.305), (1.16, 0.07, 0.155), m["steel_dark"], root, bevel=0.018)
    for axle in (-0.63, 0.63):
        cylinder(f"AxleBeam_{axle}", (0.0, axle, 0.217), 0.036, 1.06, m["bakelite"], root, sides=10, axis="X")

    # Side wheel fenders & diagonal hazard stripe rails between wheels
    for side in (-1, 1):
        for axle in (-0.63, 0.63):
            # Subtle flared fender eyebrow over each wheel
            box(f"FenderLip_{side}_{axle}", (side * 0.56, axle, 0.445), (0.14, 0.48, 0.030),
                m["steel_dark"], root, bevel=0.008)
        # Hazard stripe panel spanning between the front and rear wheels
        box(f"HazardBacking_{side}", (side * 0.565, 0.0, 0.31), (0.022, 0.74, 0.105), m["steel_dark"], root, bevel=0.004)
        hx = side * 0.578
        if side > 0:
            _uv_quad("HazardRail_R", (hx, -0.36, 0.262), (hx, 0.36, 0.262),
                     (hx, 0.36, 0.358), (hx, -0.36, 0.358), m["hazard"], root, uv_rect=(0.0, 0.0, 2.4, 0.32))
        else:
            _uv_quad("HazardRail_L", (hx, 0.36, 0.262), (hx, -0.36, 0.262),
                     (hx, -0.36, 0.358), (hx, 0.36, 0.358), m["hazard"], root, uv_rect=(0.0, 0.0, 2.4, 0.32))

        # Rear marker tail lights
        box(f"TailHousing_{side}", (side * 0.41, 1.028, 0.335), (0.155, 0.022, 0.068), m["bakelite"], root, bevel=0.004)
        box(f"TailLens_{side}", (side * 0.41, 1.036, 0.335), (0.132, 0.014, 0.048), m["tail_red"], root, bevel=0.003)

    # 2. Rugged 4x Airfield Wheels
    for side in (-1, 1):
        for axle in (-0.63, 0.63):
            _gpu_wheel(root, m, side * 0.555, axle)

    # 3. A-frame Drawbar & Pintle Tow Ring
    for sx in (-1, 1):
        box(f"TowClevis_{sx}", (sx * 0.39, -1.01, 0.29), (0.065, 0.07, 0.075), m["steel_dark"], root, bevel=0.006)
        tube(f"DrawbarArm_{sx}", [(sx * 0.39, -1.01, 0.29), (sx * 0.03, -1.36, 0.20)], 0.028, m["steel"], root, sides=8)
    tube("DrawbarCrossBrace", [(-0.23, -1.16, 0.25), (0.23, -1.16, 0.25)], 0.022, m["steel"], root, sides=8)
    box("TowRingCollar", (0.0, -1.35, 0.20), (0.095, 0.07, 0.048), m["steel_dark"], root, bevel=0.006)
    tube("TowRing", [
        (-0.045, -1.40, 0.20), (0.0, -1.46, 0.20),
        (0.045, -1.40, 0.20), (0.0, -1.35, 0.20),
    ], 0.015, m["steel"], root, sides=10, closed=True)

    # 4. Main Yellow Canopy Enclosure
    box("EngineCanopy", (0.0, 0.075, 0.775), (1.02, 1.71, 0.84), m["ochre"], root, bevel=0.042)
    # Corner seam trim ribs
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(f"CornerTrim_{sx}_{sy}", (sx * 0.495, 0.075 + sy * 0.835, 0.775),
                (0.036, 0.036, 0.78), m["ochre"], root, bevel=0.008)

    # 5. Dark Gunmetal Steel Roof Cap, Beacon & Exhaust Stack
    box("RoofCap", (0.0, 0.075, 1.215), (1.08, 1.78, 0.064), m["steel_dark"], root, bevel=0.016)
    box("RoofDripSkirt", (0.0, 0.075, 1.180), (1.05, 1.75, 0.022), m["bakelite"], root, bevel=0.005)
    # Transverse structural ribs & perimeter bolts
    for ry in (-0.52, 0.08, 0.68):
        box(f"RoofRib_{ry}", (0.0, ry, 1.250), (1.02, 0.034, 0.014), m["steel_dark"], root, bevel=0.003)
    for sx in (-0.48, 0.48):
        for by in (-0.70, -0.22, 0.28, 0.78):
            cylinder(f"RoofBolt_{sx}_{by}", (sx, by, 1.249), 0.011, 0.010, m["steel"], root, sides=6)

    # Amber rotating warning beacon
    beacon_x, beacon_y = 0.06, -0.28
    cylinder("BeaconBase", (beacon_x, beacon_y, 1.255), 0.052, 0.024, m["steel_dark"], root, sides=16, upper=0.046)
    cylinder("BeaconCore", (beacon_x, beacon_y, 1.292), 0.024, 0.056, m["beacon_core"], root, sides=12, upper=0.020)
    dome = cylinder("BeaconGlass", (beacon_x, beacon_y, 1.300), 0.042, 0.076, m["beacon_glass"], root, sides=16, upper=0.031)
    for poly in dome.data.polygons:
        poly.use_smooth = True

    # Vertical exhaust stack with angled weather flap
    ex_x, ex_y = -0.22, 0.42
    box("ExhaustFlange", (ex_x, ex_y, 1.252), (0.11, 0.11, 0.016), m["steel_dark"], root, bevel=0.003)
    cylinder("ExhaustCollar", (ex_x, ex_y, 1.268), 0.040, 0.024, m["steel"], root, sides=14)
    cylinder("ExhaustPipe", (ex_x, ex_y, 1.365), 0.028, 0.19, m["steel_dark"], root, sides=14)
    box("ExhaustCap", (ex_x, ex_y + 0.008, 1.466), (0.072, 0.088, 0.026), m["steel_dark"], root,
        bevel=0.004, rotation=(math.radians(-18), 0.0, 0.0))

    # 6. Side Service Doors, Hinges, Latches, Louvered Vents & Stenciled Decals
    for side in (-1, 1):
        # Recessed dark door seam outline + raised yellow access door
        box(f"DoorSeam_{side}", (side * 0.508, -0.24, 0.80), (0.014, 0.645, 0.645), m["bakelite"], root, bevel=0.004)
        box(f"AccessDoor_{side}", (side * 0.514, -0.24, 0.80), (0.026, 0.625, 0.625), m["ochre"], root, bevel=0.010)

        # Two sculpted hinges along front door edge
        for hz in (0.64, 0.96):
            _side_hinge(root, m, side, -0.548, hz)

        # Recessed paddle latch on rear edge of door
        box(f"LatchPocket_{side}", (side * 0.526, -0.02, 0.79), (0.016, 0.092, 0.082), m["steel_dark"], root, bevel=0.004)
        box(f"LatchPaddle_{side}", (side * 0.533, -0.01, 0.79), (0.014, 0.056, 0.054), m["steel"], root, bevel=0.003)

        # Louvered intake grille (bezel frame + deep recess + 8 angled louvers)
        vy, vz = 0.44, 0.77
        box(f"VentRecess_{side}", (side * 0.506, vy, vz), (0.022, 0.52, 0.40), m["bakelite"], root)
        box(f"VentFrameTop_{side}", (side * 0.516, vy, vz + 0.205), (0.024, 0.55, 0.026), m["steel_dark"], root, bevel=0.004)
        box(f"VentFrameBot_{side}", (side * 0.516, vy, vz - 0.205), (0.024, 0.55, 0.026), m["steel_dark"], root, bevel=0.004)
        box(f"VentFrameFront_{side}", (side * 0.516, vy - 0.262, vz), (0.024, 0.026, 0.436), m["steel_dark"], root, bevel=0.004)
        box(f"VentFrameRear_{side}", (side * 0.516, vy + 0.262, vz), (0.024, 0.026, 0.436), m["steel_dark"], root, bevel=0.004)
        for row in range(8):
            lz = vz - 0.155 + row * 0.044
            box(f"SideLouver_{side}_{row}", (side * 0.515, vy, lz), (0.024, 0.49, 0.013),
                m["steel_dark"], root, bevel=0.002, rotation=(0.0, math.radians(-26 * side), 0.0))

        # Stenciled decals on outer panel/door
        dx_door = side * 0.529
        dx_body = side * 0.512
        if side > 0:
            _uv_quad("DecalHV_R", (dx_door, -0.49, 0.90), (dx_door, -0.35, 0.90),
                     (dx_door, -0.35, 1.04), (dx_door, -0.49, 1.04), m["decal_hv"], root)
            _uv_quad("DecalLF_R", (dx_body, 0.15, 1.02), (dx_body, 0.35, 1.02),
                     (dx_body, 0.35, 1.12), (dx_body, 0.15, 1.12), m["decal_lf"], root)
            _uv_quad("DecalID_R", (dx_body, 0.14, 0.42), (dx_body, 0.54, 0.42),
                     (dx_body, 0.54, 0.55), (dx_body, 0.14, 0.55), m["decal_id"], root)
        else:
            _uv_quad("DecalHV_L", (dx_door, -0.35, 0.90), (dx_door, -0.49, 0.90),
                     (dx_door, -0.49, 1.04), (dx_door, -0.35, 1.04), m["decal_hv"], root)
            _uv_quad("DecalLF_L", (dx_body, 0.35, 1.02), (dx_body, 0.15, 1.02),
                     (dx_body, 0.15, 1.12), (dx_body, 0.35, 1.12), m["decal_lf"], root)
            _uv_quad("DecalID_L", (dx_body, 0.54, 0.42), (dx_body, 0.14, 0.42),
                     (dx_body, 0.14, 0.55), (dx_body, 0.54, 0.55), m["decal_id"], root)

    # 7. Rear Radiator Grille (+Y)
    box("RearGrilleRecess", (0.0, 0.928, 0.775), (0.76, 0.025, 0.53), m["bakelite"], root)
    box("RearGrilleTop", (0.0, 0.938, 1.045), (0.80, 0.026, 0.026), m["steel_dark"], root, bevel=0.004)
    box("RearGrilleBot", (0.0, 0.938, 0.505), (0.80, 0.026, 0.026), m["steel_dark"], root, bevel=0.004)
    for sx in (-1, 1):
        box(f"RearGrilleSide_{sx}", (sx * 0.388, 0.938, 0.775), (0.026, 0.026, 0.566), m["steel_dark"], root, bevel=0.004)
    for row in range(10):
        box(f"RearLouver_{row}", (0.0, 0.940, 0.552 + row * 0.049), (0.73, 0.026, 0.015),
            m["steel_dark"], root, bevel=0.002, rotation=(math.radians(24), 0.0, 0.0))

    # 8. Front Control Panel (-Y) with Analog Voltmeter, Lamps, E-Stop & Coiled Power Cable
    box("ControlCabinet", (0.0, -0.785, 0.96), (0.58, 0.055, 0.35), m["steel_dark"], root, bevel=0.014)
    box("ControlFaceplate", (0.0, -0.810, 0.96), (0.52, 0.014, 0.29), m["bakelite"], root, bevel=0.004)

    # Analog voltmeter dial
    gx, gz = -0.135, 0.985
    cylinder("GaugeBezel", (gx, -0.818, gz), 0.072, 0.024, m["steel_dark"], root, sides=24, axis="Y")
    cylinder("GaugeRim", (gx, -0.825, gz), 0.065, 0.014, m["steel"], root, sides=24, axis="Y")
    _uv_disc_y("GaugeDialFace", gx, -0.833, gz, 0.058, m["gauge_dial"], root, sides=24)

    # Three indicator lamps (green, amber, red)
    for idx, (lx, mat_lamp) in enumerate((
        (0.04, m["lamp_green"]),
        (0.11, m["lamp_amber"]),
        (0.18, m["lamp_red"]),
    )):
        box(f"LampBezel_{idx}", (lx, -0.818, 1.035), (0.042, 0.016, 0.042), m["steel_dark"], root, bevel=0.003)
        box(f"LampLens_{idx}", (lx, -0.824, 1.035), (0.028, 0.012, 0.028), mat_lamp, root, bevel=0.002)

    # Rotary selector switch & Red E-Stop mushroom button
    cylinder("SelectorBase", (0.02, -0.818, 0.915), 0.026, 0.016, m["steel"], root, sides=12, axis="Y")
    box("SelectorKnob", (0.02, -0.828, 0.915), (0.016, 0.022, 0.036), m["steel_dark"], root,
        bevel=0.003, rotation=(0.0, math.radians(-30), 0.0))

    cylinder("EStopCollar", (0.15, -0.818, 0.915), 0.030, 0.014, m["ochre"], root, sides=14, axis="Y")
    cylinder("EStopButton", (0.15, -0.830, 0.915), 0.022, 0.018, m["estop_red"], root, sides=14, axis="Y")

    # Front output connector sockets
    for cx in (-0.16, 0.0, 0.16):
        cylinder(f"OutputSocket_{cx}", (cx, -0.815, 0.845), 0.024, 0.024, m["steel"], root, sides=12, axis="Y")
        cylinder(f"OutputSocketCore_{cx}", (cx, -0.822, 0.845), 0.015, 0.018, m["bakelite"], root, sides=10, axis="Y")

    # Steel cable hanger bracket & neatly coiled power cable with 3-prong plug
    box("CableHookMount", (0.0, -0.805, 0.69), (0.36, 0.035, 0.07), m["steel_dark"], root, bevel=0.006)
    box("CableSaddle", (0.0, -0.845, 0.675), (0.28, 0.095, 0.028), m["steel_dark"], root, bevel=0.006)
    box("CableStrap", (0.0, -0.875, 0.625), (0.055, 0.095, 0.11), m["steel_dark"], root, bevel=0.004)

    # 3 clean concentric coiled loops + hanging plug lead draped cleanly past front bumper
    cable_pts = []
    for turn in range(3):
        y_off = -0.840 - turn * 0.022
        for step in range(12):
            ang = math.pi + step * math.tau / 12.0
            px = math.cos(ang) * 0.185
            pz = 0.59 + math.sin(ang) * 0.105
            cable_pts.append((px, y_off, pz))
    cable_pts.extend([
        (-0.20, -0.89, 0.50),
        (-0.23, -0.98, 0.425),
        (-0.24, -1.065, 0.365),
        (-0.24, -1.065, 0.295),
    ])
    tube("PowerCableCoil", cable_pts, 0.018, m["rubber"], root, sides=10)

    # Molded 3-prong plug hanging cleanly in front of bumper
    box("PowerPlugBody", (-0.24, -1.065, 0.262), (0.048, 0.042, 0.064), m["charcoal"], root, bevel=0.008)
    for px, py in ((-0.011, -0.008), (0.011, -0.008), (0.0, 0.010)):
        cylinder(f"PlugProng_{px}_{py}", (-0.24 + px, -1.065 + py, 0.218), 0.004, 0.028, m["steel"], root, sides=6)


build_asset(source, build_ground_power_unit)
