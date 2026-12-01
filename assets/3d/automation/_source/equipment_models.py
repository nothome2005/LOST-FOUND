"""Generate cohesive retro-industrial sorting & workshop equipment kits in Blender."""

import math
from pathlib import Path

import bpy
from mathutils import Vector

SURFACES = {}
ROOT = Path(__file__).resolve().parents[4]
TEXTURES = ROOT / "assets" / "textures" / "automation"


def materials():
    for finish_name in ("enamel", "ochre", "steel", "rubber", "bakelite", "ceramic"):
        name = "equipment_" + finish_name
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nodes = mat.node_tree.nodes
        links = mat.node_tree.links
        shader = nodes.get("Principled BSDF")
        for channel, y in (("albedo", 220), ("orm", -40), ("normal", -320)):
            image = nodes.new("ShaderNodeTexImage")
            image.image = bpy.data.images.load(str(TEXTURES / f"{name}_{channel}.png"), check_existing=True)
            image.location = (-620, y)
            if channel == "albedo":
                links.new(image.outputs["Color"], shader.inputs["Base Color"])
            else:
                image.image.colorspace_settings.name = "Non-Color"
                if channel == "normal":
                    normal = nodes.new("ShaderNodeNormalMap")
                    normal.inputs["Strength"].default_value = 0.42
                    links.new(image.outputs["Color"], normal.inputs["Color"])
                    links.new(normal.outputs["Normal"], shader.inputs["Normal"])
                else:
                    separate = nodes.new("ShaderNodeSeparateColor")
                    links.new(image.outputs["Color"], separate.inputs["Color"])
                    links.new(separate.outputs["Green"], shader.inputs["Roughness"])
                    links.new(separate.outputs["Blue"], shader.inputs["Metallic"])
                    settings = bpy.data.node_groups.get("glTF Material Output")
                    if settings is None:
                        settings = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
                        settings.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
                    output = nodes.new("ShaderNodeGroup")
                    output.node_tree = settings
                    links.new(separate.outputs["Red"], output.inputs["Occlusion"])
        SURFACES[finish_name] = mat

    for finish_name, rgb in (
        ("amber", (1.0, 0.36, 0.03)),
        ("red", (0.82, 0.03, 0.02)),
        ("green", (0.06, 0.84, 0.24)),
        ("violet", (0.42, 0.12, 0.96)),
        ("mark", (0.82, 0.77, 0.60)),
    ):
        mat = bpy.data.materials.new(finish_name)
        mat.diffuse_color = (*rgb, 1.0)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = mat.diffuse_color
        shader.inputs["Emission Color"].default_value = mat.diffuse_color
        shader.inputs["Emission Strength"].default_value = 0.05 if finish_name == "mark" else 1.4
        SURFACES[finish_name] = mat


def apply_finish(obj, name, material, bevel=0.0, segments=1):
    obj.name = name
    obj.data.materials.append(SURFACES[material])
    if bevel > 0.0:
        mod = obj.modifiers.new("Chamfer", "BEVEL")
        mod.width = bevel
        mod.segments = segments
        mod.limit_method = "ANGLE"
    return obj


def box(name, at, size, material, bevel=0.005, rotation=(0, 0, 0), segments=1):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=at, rotation=rotation)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return apply_finish(obj, name, material, bevel, segments)


def drum(name, at, radius, depth, material, axis="Z", vertices=20, bevel=None):
    rotate = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=at, rotation=rotate[axis])
    obj = bpy.context.object
    for polygon in obj.data.polygons:
        polygon.use_smooth = len(polygon.vertices) == 4
    chamfer = min(radius * 0.08, depth * 0.08, 0.006) if bevel is None else bevel
    return apply_finish(obj, name, material, chamfer, 1)


def cone(name, at, r1, r2, depth, material, axis="Z", vertices=20):
    rotate = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices, radius1=r1, radius2=r2, depth=depth, location=at, rotation=rotate[axis]
    )
    obj = bpy.context.object
    for polygon in obj.data.polygons:
        polygon.use_smooth = len(polygon.vertices) == 4
    return apply_finish(obj, name, material, 0.003, 1)


def rod(name, start, end, radius, material="steel", vertices=14):
    a, b = Vector(start), Vector(end)
    delta = b - a
    if delta.length < 1e-4:
        return drum(name, a, radius, radius, material, vertices=vertices)
    result = drum(name, (a + b) * 0.5, radius, delta.length, material, vertices=vertices, bevel=0.002)
    result.rotation_euler = delta.to_track_quat("Z", "Y").to_euler()
    return result


def elbow_pipe(name, points, radius, material="steel", bevel_res=3, res_u=12):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = res_u
    curve.bevel_depth = radius
    curve.bevel_resolution = bevel_res
    curve.use_fill_caps = True
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for pt, pos in zip(spline.bezier_points, points):
        pt.co = pos
        pt.handle_left_type = "AUTO"
        pt.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    curve.materials.append(SURFACES[material])
    return obj


def label(body, at, size=0.045, face=False, rot_z=0.0):
    rot = (math.pi / 2, 0, rot_z) if face else (0, 0, rot_z)
    bpy.ops.object.text_add(location=at, rotation=rot)
    obj = bpy.context.object
    obj.data.body = body
    obj.data.align_x = "CENTER"
    obj.data.size = size
    obj.data.extrude = 0.0005
    bpy.ops.object.convert(target="MESH")
    return apply_finish(bpy.context.object, "Stencil", "mark")


def bolts(z, points, radius=0.012, axis="Z"):
    for pt in points:
        pos = (pt[0], pt[1], z) if len(pt) == 2 else pt
        drum("HexFastener", pos, radius, radius * 0.6, "steel", axis=axis, vertices=6, bevel=0.001)


def floor_leg(at, height, leg_w=0.068, foot_w=0.14, mat="enamel"):
    x, y = at
    box("LegColumn", (x, y, height * 0.5), (leg_w, leg_w, height), mat, 0.004)
    box("AnchorPlate", (x, y, 0.010), (foot_w, foot_w, 0.020), "steel", 0.003)
    box("RubberPad", (x, y, 0.002), (foot_w * 1.04, foot_w * 1.04, 0.004), "rubber", 0.001)
    off = foot_w * 0.34
    bolts(0.023, [(x - off, y - off), (x + off, y - off), (x - off, y + off), (x + off, y + off)], 0.009)


def flange_collar(name, at, outer_r, length, axis="Z", mat="steel", bolt_count=6):
    drum(name, at, outer_r, length, mat, axis=axis, vertices=20, bevel=0.003)
    ring_r = outer_r * 0.80
    for i in range(bolt_count):
        ang = i * math.tau / bolt_count
        if axis == "X":
            p = (at[0], at[1] + ring_r * math.cos(ang), at[2] + ring_r * math.sin(ang))
        elif axis == "Y":
            p = (at[0] + ring_r * math.cos(ang), at[1], at[2] + ring_r * math.sin(ang))
        else:
            p = (at[0] + ring_r * math.cos(ang), at[1] + ring_r * math.sin(ang), at[2])
        drum("FlangeBolt", p, 0.009, length + 0.012, "steel", axis=axis, vertices=6, bevel=0.001)


def gauge_dial(at, radius=0.036, axis="Y"):
    drum("GaugeBezel", at, radius, 0.020, "steel", axis=axis, vertices=20, bevel=0.002)
    off = -0.008 if axis == "Y" else 0.008
    face_at = (at[0], at[1] + off, at[2]) if axis == "Y" else (at[0] + off, at[1], at[2])
    drum("GaugeFace", face_at, radius * 0.78, 0.008, "ceramic", axis=axis, vertices=18, bevel=0.001)
    n_at = (at[0] + 0.006, at[1] + off * 1.35, at[2] + 0.005) if axis == "Y" else (at[0] + off * 1.35, at[1] + 0.006, at[2] + 0.005)
    box("GaugeNeedle", n_at, (0.004, 0.004, radius * 0.62) if axis == "Y" else (0.004, 0.004, radius * 0.62), "red", 0.001, (0, 0.5, 0))


def pivot(name, at, parts):
    joint = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(joint)
    joint.location = at
    bpy.context.view_layer.update()
    for part in parts:
        pose = part.matrix_world.copy()
        part.parent = joint
        part.matrix_world = pose
    return joint


def chassis(width, depth, height, color="enamel"):
    box("LowerChassis", (0, 0, height * 0.42), (width, depth, height * 0.76), color, 0.008)
    box("PerimeterFlange", (0, 0, height * 0.84), (width * 1.03, depth * 1.03, height * 0.14), "steel", 0.005)
    for x in (-width * 0.42, width * 0.42):
        for y in (-depth * 0.40, depth * 0.40):
            box("IsolatorFoot", (x, y, height * 0.04), (width * 0.14, depth * 0.14, height * 0.08), "rubber", 0.003)
    bolts(height * 0.92, [(x, y) for x in (-width * 0.44, width * 0.44) for y in (-depth * 0.44, depth * 0.44)], 0.011)


def hose(start, end, radius, mat="rubber"):
    a, b = Vector(start), Vector(end)
    rod("ArmoredHose", start, end, radius, mat, vertices=16)
    direction = (b - a).to_track_quat("Z", "Y").to_euler()
    steps = max(2, int((b - a).length / (radius * 0.30)))
    for i in range(steps + 1):
        obj = drum("HoseRib", a.lerp(b, i / steps), radius * 1.12, radius * 0.14, mat, vertices=16, bevel=0.001)
        obj.rotation_euler = direction


# ---------------------------------------------------------------------------
# 1. BAGGAGE TURTLE & CHARGING STATION (Heavy 1980s AGV Carrier)
# ---------------------------------------------------------------------------

def turtle():
    # Crisp armored lower hull (1 unit = 1m, scaled 0.69 in scene)
    box("MainHull", (0, 0, 0.19), (0.94, 1.16, 0.24), "ochre", 0.008)
    box("BellySkid", (0, 0, 0.07), (0.86, 1.08, 0.05), "steel", 0.004)
    box("DeckFrame", (0, -0.03, 0.35), (0.98, 1.10, 0.09), "enamel", 0.006)
    box("RearBumper", (0, -0.62, 0.18), (0.96, 0.08, 0.12), "steel", 0.005)
    for x in (-0.30, 0.30):
        box("RearTowLoop", (x, -0.68, 0.18), (0.08, 0.05, 0.06), "ochre", 0.003)
        drum("HeadlampHousing", (x, 0.59, 0.27), 0.042, 0.04, "steel", "Y", 16, 0.003)
        drum("HeadlampLens", (x, 0.615, 0.27), 0.030, 0.016, "amber", "Y", 14, 0.002)

    # Recessed battery access + rear charge contacts (align with ChargingStation prongs!)
    box("BatteryHatch", (0, -0.585, 0.28), (0.54, 0.025, 0.14), "enamel", 0.004)
    for x in (-0.12, 0.12):
        drum("ChargePad", (x, -0.605, 0.24), 0.032, 0.018, "steel", "Y", 16, 0.002)
    for i in range(5):
        box("VentSlot", ((i - 2) * 0.065, -0.60, 0.31), (0.024, 0.010, 0.042), "rubber", 0.002)

    # Caterpillar track assemblies
    top_treads = []
    bottom_treads = []
    for x in (-0.54, 0.54):
        box("TrackSideBeam", (x, 0, 0.17), (0.14, 1.12, 0.12), "enamel", 0.005)
        box("TrackBeltLoop", (x, 0, 0.17), (0.20, 1.28, 0.27), "rubber", 0.016)
        for y in (-0.52, -0.26, 0, 0.26, 0.52):
            is_drive = abs(y) > 0.45
            drum("BogieWheel", (x * 1.16, y, 0.17), 0.115 if is_drive else 0.092, 0.048, "steel", "X", 16)
            drum("WheelHub", (x * 1.21, y, 0.17), 0.048, 0.024, "ochre" if is_drive else "enamel", "X", 10)
        for i in range(15):
            y = (i - 7) * 0.079
            top_treads.append(box("TreadCleatTop", (x, y, 0.312), (0.215, 0.026, 0.018), "rubber", 0.003))
            bottom_treads.append(box("TreadCleatBot", (x, y, 0.028), (0.215, 0.026, 0.018), "rubber", 0.003))
    pivot("UpperTreads", (0, 0, 0), top_treads)
    pivot("LowerTreads", (0, 0, 0), bottom_treads)

    # Cargo deck & side retention rails (deck top Z = 0.55 -> *0.69 = 0.38m)
    box("CargoDeck", (0, -0.04, 0.46), (0.88, 1.00, 0.14), "enamel", 0.006)
    for y in (-0.36, -0.21, -0.06, 0.09, 0.24, 0.39):
        box("GripRib", (0, y, 0.538), (0.72, 0.036, 0.020), "rubber", 0.004)
    for x in (-0.43, 0.43):
        box("CargoSideRail", (x, -0.04, 0.575), (0.045, 0.96, 0.09), "ochre", 0.004)
    box("CargoBackstop", (0, -0.51, 0.575), (0.86, 0.045, 0.09), "ochre", 0.004)

    # Articulated front scoop forks
    scoop = []
    for x in (-0.34, 0.34):
        scoop.append(box("ScoopArm", (x, 0.56, 0.22), (0.055, 0.44, 0.055), "steel", 0.004, (-0.52, 0, 0)))
    scoop.append(box("ScoopBlade", (0, 0.74, 0.085), (0.76, 0.18, 0.038), "steel", 0.004))
    scoop.append(box("ScoopRubberEdge", (0, 0.83, 0.078), (0.76, 0.028, 0.026), "rubber", 0.003))
    pivot("Scoop", (0, 0.39, 0.36), scoop)

    # Caged amber strobe beacon
    drum("BeaconBase", (0.28, -0.44, 0.555), 0.072, 0.032, "steel", "Z", 16)
    drum("BeaconLens", (0.28, -0.44, 0.612), 0.052, 0.088, "amber", "Z", 16)
    drum("BeaconCap", (0.28, -0.44, 0.662), 0.056, 0.014, "enamel", "Z", 16)
    for i in range(4):
        ang = i * math.pi / 2 + 0.4
        rod("BeaconCage", (0.28 + 0.062 * math.cos(ang), -0.44 + 0.062 * math.sin(ang), 0.56),
            (0.28 + 0.062 * math.cos(ang), -0.44 + 0.062 * math.sin(ang), 0.66), 0.005, "steel", 8)
    box("TagPlate", (-0.22, -0.34, 0.535), (0.24, 0.12, 0.008), "enamel", 0.002)
    label("T-01", (-0.22, -0.36, 0.541), 0.075)


def station():
    # Compact dock (depth 0.46m) clear of ShelvingRack
    box("DockBasePlate", (0, 0.04, 0.025), (0.94, 0.48, 0.050), "steel", 0.005)
    box("DockApron", (0, 0.24, 0.018), (0.86, 0.18, 0.034), "rubber", 0.004)
    for x in (-0.36, 0.36):
        box("WheelGuideRail", (x, 0.10, 0.078), (0.062, 0.40, 0.072), "ochre", 0.004)
    box("RectifierCabinet", (0, -0.14, 0.36), (0.74, 0.22, 0.62), "enamel", 0.008)
    box("CabinetTopCap", (0, -0.14, 0.685), (0.78, 0.25, 0.040), "ochre", 0.005)
    box("ContactHood", (0, -0.01, 0.21), (0.48, 0.08, 0.16), "rubber", 0.004)
    for x in (-0.09, 0.09):
        drum("SpringProng", (x, 0.045, 0.20), 0.022, 0.065, "steel", "Y", 14)
    box("FacePlate", (0, -0.025, 0.49), (0.58, 0.018, 0.16), "steel", 0.003)
    drum("ChargeLampBezel", (-0.20, -0.012, 0.49), 0.034, 0.020, "enamel", "Y", 16)
    drum("ChargeLamp", (-0.20, -0.002, 0.49), 0.022, 0.016, "green", "Y", 14)
    gauge_dial((0.20, -0.022, 0.49), 0.032, "Y")
    lbl = label("T-01 DOCK", (0.02, -0.010, 0.475), 0.048, True, rot_z=math.pi)
    bolts(0.055, [(-0.42, -0.18), (0.42, -0.18), (-0.42, 0.24), (0.42, 0.24)], 0.011)


# ---------------------------------------------------------------------------
# 2. SORTING CONVEYOR & MODULAR ADAPTERS
# ---------------------------------------------------------------------------

def conveyor():
    # Base chassis: length 4.10m (Y in [-2.05, +2.05]), belt top Z = 0.755, slats Z = 0.768
    for x in (-0.475, 0.475):
        box("SideChannel", (x, 0, 0.67), (0.072, 4.10, 0.17), "enamel", 0.005)
        box("BottomFlange", (x * 0.96, 0, 0.585), (0.095, 4.08, 0.026), "steel", 0.003)
        for y in (-1.70, 0.0, 1.70):
            floor_leg((x, y), 0.60, 0.068, 0.16, "enamel")
            box("LegGusset", (x * 0.90, y, 0.50), (0.14, 0.07, 0.18), "steel", 0.004)
    for y in (-1.70, 0.0, 1.70):
        box("CrossTie", (0, y, 0.22), (0.90, 0.056, 0.056), "steel", 0.004)
        box("BedCrossMember", (0, y, 0.63), (0.90, 0.068, 0.072), "steel", 0.004)

    # Belt bed + animated cleats
    box("BeltBedPlate", (0, 0, 0.685), (0.86, 3.98, 0.045), "steel", 0.003)
    box("EndlessBelt", (0, 0, 0.728), (0.84, 3.98, 0.054), "rubber", 0.006)
    slats = [box("BeltSlat", (0, (i - 17.5) * 0.106, 0.761), (0.82, 0.018, 0.014), "rubber", 0.002) for i in range(36)]
    pivot("BeltSlats", (0, 0, 0), slats)

    for y in (-1.99, 1.99):
        drum("EndRoller", (0, y, 0.718), 0.058, 0.88, "steel", "X", 20)
        drum("BearingBlock", (-0.51, y, 0.718), 0.036, 0.045, "ochre", "X", 12)
        drum("BearingBlock", (0.51, y, 0.718), 0.036, 0.045, "ochre", "X", 12)

    # Left rail: continuous full length
    box("LeftRubRail", (-0.475, 0, 0.795), (0.046, 4.04, 0.082), "steel", 0.004)
    box("LeftRailCap", (-0.475, 0, 0.842), (0.052, 4.04, 0.018), "ochre", 0.003)

    # Right rail: stops at Y = +1.05 (leaving Y in [+1.05, +2.05] modular for Diverter vs Solid Rail!)
    box("RightRubRailMain", (0.475, -0.50, 0.795), (0.046, 3.04, 0.082), "steel", 0.004)
    box("RightRailCapMain", (0.475, -0.50, 0.842), (0.052, 3.04, 0.018), "ochre", 0.003)

    # Under-belt compact base drive unit (tucked cleanly under frame, not sticking out!)
    box("BaseDriveGearbox", (-0.32, -1.62, 0.51), (0.28, 0.34, 0.18), "enamel", 0.006)
    drum("BaseDriveDrum", (0, -1.62, 0.55), 0.068, 0.82, "steel", "X", 18)

    # Coupling pads for modular Motor (left rear) and Flipper (left front)
    box("MotorMountPad", (-0.52, -1.59, 0.67), (0.03, 0.28, 0.14), "steel", 0.003)
    box("FlipperMountPad", (-0.52, 1.56, 0.67), (0.03, 0.44, 0.14), "steel", 0.003)
    box("PlacardPlate", (0.52, -0.25, 0.67), (0.012, 0.42, 0.10), "enamel", 0.002)
    lbl = label("SORT / 01", (0.528, -0.25, 0.655), 0.052, True, rot_z=math.pi / 2)


def conveyor_entry_manual():
    # Manual loading flared steel apron at Y = -2.05
    box("EntryBumper", (0, -2.09, 0.71), (0.98, 0.08, 0.10), "ochre", 0.005)
    box("EntryLoadingLip", (0, -2.14, 0.745), (0.86, 0.12, 0.028), "steel", 0.004, (-0.22, 0, 0))
    for x in (-0.46, 0.46):
        box("EntryCornerGuide", (x, -2.10, 0.80), (0.05, 0.14, 0.09), "steel", 0.004)


def conveyor_rail_solid():
    # Solid right exit rail segment (Y in [+1.05, +2.05]) when Flipper is NOT installed
    box("RightRubRailExit", (0.475, 1.54, 0.795), (0.046, 1.00, 0.082), "steel", 0.004)
    box("RightRailCapExit", (0.475, 1.54, 0.842), (0.052, 1.00, 0.018), "ochre", 0.003)


def conveyor_diverter_bay():
    # Open diverter cutout + flush side roller apron at X = +0.48..+0.78, Y in [+1.05, +2.05]
    box("DiverterApronDeck", (0.63, 1.55, 0.685), (0.32, 0.96, 0.055), "enamel", 0.005)
    for i in range(5):
        y = 1.17 + i * 0.19
        drum("DiverterRoller", (0.63, y, 0.742), 0.026, 0.28, "steel", "Y", 16, 0.002)
    box("DiverterCheekNear", (0.64, 1.07, 0.795), (0.34, 0.044, 0.088), "ochre", 0.004)
    box("DiverterCheekFar", (0.64, 2.025, 0.795), (0.30, 0.046, 0.088), "ochre", 0.004)
    box("DiverterStopLip", (0.785, 1.55, 0.755), (0.032, 0.98, 0.056), "steel", 0.003)


def conveyor_tray_bridge():
    # Galvanized transition chute connecting Conveyor exit (Y=+2.05) into IntakeTray (Y=+2.20..+2.60)
    box("OutfeedChutePan", (0, 2.28, 0.742), (0.86, 0.46, 0.032), "steel", 0.004, (-0.16, 0, 0))
    for i in range(3):
        y = 2.13 + i * 0.13
        z = 0.768 - i * 0.020
        drum("BridgeRoller", (0, y, z), 0.026, 0.82, "steel", "X", 16, 0.002)
    for x in (-0.45, 0.45):
        box("ChuteSideWall", (x, 2.28, 0.80), (0.042, 0.46, 0.10), "ochre", 0.004, (-0.16, 0, 0))


# ---------------------------------------------------------------------------
# 3. CONVEYOR MOTOR (FastMotor bolted directly to Conveyor left girder)
# ---------------------------------------------------------------------------

def motor():
    # Origin at Conveyor center-X (-1.63), Z = +1.23 -> motor sits at X = -0.78 bolted to conveyor at X = -0.48
    floor_leg((-0.78, 0.0), 0.42, 0.072, 0.22, "enamel")
    box("MotorBasePlate", (-0.75, 0.0, 0.44), (0.36, 0.42, 0.042), "steel", 0.004)
    box("ConveyorBracket", (-0.56, 0.0, 0.65), (0.16, 0.28, 0.08), "steel", 0.004)

    # Heavy finned industrial motor body
    drum("MotorStator", (-0.76, 0.0, 0.59), 0.135, 0.34, "ochre", "Y", 22)
    for i in range(9):
        drum("CoolingFin", (-0.76, (i - 4) * 0.034, 0.59), 0.148, 0.012, "enamel", "Y", 22, 0.002)
    drum("FanShroud", (-0.76, -0.20, 0.59), 0.138, 0.08, "enamel", "Y", 22)
    box("JunctionBox", (-0.90, 0.04, 0.66), (0.09, 0.14, 0.12), "bakelite", 0.004)
    gauge_dial((-0.95, 0.04, 0.66), 0.028, "X")

    # Drive belt guard + shaft coupling physically bridging into Conveyor side girder (X = -0.48)
    box("BeltGuardHousing", (-0.61, 0.18, 0.64), (0.34, 0.09, 0.20), "enamel", 0.006)
    drum("DrivePulleyGuard", (-0.76, 0.18, 0.59), 0.095, 0.10, "ochre", "Y", 18)
    drum("DrivenPulleyGuard", (-0.49, 0.18, 0.69), 0.078, 0.10, "ochre", "Y", 18)
    drum("CouplingShaft", (-0.46, 0.18, 0.69), 0.036, 0.10, "steel", "X", 14)


# ---------------------------------------------------------------------------
# 4. CONVEYOR ANALYZER (Industrial X-Ray Scanner Arch clamped to Conveyor)
# ---------------------------------------------------------------------------

def scanner():
    for x in (-0.56, 0.56):
        side = -1 if x < 0 else 1
        # Outer steel outrigger feet + clamped conveyor saddle
        floor_leg((side * 0.64, 0), 0.68, 0.074, 0.18, "enamel")
        box("GirderClamp", (side * 0.54, 0, 0.67), (0.12, 0.34, 0.14), "steel", 0.004)
        box("ScannerPillar", (x, 0, 1.14), (0.16, 0.44, 0.92), "enamel", 0.006)
        box("PillarTrim", (side * 0.645, 0, 1.12), (0.018, 0.34, 0.72), "ochre", 0.003)
        box("OpticalWindow", (side * 0.475, 0, 1.06), (0.024, 0.24, 0.42), "violet", 0.003)
        for z in (0.78, 0.84, 0.90, 0.96):
            box("SideLouver", (side * 0.648, 0, z), (0.016, 0.24, 0.020), "rubber", 0.002)

    # Overhead scanner tunnel & diagnostic header
    box("TunnelArch", (0, 0, 1.66), (1.30, 0.52, 0.24), "enamel", 0.008)
    box("TunnelHoodCap", (0, 0, 1.80), (1.22, 0.46, 0.07), "ochre", 0.006)
    box("TunnelSoffit", (0, 0, 1.53), (0.94, 0.48, 0.035), "steel", 0.003)

    # Rubber lead-curtain strips at both mouths (leaves baggage silhouette clear!)
    for y in (-0.23, 0.23):
        for i in range(7):
            cx = (i - 3) * 0.124
            h = 0.24 if i in (0, 6) else 0.15
            box("LeadCurtain", (cx, y, 1.51 - h * 0.5), (0.114, 0.018, h), "rubber", 0.002)

    # Front readout bezel + hooded Pass / Hold indicators (preserve exact mesh names!)
    for y_face, rot_z in ((-0.268, 0.0), (0.268, math.pi)):
        s = -1 if y_face < 0 else 1
        box("ReadoutPanel", (0, y_face, 1.66), (0.76, 0.032, 0.15), "rubber", 0.004)
        label("BAGGAGE SCAN", (0, y_face + s * 0.019, 1.645), 0.044, True, rot_z)

    for x, node_name in ((-0.28, "PassIndicator"), (0.28, "HoldIndicator")):
        drum("SignalHood", (x, -0.285, 1.66), 0.056, 0.055, "steel", "Y", 18, 0.003)
        drum(node_name, (x, -0.295, 1.66), 0.040, 0.026, "rubber", "Y", 18, 0.002)

    # Side diagnostic cabinet & armored conduit
    box("RelayCabinet", (0.67, 0.04, 1.24), (0.10, 0.30, 0.34), "steel", 0.005)
    elbow_pipe("ScannerConduit", [(0.66, 0.18, 1.40), (0.65, 0.18, 1.65), (0.56, 0.14, 1.72)], 0.018, "rubber")


# ---------------------------------------------------------------------------
# 5. PNEUMATIC FLIPPER (Bolted directly onto Conveyor left girder)
# ---------------------------------------------------------------------------

def flipper():
    # Origin at Conveyor center-X (-1.63), Z = -1.92 -> frame sits at X = -0.78 bolted to Conveyor X = -0.48
    for y in (-0.22, 0.22):
        floor_leg((-0.78, y), 0.64, 0.070, 0.17, "enamel")
    box("FlipperDeck", (-0.74, 0, 0.68), (0.38, 0.56, 0.12), "enamel", 0.006)
    box("ConveyorClampBracket", (-0.51, 0, 0.67), (0.14, 0.50, 0.12), "steel", 0.004)
    box("AirReceiverTank", (-0.82, 0, 0.42), (0.18, 0.42, 0.18), "ochre", 0.008)
    gauge_dial((-0.915, -0.10, 0.44), 0.028, "X")
    box("ValveManifold", (-0.78, 0.16, 0.80), (0.22, 0.16, 0.11), "steel", 0.004)
    drum("CylinderBarrel", (-0.70, 0, 0.86), 0.088, 0.42, "steel", "X", 20)
    for x in (-0.91, -0.49):
        drum("CylinderCap", (x, 0, 0.86), 0.102, 0.042, "ochre", "X", 18)
    for y in (-0.14, 0.14):
        rod("GuideRod", (-0.92, y, 0.79), (-0.46, y, 0.79), 0.018, "steel")

    # Moving mechanism sweeps +X across the belt (keep exact node name "Mechanism")
    moving = [
        drum("PistonRam", (-0.61, 0, 0.86), 0.032, 0.28, "steel", "X", 14),
        box("PusherPaddle", (-0.495, 0, 0.86), (0.048, 0.52, 0.20), "ochre", 0.005),
        box("PusherPad", (-0.462, 0, 0.86), (0.022, 0.48, 0.16), "rubber", 0.004),
    ]
    pivot("Mechanism", (0, 0, 0), moving)
    box("PlacardPlate", (-0.935, 0, 0.68), (0.012, 0.24, 0.075), "enamel", 0.002)
    label("P-09", (-0.943, 0, 0.665), 0.045, True, rot_z=-math.pi / 2)


# ---------------------------------------------------------------------------
# 6. VACUUM OUTLET & GROUND VACUUM (Clamped Pneumatic Feeder System)
# ---------------------------------------------------------------------------

def vacuum_outlet():
    # Origin at (-1.63, 0, +1.69) flush against Conveyor entry; VacuumNozzle is at Godot Z = -0.27 (Blender Y = +0.27)
    for x in (-0.54, 0.54):
        floor_leg((x, 0.24), 0.82, 0.068, 0.16, "enamel")
        box("EntryClampFlange", (x * 0.90, 0.06, 0.68), (0.08, 0.22, 0.14), "steel", 0.004)
    box("PortalCrossbeam", (0, 0.24, 0.92), (1.16, 0.22, 0.12), "enamel", 0.006)

    # Overhead discharge hood centered directly above Conveyor/Entry (Blender Y = +0.27)
    box("DischargeHood", (0, 0.27, 1.18), (0.78, 0.44, 0.34), "ochre", 0.008)
    box("HoodTrimCollar", (0, 0.27, 0.99), (0.82, 0.48, 0.05), "steel", 0.004)
    for i in range(5):
        box("OutletFlap", ((i - 2) * 0.14, 0.05, 0.91), (0.125, 0.018, 0.16), "rubber", 0.002)
    drum("FeedBeaconBezel", (0.32, 0.04, 1.24), 0.036, 0.024, "steel", "Y", 16)
    drum("FeedBeacon", (0.32, 0.028, 1.24), 0.024, 0.016, "amber", "Y", 14)
    label("VAC / IN", (0, 0.045, 1.21), 0.048, True)

    # Corrugated armored delivery duct dropping cleanly into a floor trench manifold on the left
    elbow_pipe("VacuumDeliveryDuct", [
        (-0.36, 0.27, 1.20),
        (-0.68, 0.27, 1.16),
        (-0.78, 0.22, 0.62),
        (-0.78, 0.16, 0.14),
    ], 0.135, "rubber", bevel_res=4, res_u=16)
    flange_collar("HoodDuctFlange", (-0.38, 0.27, 1.20), 0.175, 0.055, "X", "steel", 8)
    flange_collar("FloorDuctCollar", (-0.78, 0.16, 0.05), 0.185, 0.06, "Z", "enamel", 8)
    box("FloorTrenchPlate", (-0.78, 0.16, 0.012), (0.46, 0.46, 0.024), "steel", 0.004)


def vacuum():
    # Heavy airport apron pneumatic blower hopper
    for x in (-0.54, 0.54):
        box("ForkliftSkid", (x, 0, 0.065), (0.18, 1.32, 0.11), "steel", 0.005)
        box("SkidWearPad", (x, 0, 0.012), (0.22, 1.38, 0.024), "rubber", 0.003)
    box("BlowerDeck", (0, 0, 0.24), (1.32, 1.20, 0.26), "enamel", 0.008)
    box("DeckTrimFrame", (0, 0, 0.38), (1.36, 1.24, 0.045), "steel", 0.005)
    box("ServiceDoor", (0, -0.605, 0.24), (0.96, 0.025, 0.20), "ochre", 0.004)
    box("DoorLatch", (0.38, -0.625, 0.24), (0.04, 0.024, 0.06), "steel", 0.002)
    label("VAC / 12", (-0.10, -0.622, 0.22), 0.068, True)
    gauge_dial((0.24, -0.622, 0.24), 0.032, "Y")

    # Flared folded sheet-metal intake hopper
    rings = [(0.36, 0.34, 0.40), (0.62, 0.54, 0.78), (0.62, 0.54, 0.82),
             (0.57, 0.49, 0.82), (0.57, 0.49, 0.785), (0.30, 0.28, 0.42)]
    segs = 8
    verts = []
    for w, d, z in rings:
        c = 0.075
        pts = [(w, -d + c), (w, d - c), (w - c, d), (-w + c, d),
               (-w, d - c), (-w, -d + c), (-w + c, -d), (w - c, -d)]
        verts.extend((x, y, z) for x, y in pts)
    faces = [(j * segs + i, j * segs + (i + 1) % segs,
              (j + 1) * segs + (i + 1) % segs, (j + 1) * segs + i)
             for j in range(len(rings) - 1) for i in range(segs)]
    mesh = bpy.data.meshes.new("HopperFunnel")
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new("HopperMouth", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.smart_project()
    bpy.ops.object.mode_set(mode="OBJECT")
    apply_finish(obj, "HopperMouth", "ochre", 0.004, 1)
    mesh.materials.append(SURFACES["steel"])
    for poly in mesh.polygons:
        poly.material_index = int(poly.index >= segs)

    box("IntakeThroat", (0, 0, 0.415), (0.58, 0.54, 0.045), "rubber", 0.004)
    for x in (-0.22, -0.11, 0, 0.11, 0.22):
        box("SafetyGrateBar", (x, 0, 0.45), (0.022, 0.52, 0.020), "steel", 0.002)

    # Armored outlet pipe diving cleanly into concrete apron port
    flange_collar("CabinetOutletFlange", (0.68, 0.36, 0.24), 0.20, 0.06, "X", "steel", 8)
    elbow_pipe("ApronDuct", [(0.70, 0.36, 0.24), (1.35, 0.52, 0.22), (1.92, 0.68, 0.18), (2.06, 0.74, 0.02)], 0.155, "rubber")
    flange_collar("ApronPortCollar", (2.06, 0.74, 0.035), 0.195, 0.055, "Z", "enamel", 8)
    box("ApronAnchorPlate", (2.06, 0.74, 0.010), (0.48, 0.48, 0.020), "steel", 0.004)
    drum("BlowerReadyLamp", (0.52, -0.618, 0.31), 0.026, 0.018, "amber", "Y", 14)


# ---------------------------------------------------------------------------
# 7. BENCH OPENER (3 GLBs: Manual Workbench Press, Inline Station, Foot Pedal)
# ---------------------------------------------------------------------------

def _opener_bridge_and_head():
    # Shared pneumatic bridge & moving piston head at Z = 0.675 (matches LaserCutter & HydraulicCutters sockets!)
    box("PressBridge", (0, 0, 0.675), (0.98, 0.28, 0.17), "ochre", 0.006)
    box("BridgeTopPlate", (0, 0, 0.768), (0.94, 0.24, 0.020), "steel", 0.003)
    # Machined docking pads for LaserCutter (+0.24, -0.09, 0.675) & HydraulicCutters (-0.26, -0.06, 0.675)
    box("LaserDockPad", (0.24, -0.07, 0.782), (0.24, 0.20, 0.016), "enamel", 0.003)
    box("HydraulicDockPad", (-0.26, -0.05, 0.782), (0.24, 0.20, 0.016), "enamel", 0.003)

    moving = []
    for x in (-0.20, 0.20):
        drum("CylinderBarrel", (x, -0.02, 0.56), 0.062, 0.16, "enamel", "Z", 18)
        drum("CylinderCollar", (x, -0.02, 0.48), 0.070, 0.026, "steel", "Z", 18)
        moving.append(drum("PolishedPiston", (x, -0.02, 0.46), 0.030, 0.12, "steel", "Z", 16))
        moving.append(drum("QuickMount", (x, -0.02, 0.415), 0.064, 0.042, "steel", "Z", 12))
        moving.append(drum("PaddedToolFace", (x, -0.02, 0.388), 0.060, 0.024, "rubber", "Z", 16))
    pivot("Mechanism", (0, 0, 0), moving)

    # Control panel & gauge facing player (Blender -Y = Godot +Z -> toward player at workbench, toward +X/aisle inline)
    box("ControlBox", (0, -0.155, 0.675), (0.38, 0.036, 0.115), "enamel", 0.004)
    label("BENCH PRESS", (0, -0.176, 0.658), 0.040, True)
    gauge_dial((0.30, -0.155, 0.675), 0.034, "Y")
    drum("StartPilot", (-0.30, -0.155, 0.675), 0.022, 0.028, "amber", "Y", 14)


def opener():
    # Manual Workbench Press: origin at tabletop Z = 0
    for x in (-0.42, 0.42):
        box("BenchClampBase", (x, -0.02, 0.022), (0.14, 0.32, 0.044), "steel", 0.004)
        box("ClampJawUnder", (x, -0.08, -0.040), (0.12, 0.14, 0.040), "steel", 0.004)
        box("PressColumn", (x, 0.02, 0.33), (0.10, 0.12, 0.62), "enamel", 0.005)
        box("ColumnGusset", (x, -0.06, 0.11), (0.04, 0.12, 0.14), "steel", 0.003)
    bolts(0.048, [(-0.42, -0.12), (-0.42, 0.10), (0.42, -0.12), (0.42, 0.10)], 0.009)
    _opener_bridge_and_head()


def opener_pedal():
    # Standalone floor foot-pedal for Manual Opener (hidden in inline mode!)
    box("PedalBase", (0, 0, 0.018), (0.22, 0.28, 0.036), "enamel", 0.004)
    box("PedalGuardHood", (0, -0.01, 0.075), (0.20, 0.22, 0.085), "ochre", 0.005)
    box("PedalTreadle", (0, 0.03, 0.052), (0.13, 0.18, 0.026), "rubber", 0.003, (0.22, 0, 0))
    flange_collar("PedalAirFitting", (0, -0.14, 0.040), 0.024, 0.03, "Y", "steel", 4)
    elbow_pipe("PedalHoseStub", [(0, -0.15, 0.040), (0, -0.28, 0.040), (0.04, -0.38, 0.18)], 0.014, "rubber")


def opener_inline():
    # Dedicated Inline Automatic Press Station: origin at Y_world = 0.80 -> floor at Z = -0.80!
    # Pass-through roller bed runs along Blender Y [-0.50, +0.50] (world X [1.05, 2.05])
    # Matching conveyor cross-section: channels/rails at X = ±0.475 (world Z = -1.24 ± 0.475), roller tops at Z = -0.030 (world Y = 0.770)
    for x in (-0.475, 0.475):
        for y in (-0.42, 0.42):
            box("GantryFloorLeg", (x, y, -0.42), (0.068, 0.068, 0.76), "enamel", 0.004)
            box("GantryAnchor", (x, y, -0.790), (0.16, 0.16, 0.020), "steel", 0.003)
            bolts(-0.777, [(x - 0.05, y - 0.05), (x + 0.05, y - 0.05), (x - 0.05, y + 0.05), (x + 0.05, y + 0.05)], 0.009)
        box("BedSideGirder", (x, 0, -0.130), (0.072, 1.00, 0.17), "enamel", 0.005)
        box("BottomFlange", (x * 0.96, 0, -0.215), (0.095, 0.98, 0.026), "steel", 0.003)
        box("LowerBrace", (x, 0, -0.58), (0.052, 0.80, 0.052), "steel", 0.003)

    # Roller deck (roller tops at Z = -0.030 -> world Y = 0.770, matching ArchiveReceiver & Chute!)
    box("RollerSubframe", (0, 0, -0.135), (0.86, 0.98, 0.065), "steel", 0.004)
    for i in range(9):
        y = (i - 4) * 0.108
        drum("PressRoller", (0, y, -0.058), 0.028, 0.84, "steel", "X", 16, 0.002)

    # North wall rail (-X) full height; South (+X) conveyor-facing side has a low-profile side-entry sill!
    box("NorthGuideSkirt", (-0.475, 0, -0.008), (0.046, 0.98, 0.074), "steel", 0.004)
    box("NorthGuideCap", (-0.475, 0, 0.038), (0.052, 0.98, 0.020), "ochre", 0.003)
    for y in (-0.42, 0.42):
        box("SouthEntryCorner", (0.475, y, -0.008), (0.052, 0.14, 0.074), "ochre", 0.004)
    box("SouthEntrySill", (0.495, 0, -0.042), (0.085, 0.72, 0.026), "steel", 0.003)

    # Flanged couplings at upstream (Y = +0.50 -> Chute PressBridge) & downstream (Y = -0.50 -> ArchiveReceiver)
    for y in (-0.50, 0.50):
        box("CouplingFlange", (0, y, -0.110), (0.96, 0.034, 0.16), "steel", 0.003)

    # Upper H-frame columns rising straight out of the outer gantry girders at X = ±0.45
    for x in (-0.44, 0.44):
        box("UpperColumn", (x, 0.02, 0.31), (0.092, 0.13, 0.70), "enamel", 0.005)
        box("ColumnBasePlate", (x, 0.02, -0.025), (0.13, 0.22, 0.036), "steel", 0.003)

    _opener_bridge_and_head()


def laser():
    # Plugs directly onto Opener's LaserDockPad (Z_local = 0 in LaserCutter = 0.675 in Opener; dock pad top is +0.115 above!)
    box("MountPlate", (0, 0, 0.112), (0.22, 0.18, 0.022), "steel", 0.003)
    box("ResonatorBody", (0, 0, 0.195), (0.20, 0.16, 0.145), "enamel", 0.005)
    box("CoolingCap", (0, 0.02, 0.275), (0.17, 0.12, 0.024), "ochre", 0.003)
    drum("CollimatorBarrel", (0, -0.12, 0.185), 0.048, 0.11, "steel", "Y", 16)
    drum("LaserAperture", (0, -0.178, 0.185), 0.024, 0.016, "red", "Y", 14)
    label("LASER", (0, 0.02, 0.290), 0.038)


def hydraulic():
    # Plugs directly onto Opener's HydraulicDockPad
    box("MountPlate", (0, 0, 0.112), (0.22, 0.18, 0.022), "steel", 0.003)
    box("PumpHousing", (0, 0, 0.190), (0.20, 0.16, 0.135), "ochre", 0.005)
    drum("ManifoldBlock", (0, 0, 0.275), 0.062, 0.055, "enamel", "Z", 14)
    for x in (-0.042, 0.042):
        rod("ShearBlade", (x, 0.02, 0.29), (x * 0.40, 0.09, 0.41), 0.018, "steel")
    elbow_pipe("HydraulicLine", [(-0.07, 0.08, 0.18), (-0.11, 0.19, 0.16), (-0.08, 0.24, 0.05)], 0.016, "rubber")


# ---------------------------------------------------------------------------
# 8. CONFISCATOR ARM (Floor-mounted Industrial Pick-and-Place Pedestal)
# ---------------------------------------------------------------------------

def arm():
    # Origin at floor (3.30, 0, 0.22), arm reaches toward Workbench (-X in Godot -> -X in Blender? Wait: rotated in scene!)
    box("FloorAnchorPlate", (0, 0, 0.016), (0.44, 0.44, 0.032), "steel", 0.004)
    bolts(0.036, [(-0.16, -0.16), (0.16, -0.16), (-0.16, 0.16), (0.16, 0.16)], 0.012)
    drum("PedestalColumn", (0, 0, 0.56), 0.115, 1.06, "enamel", "Z", 20)
    drum("ColumnCollar", (0, 0, 0.10), 0.145, 0.12, "ochre", "Z", 18)
    box("ControlCabinet", (0, -0.13, 0.72), (0.20, 0.12, 0.24), "steel", 0.004)
    drum("StatusLED", (0, -0.194, 0.78), 0.020, 0.016, "green", "Y", 12)
    gauge_dial((0, -0.194, 0.70), 0.028, "Y")

    # Turret base at top of pedestal (Z = 1.12)
    drum("TurretSwivel", (0, 0, 1.14), 0.125, 0.10, "steel", "Z", 20)
    fixed = set(bpy.context.scene.objects)

    # Articulated dual-link servo arm reaching out over workbench RearStop!
    j0 = (0, 0, 1.19)
    j1 = (0.04, 0.06, 1.54)
    j2 = (0.34, 0.08, 1.62)
    j3 = (0.50, -0.04, 1.40)
    for a, b in ((j0, j1), (j1, j2), (j2, j3)):
        rod("ArmSegment", a, b, 0.042, "ochre", 16)
        rod("CableConduit", (a[0], a[1] + 0.044, a[2]), (b[0], b[1] + 0.044, b[2]), 0.012, "rubber", 10)
        drum("JointHousing", b, 0.064, 0.088, "steel", "Y", 18)
        drum("ServoCap", (b[0], b[1] - 0.052, b[2]), 0.048, 0.026, "enamel", "Y", 16)

    drum("MagnetHead", (0.50, -0.04, 1.355), 0.070, 0.056, "rubber", "Z", 18)
    moving = list(set(bpy.context.scene.objects) - fixed)
    for jaw_name, x in (("ClawJawLeft", 0.445), ("ClawJawRight", 0.555)):
        finger = box("JawFinger", (x, -0.04, 1.32), (0.028, 0.046, 0.075), "steel", 0.003)
        pad = box("JawPad", (x, -0.04, 1.282), (0.026, 0.040, 0.018), "rubber", 0.002)
        moving.append(pivot(jaw_name, (x, -0.04, 1.36), [finger, pad]))
    pivot("Mechanism", (0, 0, 0), moving)


# ---------------------------------------------------------------------------
# 9. ARCHIVE CHUTE (Floor-Supported Sloped Gravity Roller Chute)
# ---------------------------------------------------------------------------

def chute():
    # Origin at floor (2.65, 0, -1.24), unrotated (0 deg) in scene!
    # Blender -Y (Godot +Z) = Workbench edge at world Z = -0.85 (+0.39 from center)
    # Blender +Y (Godot -Z) = Rear rail at world Z = -1.715 (-0.475 from center, matching InlineOpener & Workshop!)
    # Blender -X (Godot -X) = Discharge outfeed at world X = 2.175 (-0.475 from center)
    # Blender +X (Godot +X) = Outer East wall rail (+0.475)
    for x in (-0.40, 0.40):
        for y in (-0.34, 0.40):
            floor_leg((x, y), 0.60, 0.068, 0.15, "enamel")
        box("LegTieX", (x, 0.03, 0.22), (0.052, 0.74, 0.052), "steel", 0.003)
    for y in (-0.34, 0.40):
        box("LegTieY", (0, y, 0.22), (0.78, 0.052, 0.052), "steel", 0.003)

    # Main chassis box matching conveyor channel height (0.585..0.755)
    for y in (-0.39, 0.475):
        pass
    box("ChuteRearChannel", (0, 0.475, 0.67), (0.95, 0.072, 0.17), "enamel", 0.005)
    box("ChuteRearSkirt", (0, 0.475, 0.792), (0.95, 0.046, 0.074), "steel", 0.004)
    box("ChuteRearCap", (0, 0.475, 0.838), (0.95, 0.052, 0.020), "ochre", 0.003)

    box("ChuteEastChannel", (0.475, 0.04, 0.67), (0.072, 0.94, 0.17), "enamel", 0.005)
    box("ChuteEastSkirt", (0.475, 0.04, 0.792), (0.046, 0.94, 0.074), "steel", 0.004)
    box("ChuteEastCap", (0.475, 0.04, 0.838), (0.052, 0.94, 0.020), "ochre", 0.003)

    # Diagonal deflector cheek guiding workbench-fed bags cleanly toward West (-X) discharge
    box("CornerDeflector", (0.28, 0.28, 0.80), (0.42, 0.048, 0.10), "ochre", 0.004, (0, 0, -math.pi / 4))

    # Tray pan + West-bound powered rollers (roller tops at Z = 0.770, matching Press & Receiver!)
    box("ChutePan", (0, 0.02, 0.680), (0.88, 0.88, 0.050), "steel", 0.004)
    for i in range(8):
        x = (i - 3.5) * 0.108
        drum("ChuteRoller", (x, 0.0, 0.742), 0.028, 0.84, "steel", "Y", 16, 0.002)

    # Flared intake fascia facing Workbench (Blender -Y = world +Z)
    box("SouthFrameLeft", (-0.46, -0.44, 0.67), (0.04, 0.12, 0.17), "enamel", 0.004)
    box("WorkbenchIntakeLip", (0.0, -0.41, 0.795), (0.86, 0.10, 0.032), "steel", 0.004, (-0.18, 0, 0))
    box("FrontFascia", (0, -0.42, 0.67), (0.94, 0.06, 0.17), "enamel", 0.004)
    label("ARCHIVE / 02", (0, -0.454, 0.655), 0.048, True)
    # West discharge flange facing -X_world at X = -0.475
    box("DischargeFlange", (-0.475, 0, 0.69), (0.036, 0.96, 0.16), "steel", 0.003)
    for y in (-0.475, 0.475):
        box("WestStubCap", (-0.46, y, 0.838), (0.06, 0.052, 0.020), "ochre", 0.003)


# ---------------------------------------------------------------------------
# 10. MANUAL REVIEW RACK (Replaces green intake_tray + Label3D)
# ---------------------------------------------------------------------------

def chute_press_bridge():
    # Straight powered bridge from Chute West flange (X=-0.475 -> world 2.175) to InlineOpener East (X=-0.60 -> world 2.05)
    for y in (-0.475, 0.475):
        box("BridgeChannel", (-0.538, y, 0.67), (0.135, 0.072, 0.17), "enamel", 0.004)
        box("BridgeSkirt", (-0.538, y, 0.792), (0.135, 0.046, 0.074), "steel", 0.003)
        box("BridgeCap", (-0.538, y, 0.838), (0.135, 0.052, 0.020), "ochre", 0.003)
    box("BridgePan", (-0.538, 0, 0.680), (0.135, 0.88, 0.050), "steel", 0.003)
    drum("CouplingRoller", (-0.538, 0, 0.742), 0.028, 0.84, "steel", "Y", 16, 0.002)


def review_rack():
    for x in (-0.36, 0.36):
        for y in (-0.30, 0.30):
            floor_leg((x, y), 0.76, 0.060, 0.14, "enamel")
        box("RackSideRail", (x, 0, 0.84), (0.048, 0.68, 0.14), "ochre", 0.004)
    box("RackDeck", (0, 0, 0.785), (0.72, 0.68, 0.045), "enamel", 0.005)
    box("RackMat", (0, 0, 0.815), (0.66, 0.62, 0.020), "rubber", 0.003)
    box("BackStop", (0, 0.32, 0.86), (0.72, 0.045, 0.12), "steel", 0.004)
    box("FrontLip", (0, -0.32, 0.83), (0.72, 0.040, 0.06), "steel", 0.004)
    # Overhead stenciled sign frame (no floating Godot Label3D needed!)
    for x in (-0.32, 0.32):
        box("SignPost", (x, 0.32, 1.02), (0.036, 0.036, 0.32), "steel", 0.003)
    box("SignPlate", (0, 0.32, 1.15), (0.70, 0.032, 0.13), "enamel", 0.004)
    box("SignTrim", (0, 0.32, 1.22), (0.72, 0.040, 0.022), "ochre", 0.003)
    label("MANUAL REVIEW", (0, 0.298, 1.135), 0.044, True)


# ---------------------------------------------------------------------------
# 11. AMENITIES (Coffee Maker + Stand, Tape Deck, Cassette Set, Desk Fan)
# ---------------------------------------------------------------------------

def coffee_maker():
    # Includes matching steel floor-standing service caddy (Z = 0..0.82) so it sits cleanly beside Workbench!
    for x in (-0.17, 0.17):
        for y in (-0.17, 0.17):
            floor_leg((x, y), 0.80, 0.038, 0.08, "enamel")
    box("CaddyLowerShelf", (0, 0, 0.26), (0.36, 0.36, 0.024), "steel", 0.003)
    box("CaddyTopDeck", (0, 0, 0.81), (0.40, 0.40, 0.032), "steel", 0.004)
    box("CaddyRim", (0, 0.19, 0.845), (0.40, 0.022, 0.045), "ochre", 0.003)

    # Retro industrial drip coffee brewer sitting squarely on CaddyTopDeck (Z = 0.826)
    z0 = 0.826
    box("BrewerBase", (0, 0, z0 + 0.038), (0.30, 0.29, 0.076), "bakelite", 0.005)
    box("Hotplate", (0, -0.055, z0 + 0.080), (0.14, 0.14, 0.010), "steel", 0.002)
    box("WaterTank", (0, 0.085, z0 + 0.20), (0.26, 0.12, 0.26), "enamel", 0.006)
    box("BrewHead", (0, -0.02, z0 + 0.35), (0.28, 0.26, 0.095), "bakelite", 0.005)
    drum("BrewNozzle", (0, -0.06, z0 + 0.28), 0.022, 0.065, "steel", "Z", 14)
    drum("CeramicMug", (0, -0.06, z0 + 0.132), 0.052, 0.095, "ceramic", "Z", 18)
    drum("CoffeeSurface", (0, -0.06, z0 + 0.178), 0.044, 0.004, "bakelite", "Z", 16)
    drum("PowerSwitch", (0.09, -0.152, z0 + 0.36), 0.016, 0.018, "amber", "Y", 12)
    # Spare ceramic mug on lower shelf
    drum("SpareMug", (-0.07, -0.04, 0.315), 0.044, 0.085, "ceramic", "Z", 16)


def tape_deck():
    # Compact 1980s retro-industrial radio-cassette boombox (0.36m x 0.21m x 0.14m + handle/antenna)
    # 1. Feet & chassis
    for x in (-0.145, 0.145):
        for y in (-0.076, 0.078):
            drum("RubberFoot", (x, y, 0.004), 0.014, 0.008, "rubber", "Z", 14, 0.001)
    box("LowerPlinth", (0, 0.002, 0.013), (0.348, 0.200, 0.012), "steel", 0.003)
    box("DeckChassis", (0, 0.002, 0.072), (0.360, 0.206, 0.118), "bakelite", 0.006, segments=2)
    box("TopDeck", (0, 0.002, 0.133), (0.346, 0.190, 0.010), "enamel", 0.003)
    for x in (-0.181, 0.181):
        box("SideGuard", (x, 0.002, 0.072), (0.008, 0.184, 0.102), "ochre", 0.002)
        for rz in (0.050, 0.072, 0.094):
            box("SideRib", (x + (0.003 if x > 0 else -0.003), 0.002, rz), (0.003, 0.140, 0.006), "bakelite", 0.001)

    # 2. Rear heatsink, spec plate & power socket
    for i in range(6):
        box("HeatsinkFin", (-0.125 + i * 0.016, 0.106, 0.072), (0.005, 0.010, 0.076), "steel", 0.001)
    box("SpecPlate", (0.025, 0.106, 0.074), (0.088, 0.004, 0.052), "steel", 0.001)
    bolts(
        0.1095,
        [(0.025 + dx, 0.1095, 0.074 + dz) for dx in (-0.036, 0.036) for dz in (-0.018, 0.018)],
        0.0028,
        axis="Y",
    )
    box("PowerSocket", (0.122, 0.106, 0.038), (0.030, 0.008, 0.020), "rubber", 0.002)
    for px in (0.116, 0.128):
        drum("PowerPin", (px, 0.109, 0.038), 0.0022, 0.010, "steel", "Y", 8, 0.0005)

    # 3. Brushed steel front faceplate & corner fasteners
    box("FacePanel", (0, -0.104, 0.072), (0.344, 0.012, 0.106), "steel", 0.003)
    bolts(
        -0.111,
        [(x, -0.111, z) for x in (-0.162, 0.162) for z in (0.028, 0.116)],
        0.0035,
        axis="Y",
    )

    # 4. Left & right recessed speakers with cones, dust caps, bezels & grilles
    for x in (-0.114, 0.114):
        drum("SpeakerRim", (x, -0.112, 0.064), 0.046, 0.008, "steel", "Y", 24, 0.002)
        drum("SpeakerRecess", (x, -0.113, 0.064), 0.041, 0.007, "rubber", "Y", 24, 0.001)
        cone("SpeakerCone", (x, -0.113, 0.064), 0.013, 0.038, 0.009, "bakelite", "Y", 24)
        drum("DustCap", (x, -0.116, 0.064), 0.013, 0.006, "steel", "Y", 16, 0.002)
        for i in range(5):
            span = 0.064 if abs(i - 2) < 2 else 0.046
            box("GrilleBar", (x, -0.120, 0.040 + i * 0.012), (span, 0.003, 0.0035), "steel", 0.0008)
        for sx in (-0.016, 0.016):
            box("GrilleStrut", (x + sx, -0.119, 0.064), (0.003, 0.003, 0.064), "steel", 0.0008)
        for dx in (-0.034, 0.034):
            for dz in (-0.034, 0.034):
                drum("SpeakerBolt", (x + dx, -0.115, 0.064 + dz), 0.0025, 0.004, "steel", "Y", 6, 0.0005)

    # 5. Backlit radio tuning dial & status LEDs
    box("DialHousing", (0, -0.111, 0.106), (0.114, 0.008, 0.022), "bakelite", 0.002)
    box("DialBacklight", (0, -0.114, 0.106), (0.104, 0.004, 0.014), "amber", 0.001)
    for i in range(9):
        box("DialTick", (-0.044 + i * 0.011, -0.1162, 0.106), (0.0018, 0.002, 0.009), "bakelite", 0.0003)
    box("DialNeedle", (0.014, -0.117, 0.106), (0.003, 0.003, 0.016), "red", 0.0005)
    drum("PowerLED", (-0.063, -0.112, 0.114), 0.0030, 0.006, "green", "Y", 10)
    for i, mat in enumerate(("green", "amber", "red")):
        drum("SignalLED", (0.063, -0.112, 0.098 + i * 0.008), 0.0022, 0.005, mat, "Y", 8)

    # 6. Center cassette deck well with visible cassette & spools
    box("CassetteBezel", (0, -0.111, 0.056), (0.114, 0.008, 0.056), "ochre", 0.002)
    box("CassetteWell", (0, -0.114, 0.056), (0.102, 0.006, 0.046), "rubber", 0.001)
    box("CassetteBody", (0, -0.115, 0.056), (0.092, 0.006, 0.038), "bakelite", 0.001)
    box("CassetteLabel", (0, -0.1178, 0.066), (0.076, 0.002, 0.010), "ceramic", 0.0005)
    box("TapeWindow", (0, -0.1178, 0.052), (0.052, 0.002, 0.014), "rubber", 0.0005)
    for x in (-0.020, 0.020):
        drum("TapeSpool", (x, -0.1185, 0.052), 0.0085, 0.004, "ceramic", "Y", 12, 0.0008)
        drum("SpoolCore", (x, -0.1195, 0.052), 0.0038, 0.005, "bakelite", "Y", 8, 0.0004)
    label("TR-60", (0, -0.118, 0.021), 0.013, True)

    # 7. Front lower headphone & mic jacks
    for x in (-0.152, 0.152):
        drum("JackCollar", (x, -0.111, 0.022), 0.005, 0.005, "steel", "Y", 12, 0.0008)
        drum("JackBore", (x, -0.1135, 0.022), 0.0026, 0.003, "rubber", "Y", 10, 0.0003)

    # 8. Top deck controls: band selector, transport keys, tuning & volume knobs
    box("BandTray", (-0.132, -0.058, 0.138), (0.044, 0.020, 0.004), "rubber", 0.001)
    box("BandSwitch", (-0.140, -0.058, 0.143), (0.014, 0.014, 0.009), "ochre", 0.0015)
    key_mats = ("red", "ceramic", "ceramic", "ceramic", "ochre")
    for i, mat in enumerate(key_mats):
        h = 0.014 if i == 2 else 0.011
        box("TransportKey", ((i - 2) * 0.025, -0.062, 0.137 + h * 0.5), (0.019, 0.030, h), mat, 0.002)
    for x, r, tick_mat in ((0.114, 0.018, "ochre"), (0.152, 0.013, "mark")):
        drum("ControlCollar", (x, -0.058, 0.139), r * 1.15, 0.004, "steel", "Z", 18, 0.001)
        drum("ControlKnob", (x, -0.058, 0.146), r, 0.014, "bakelite", "Z", 18, 0.002)
        box("KnobPointer", (x, -0.058 - r * 0.55, 0.153), (0.003, r * 0.6, 0.002), tick_mat, 0.0005)

    # 9. Folding carry handle & telescopic radio whip antenna
    for x in (-0.162, 0.162):
        box("HandleBracket", (x, 0.022, 0.141), (0.014, 0.022, 0.012), "steel", 0.002)
        rod("HandleArm", (x, 0.022, 0.145), (x * 0.92, 0.036, 0.172), 0.0045, "steel", 12)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.0055, location=(x * 0.92, 0.036, 0.172))
        apply_finish(bpy.context.object, "HandleJoint", "steel", 0.0, 1)
    rod("HandleBar", (-0.150, 0.036, 0.172), (0.150, 0.036, 0.172), 0.0055, "steel", 14)
    drum("HandleGrip", (0, 0.036, 0.172), 0.0095, 0.130, "rubber", "X", 14, 0.002)

    drum("AntennaSwivel", (0.150, 0.076, 0.141), 0.008, 0.010, "steel", "Z", 12, 0.001)
    rod("AntennaSeg1", (0.150, 0.076, 0.144), (0.178, 0.088, 0.205), 0.0035, "steel", 10)
    rod("AntennaSeg2", (0.178, 0.088, 0.205), (0.204, 0.099, 0.262), 0.0024, "steel", 10)
    rod("AntennaSeg3", (0.204, 0.099, 0.262), (0.226, 0.109, 0.310), 0.0016, "steel", 10)
    drum("AntennaTip", (0.226, 0.109, 0.310), 0.0038, 0.006, "ochre", "Z", 10, 0.001)


def cassette_set():
    for i, mat in enumerate(("bakelite", "enamel", "ochre")):
        box("CassetteCase", (0.010 * i, 0, 0.012 + i * 0.022), (0.116, 0.074, 0.019), mat, 0.003)
    for x in (-0.012, 0.054):
        drum("SpoolHub", (x, 0.004, 0.068), 0.014, 0.006, "rubber", "Z", 12)
    label("SIDE A", (0.021, -0.020, 0.068), 0.012)


def fan():
    # Industrial steel-cage desk fan (0.23m base)
    box("FanBase", (0, 0, 0.024), (0.22, 0.22, 0.048), "enamel", 0.005)
    for i, mat in enumerate(("ceramic", "ochre", "rubber")):
        box("SpeedSwitch", (-0.05 + i * 0.05, -0.075, 0.052), (0.026, 0.026, 0.014), mat, 0.002)
    rod("NeckPost", (0, 0.03, 0.048), (0, 0.02, 0.28), 0.022, "steel")
    drum("MotorHousing", (0, 0.02, 0.31), 0.058, 0.11, "bakelite", "Y", 18)

    # Wire safety cage
    for r in (0.145, 0.095):
        bpy.ops.mesh.primitive_torus_add(
            location=(0, -0.065, 0.31), rotation=(math.pi / 2, 0, 0), major_radius=r, minor_radius=0.0045
        )
        apply_finish(bpy.context.object, "CageRing", "steel", 0.0, 1)
    for i in range(16):
        ang = i * math.tau / 16
        x, z = 0.145 * math.cos(ang), 0.145 * math.sin(ang)
        rod("CageWire", (0, -0.105, 0.31), (x, -0.035, 0.31 + z), 0.0032, "steel", 8)

    # Pitched blades inside "Rotor" pivot at (0, -0.075, 0.31)
    blades = [drum("RotorHub", (0, -0.075, 0.31), 0.026, 0.032, "steel", "Y", 14)]
    for i in range(4):
        ang = i * math.pi / 2
        b = box("FanBlade", (0.068 * math.cos(ang), -0.075, 0.31 + 0.068 * math.sin(ang)),
                (0.115, 0.006, 0.044), "ochre", 0.003)
        b.rotation_euler.y = -ang + 0.38
        blades.append(b)
    pivot("Rotor", (0, -0.075, 0.31), blades)


# ---------------------------------------------------------------------------
# 12. HANDHELD TOOLS & LOCK PROPS
# ---------------------------------------------------------------------------

def uv_light():
    drum("KnurledGrip", (0, -0.032, 0), 0.022, 0.135, "rubber", "Y", 18)
    for i in range(4):
        drum("GripRing", (0, -0.075 + i * 0.022, 0), 0.0245, 0.007, "enamel", "Y", 18, 0.001)
    drum("HeadCollar", (0, 0.050, 0), 0.032, 0.048, "steel", "Y", 18)
    drum("Bezel", (0, 0.076, 0), 0.034, 0.014, "enamel", "Y", 18)
    drum("UvLens", (0, 0.084, 0), 0.027, 0.006, "violet", "Y", 16)
    box("ThumbSlide", (0, -0.022, 0.024), (0.018, 0.032, 0.008), "ochre", 0.002)


def seal_cutters():
    drum("PivotBolt", (0, 0.018, 0), 0.014, 0.020, "steel", "Z", 14)
    for sign in (-1, 1):
        rod("GripHandle", (sign * 0.006, 0.014, 0), (sign * 0.046, -0.092, 0), 0.010, "bakelite", 12)
        box("HandleCollar", (sign * 0.012, -0.002, 0), (0.020, 0.012, 0.020), "ochre", 0.002)
        rod("ShearJaw", (sign * 0.012, 0.018, 0), (sign * 0.002, 0.068, 0), 0.010, "steel", 10)


def master_key():
    drum("KeyBow", (0, -0.041, 0), 0.024, 0.007, "ochre", "Z", 16)
    drum("KeyRingHole", (0, -0.053, 0), 0.008, 0.009, "steel", "Z", 12)
    box("KeyBlade", (0, 0.012, 0), (0.016, 0.076, 0.005), "steel", 0.001)
    for i in range(4):
        box("KeyBit", (0.010 + (i % 2) * 0.003, 0.012 + i * 0.009, 0), (0.011, 0.005, 0.005), "steel", 0.001)


def decoder():
    box("DecoderBody", (0, 0, 0), (0.080, 0.158, 0.032), "bakelite", 0.004)
    box("DisplayBezel", (0, 0.026, 0.018), (0.060, 0.046, 0.008), "steel", 0.002)
    box("DisplayGlass", (0, 0.026, 0.023), (0.048, 0.030, 0.004), "green", 0.001)
    for x in (-0.020, 0, 0.020):
        drum("Button", (x, -0.028, 0.021), 0.006, 0.010, "ochre", "Z", 12)
        rod("SensorProbe", (x, 0.066, 0), (x, 0.108, 0), 0.0035, "steel", 10)


def padlock():
    box("PadlockBody", (0, 0, 0), (0.062, 0.026, 0.062), "ochre", 0.004)
    bpy.ops.mesh.primitive_torus_add(
        location=(0, 0, 0.033), rotation=(math.pi / 2, 0, 0), major_radius=0.020, minor_radius=0.005
    )
    apply_finish(bpy.context.object, "Shackle", "steel", 0.0, 1)
    drum("KeywayCylinder", (0, -0.014, -0.011), 0.008, 0.006, "rubber", "Y", 12)


def seal():
    bpy.ops.mesh.primitive_torus_add(
        location=(0, 0, 0.016), rotation=(math.pi / 2, 0, 0), major_radius=0.026, minor_radius=0.0035
    )
    apply_finish(bpy.context.object, "SealLoop", "ochre", 0.0, 1)
    box("SealTag", (0, -0.004, 0), (0.044, 0.012, 0.026), "ochre", 0.002)
    label("027", (0, -0.011, -0.005), 0.014, True)


MODELS = {
    "baggage_turtle": turtle,
    "charging_station": station,
    "sorting_conveyor": conveyor,
    "sorting_conveyor_entry_manual": conveyor_entry_manual,
    "sorting_conveyor_rail_solid": conveyor_rail_solid,
    "sorting_conveyor_diverter_bay": conveyor_diverter_bay,
    "sorting_conveyor_tray_bridge": conveyor_tray_bridge,
    "conveyor_analyzer": scanner,
    "ground_vacuum": vacuum,
    "pneumatic_flipper": flipper,
    "bench_opener": opener,
    "bench_opener_pedal": opener_pedal,
    "bench_opener_inline": opener_inline,
    "confiscator_arm": arm,
    "archive_chute": chute,
    "archive_chute_press_bridge": chute_press_bridge,
    "review_rack": review_rack,
    "conveyor_motor": motor,
    "uv_light": uv_light,
    "seal_cutters": seal_cutters,
    "master_key": master_key,
    "dial_decoder": decoder,
    "laser_cutter": laser,
    "hydraulic_cutters": hydraulic,
    "tape_deck": tape_deck,
    "cassette_set": cassette_set,
    "coffee_maker": coffee_maker,
    "desk_fan": fan,
    "padlock": padlock,
    "security_seal": seal,
    "vacuum_outlet": vacuum_outlet,
}


def export(name, destination):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials()
    MODELS[name]()
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.preferences.filepaths.save_version = 0
    dest = Path(destination)
    (dest / "src").mkdir(parents=True, exist_ok=True)
    gdignore = dest / "src" / ".gdignore"
    if not gdignore.exists():
        gdignore.write_text("", encoding="utf-8")
    for image in bpy.data.images:
        if image.filepath:
            image.filepath = bpy.path.relpath(image.filepath, start=str(dest / "src"))
    bpy.ops.wm.save_as_mainfile(filepath=str(dest / "src" / f"{name}.blend"))
    bpy.ops.export_scene.gltf(
        filepath=str(dest / f"{name}.glb"),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_image_format="NONE",
    )
