"""Generate cohesive retro-industrial sorting & workshop equipment kits in Blender."""

import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Vector

SURFACES = {}
ROOT = Path(__file__).resolve().parents[4]
TEXTURES = ROOT / "assets" / "textures" / "automation"
HANDHELD_MODELS = ("uv_light", "seal_cutters", "dial_decoder")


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

    # Embedded opaque PBR accent materials (opaque for crisp cel-outline depth buffer)
    for finish_name, rgb, rough, metal in (
        ("cast_iron", (0.13, 0.14, 0.16), 0.78, 0.35),
        ("brass", (0.72, 0.54, 0.24), 0.36, 0.85),
        ("wood_warm", (0.44, 0.29, 0.17), 0.68, 0.0),
        ("glass_dark", (0.06, 0.09, 0.11), 0.08, 0.20),
        ("terracotta", (0.44, 0.048, 0.032), 0.48, 0.12),
        ("cream_paint", (0.76, 0.69, 0.54), 0.54, 0.04),
        ("carafe_brew", (0.14, 0.045, 0.015), 0.10, 0.06),
        ("duck_yellow", (0.82, 0.54, 0.07), 0.44, 0.0),
        ("slate_trim", (0.20, 0.32, 0.38), 0.50, 0.10),
    ):
        mat = bpy.data.materials.new(finish_name)
        mat.diffuse_color = (*rgb, 1.0)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = mat.diffuse_color
        shader.inputs["Roughness"].default_value = rough
        shader.inputs["Metallic"].default_value = metal
        SURFACES[finish_name] = mat

    for finish_name, rgb, strength in (
        ("amber", (1.0, 0.36, 0.03), 1.4),
        ("red", (0.82, 0.03, 0.02), 1.4),
        ("green", (0.06, 0.84, 0.24), 1.4),
        ("violet", (0.46, 0.14, 0.98), 1.5),
        ("lens_green_idle", (0.05, 0.38, 0.13), 0.25),
        ("lens_red_idle", (0.42, 0.04, 0.03), 0.25),
        ("mark", (0.82, 0.77, 0.60), 0.05),
    ):
        mat = bpy.data.materials.new(finish_name)
        mat.diffuse_color = (*rgb, 1.0)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = mat.diffuse_color
        shader.inputs["Emission Color"].default_value = mat.diffuse_color
        shader.inputs["Emission Strength"].default_value = strength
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


def sculpt_poly(name, profile_pts, thickness, axis="Y", at=(0, 0, 0), material="steel", bevel=0.003):
    """Builds a solid beveled 3D extrusion from a 2D polygon loop (e.g. curved blades, yokes)."""
    bm = bmesh.new()
    half = thickness * 0.5
    verts_a = []
    verts_b = []
    for u, v in profile_pts:
        if axis == "Y":
            verts_a.append(bm.verts.new((u, -half, v)))
            verts_b.append(bm.verts.new((u, half, v)))
        elif axis == "X":
            verts_a.append(bm.verts.new((-half, u, v)))
            verts_b.append(bm.verts.new((half, u, v)))
        else:
            verts_a.append(bm.verts.new((u, v, -half)))
            verts_b.append(bm.verts.new((u, v, half)))
    bm.faces.new(verts_a[::-1])
    bm.faces.new(verts_b)
    n = len(profile_pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((verts_a[i], verts_a[j], verts_b[j], verts_b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = at
    bpy.context.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.smart_project()
    bpy.ops.object.mode_set(mode="OBJECT")
    return apply_finish(obj, name, material, bevel, 1)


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


def ribbed_hose(name, points, radius, mat="rubber", ring_mat="cast_iron", rings_per_seg=3):
    elbow_pipe(name, points, radius, mat, bevel_res=4, res_u=14)
    for a, b in zip(points, points[1:]):
        va, vb = Vector(a), Vector(b)
        delta = vb - va
        if delta.length < radius * 0.8:
            continue
        direction = delta.to_track_quat("Z", "Y").to_euler()
        for i in range(1, rings_per_seg + 1):
            t = i / (rings_per_seg + 1)
            r = drum(f"{name}Rib", va.lerp(vb, t), radius * 1.13, radius * 0.22, ring_mat, "Z", 16, 0.002)
            r.rotation_euler = direction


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


def bolts(z, points, radius=0.012, axis="Z", mat="steel"):
    for pt in points:
        pos = (pt[0], pt[1], z) if len(pt) == 2 else pt
        drum("HexFastener", pos, radius, radius * 0.6, mat, axis=axis, vertices=6, bevel=0.001)


def floor_leg(at, height, leg_w=0.068, foot_w=0.15, mat="enamel"):
    x, y = at
    box("LegColumn", (x, y, height * 0.5), (leg_w, leg_w, height), mat, 0.004)
    box("LegCollarBot", (x, y, 0.055), (leg_w * 1.32, leg_w * 1.32, 0.070), "cast_iron", 0.003)
    box("AnchorPlate", (x, y, 0.011), (foot_w, foot_w, 0.022), "cast_iron", 0.003)
    box("RubberPad", (x, y, 0.002), (foot_w * 1.05, foot_w * 1.05, 0.004), "rubber", 0.001)
    off = foot_w * 0.34
    bolts(0.024, [(x - off, y - off), (x + off, y - off), (x - off, y + off), (x + off, y + off)], 0.009)


def a_frame_leg(at, height, inward_dir=1.0, leg_w=0.064, foot_w=0.16, mat="enamel"):
    """Gusseted industrial frame leg with cast-iron anchor shoe and diagonal knee brace."""
    x, y = at
    floor_leg(at, height, leg_w, foot_w, mat)
    box("LegTopPlate", (x, y, height - 0.015), (leg_w * 1.45, leg_w * 1.45, 0.024), "cast_iron", 0.003)
    rod("KneeGusset", (x, y, height - 0.16), (x + inward_dir * 0.14, y, height - 0.02), 0.016, "cast_iron", 10)


def hazard_strip(name, at, length, height, depth, axis="X", count=6):
    """Alternating ochre / cast_iron industrial safety stripe bar."""
    seg = length / count
    for i in range(count):
        off = (i - (count - 1) * 0.5) * seg
        mat = "ochre" if i % 2 == 0 else "cast_iron"
        if axis == "X":
            box(name, (at[0] + off, at[1], at[2]), (seg * 0.96, depth, height), mat, 0.001)
        elif axis == "Y":
            box(name, (at[0], at[1] + off, at[2]), (depth, seg * 0.96, height), mat, 0.001)
        else:
            box(name, (at[0], at[1], at[2] + off), (depth, height, seg * 0.96), mat, 0.001)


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
        drum("FlangeBolt", p, 0.009, length + 0.012, "brass", axis=axis, vertices=6, bevel=0.001)


def gauge_dial(at, radius=0.036, axis="Y", sign=-1.0):
    drum("GaugeBezel", at, radius, 0.022, "brass", axis=axis, vertices=20, bevel=0.002)
    off = sign * 0.008
    face_at = (at[0], at[1] + off, at[2]) if axis == "Y" else (at[0] + off, at[1], at[2])
    drum("GaugeFace", face_at, radius * 0.78, 0.008, "ceramic", axis=axis, vertices=18, bevel=0.001)
    n_at = (
        (at[0] + 0.005, at[1] + off * 1.4, at[2] + 0.005)
        if axis == "Y"
        else (at[0] + off * 1.4, at[1] + 0.005, at[2] + 0.005)
    )
    box("GaugeNeedle", n_at, (0.004, 0.004, radius * 0.62), "red", 0.001, (0, 0.5, 0))


def caged_beacon(at, color="amber", scale=1.0):
    x, y, z = at
    drum("BeaconBase", (x, y, z + 0.016 * scale), 0.068 * scale, 0.032 * scale, "cast_iron", "Z", 16)
    drum("BeaconCollar", (x, y, z + 0.034 * scale), 0.058 * scale, 0.014 * scale, "brass", "Z", 16)
    drum("BeaconLens", (x, y, z + 0.075 * scale), 0.048 * scale, 0.078 * scale, color, "Z", 16)
    drum("BeaconCap", (x, y, z + 0.118 * scale), 0.052 * scale, 0.014 * scale, "cast_iron", "Z", 16)
    for i in range(4):
        ang = i * math.pi / 2 + 0.4
        rx = x + 0.058 * scale * math.cos(ang)
        ry = y + 0.058 * scale * math.sin(ang)
        rod("BeaconCage", (rx, ry, z + 0.02 * scale), (rx, ry, z + 0.118 * scale), 0.005 * scale, "steel", 8)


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


def stadium_track_shell(name, x, half_len, z_mid, radius, width, mat="rubber"):
    """Rounded stadium/oval caterpillar track profile instead of a sharp cube."""
    drum(f"{name}FrontArc", (x, half_len, z_mid), radius, width, mat, "X", 20, 0.008)
    drum(f"{name}RearArc", (x, -half_len, z_mid), radius, width, mat, "X", 20, 0.008)
    box(f"{name}Mid", (x, 0, z_mid), (width, half_len * 2.0, radius * 2.0), mat, 0.008)


# ---------------------------------------------------------------------------
# 1. BAGGAGE TURTLE & CHARGING STATION (Heavy 1980s Armored AGV Carrier)
# ---------------------------------------------------------------------------

def turtle():
    # -----------------------------------------------------------------------
    # 1. SCULPTED TURTLE CARAPACE (sloped armored shell + flared rim)
    # -----------------------------------------------------------------------
    # Lower armored belly pan
    box("BellySkid", (0, -0.02, 0.085), (0.80, 1.06, 0.065), "cast_iron", 0.008)

    # Faceted sloped carapace body (X-extruded side profile for angled front/rear glacis)
    carapace_profile = [
        (-0.56, 0.12),
        (0.50, 0.12),
        (0.56, 0.22),
        (0.44, 0.38),
        (-0.46, 0.38),
        (-0.58, 0.24),
    ]
    sculpt_poly("CarapaceCore", carapace_profile, 0.88, axis="X", at=(0, 0, 0), material="cream_paint", bevel=0.014)

    # Flared octagonal turtle shell rim (overhangs tracks like a real carapace)
    rim_profile = [
        (-0.46, -0.58),
        (0.46, -0.58),
        (0.56, -0.34),
        (0.56, 0.34),
        (0.42, 0.56),
        (-0.42, 0.56),
        (-0.56, 0.34),
        (-0.56, -0.34),
    ]
    sculpt_poly("CarapaceRim", rim_profile, 0.065, axis="Z", at=(0, 0, 0.255), material="ochre", bevel=0.008)

    # Upper sloped shell dome / dorsal armor plates
    upper_shell_profile = [
        (-0.48, 0.28),
        (0.46, 0.28),
        (0.36, 0.44),
        (-0.40, 0.44),
    ]
    sculpt_poly("CarapaceDome", upper_shell_profile, 0.94, axis="X", at=(0, 0, 0), material="enamel", bevel=0.012)

    # Dorsal scute ribs along the shell sides for unmistakable turtle-shell segmentation
    for y in (-0.28, -0.04, 0.20):
        box("ShellScuteRib", (0, y, 0.365), (0.98, 0.095, 0.075), "cream_paint", 0.008)
        for sx in (-1, 1):
            drum("ShellRivet", (sx * 0.48, y, 0.32), 0.014, 0.025, "brass", "X", 8, 0.002)

    # Wrap-around rubber corner bumpers
    for sx in (-1, 1):
        for sy in (-1, 1):
            box("CornerBumper", (sx * 0.48, sy * 0.46, 0.255), (0.11, 0.10, 0.085), "rubber", 0.008)

    # -----------------------------------------------------------------------
    # 2. EXPRESSIVE TURTLE HEAD & SENSOR VISOR (+Y forward)
    # -----------------------------------------------------------------------
    # Articulated neck collar peeking under front carapace lip
    drum("TurtleNeck", (0, 0.52, 0.275), 0.140, 0.12, "rubber", "Y", 16, 0.006)
    drum("NeckCollar", (0, 0.50, 0.275), 0.160, 0.04, "cast_iron", "Y", 16, 0.004)

    # Chamfered turtle head pod (raised slightly so eyes clear the front scoop!)
    head_profile = [
        (-0.10, -0.05),
        (0.11, -0.05),
        (0.14, 0.02),
        (0.09, 0.095),
        (-0.10, 0.095),
    ]
    sculpt_poly("TurtleHead", head_profile, 0.32, axis="X", at=(0, 0.61, 0.305), material="enamel", bevel=0.010)
    # Protective brow hood / visor peak
    box("HeadBrow", (0, 0.65, 0.395), (0.33, 0.12, 0.024), "ochre", 0.005, (-0.10, 0, 0))
    # Cute snout bumper
    box("TurtleBeak", (0, 0.740, 0.265), (0.20, 0.045, 0.040), "rubber", 0.006)

    # Twin expressive round "eye" headlamps with brass bezels
    for x in (-0.100, 0.100):
        drum("EyeHousing", (x, 0.70, 0.320), 0.052, 0.055, "cast_iron", "Y", 18, 0.004)
        drum("EyeRim", (x, 0.728, 0.320), 0.048, 0.016, "brass", "Y", 16, 0.002)
        drum("EyeLens", (x, 0.735, 0.320), 0.036, 0.014, "amber", "Y", 16, 0.002)
        box("EyeEyelid", (x, 0.728, 0.358), (0.088, 0.035, 0.014), "enamel", 0.003, (-0.15, 0, 0))

    # Little side sensor antenna on the head
    rod("HeadAntenna", (-0.165, 0.59, 0.35), (-0.185, 0.57, 0.49), 0.008, "steel", 10)
    drum("AntennaTip", (-0.185, 0.57, 0.495), 0.015, 0.018, "brass", "Z", 10, 0.002)

    # -----------------------------------------------------------------------
    # 3. REAR BATTERY BAY, CHARGE PADS & STUBBY TAIL
    # -----------------------------------------------------------------------
    box("RearBumper", (0, -0.60, 0.175), (0.86, 0.075, 0.105), "cast_iron", 0.006)
    hazard_strip("RearHazard", (0, -0.640, 0.175), 0.68, 0.052, 0.012, "X", 6)
    box("BatteryHatch", (0, -0.565, 0.295), (0.50, 0.035, 0.13), "enamel", 0.005)
    for x in (-0.11, 0.11):
        drum("ChargePadBase", (x, -0.596, 0.265), 0.038, 0.016, "rubber", "Y", 16, 0.002)
        drum("ChargePad", (x, -0.606, 0.265), 0.026, 0.014, "brass", "Y", 16, 0.002)
    # Stubby turtle tail exhaust pipe
    rod("TurtleTail", (0.24, -0.53, 0.23), (0.28, -0.65, 0.27), 0.024, "cast_iron", 12)
    drum("TailTip", (0.28, -0.655, 0.272), 0.028, 0.020, "brass", "Y", 12, 0.002)

    # -----------------------------------------------------------------------
    # 4. CATERPILLAR TRACK PODS & ARMORED FENDERS (UpperTreads / LowerTreads)
    # -----------------------------------------------------------------------
    top_treads = []
    bottom_treads = []
    for x in (-0.54, 0.54):
        side = -1 if x < 0 else 1
        stadium_track_shell("TrackLoop", x, 0.46, 0.165, 0.135, 0.19, "rubber")
        box("TrackSideFrame", (x + side * 0.02, 0, 0.165), (0.12, 0.92, 0.105), "cast_iron", 0.005)
        # Angled armored track fender curving over the treads
        fender_profile = [
            (-0.56, 0.24),
            (-0.44, 0.345),
            (0.44, 0.345),
            (0.56, 0.24),
            (0.52, 0.31),
            (-0.52, 0.31),
        ]
        sculpt_poly("TrackFender", fender_profile, 0.23, axis="X", at=(x, 0, 0), material="enamel", bevel=0.005)

        for y in (-0.46, 0.46):
            drum("DriveSprocket", (x + side * 0.088, y, 0.165), 0.122, 0.055, "cast_iron", "X", 18)
            drum("SprocketHub", (x + side * 0.116, y, 0.165), 0.080, 0.024, "cream_paint", "X", 16)
            drum("SprocketNut", (x + side * 0.132, y, 0.165), 0.030, 0.018, "brass", "X", 10)
        for y in (-0.23, 0.0, 0.23):
            drum("RoadWheel", (x + side * 0.085, y, 0.145), 0.100, 0.048, "cast_iron", "X", 16)
            drum("WheelCap", (x + side * 0.112, y, 0.145), 0.066, 0.022, "cream_paint", "X", 16)
            drum("WheelAxle", (x + side * 0.126, y, 0.145), 0.024, 0.016, "cast_iron", "X", 10)
        for i in range(13):
            y = (i - 6) * 0.079
            top_treads.append(box("TreadCleatTop", (x, y, 0.304), (0.205, 0.028, 0.018), "cast_iron", 0.003))
            bottom_treads.append(box("TreadCleatBot", (x, y, 0.026), (0.205, 0.028, 0.018), "cast_iron", 0.003))
    pivot("UpperTreads", (0, 0, 0), top_treads)
    pivot("LowerTreads", (0, 0, 0), bottom_treads)

    # -----------------------------------------------------------------------
    # 5. RECESSED ROLLER-BED CARGO CRADLE (flush on top of carapace)
    # -----------------------------------------------------------------------
    box("CargoDeckBase", (0, -0.04, 0.435), (0.82, 0.86, 0.045), "cast_iron", 0.006)
    for i in range(6):
        y = -0.36 + i * 0.13
        drum("DeckRoller", (0, y, 0.460), 0.020, 0.72, "steel", "X", 14, 0.002)
    for x in (-0.40, 0.40):
        box("CargoSideRail", (x, -0.04, 0.495), (0.045, 0.88, 0.068), "ochre", 0.005)
        box("RailRubberTrim", (x * 0.94, -0.04, 0.505), (0.018, 0.84, 0.032), "rubber", 0.003)
    box("CargoBackstop", (0, -0.46, 0.500), (0.80, 0.045, 0.078), "ochre", 0.005)

    # -----------------------------------------------------------------------
    # 6. ARTICULATED FRONT SCOOP (preserve exact pivot name "Scoop")
    # -----------------------------------------------------------------------
    scoop = []
    for x in (-0.35, 0.35):
        scoop.append(box("ScoopArm", (x, 0.56, 0.22), (0.065, 0.46, 0.065), "steel", 0.005, (-0.52, 0, 0)))
        scoop.append(drum("ScoopPivotPin", (x, 0.40, 0.35), 0.034, 0.080, "brass", "X", 12))
        scoop.append(rod("ScoopRam", (x * 0.85, 0.46, 0.34), (x * 0.85, 0.68, 0.14), 0.018, "cast_iron", 10))
    scoop.append(box("ScoopBlade", (0, 0.76, 0.088), (0.80, 0.22, 0.040), "steel", 0.005))
    for sx in (-1, 1):
        scoop.append(
            sculpt_poly(
                "ScoopCheek",
                [(0.64, 0.08), (0.86, 0.07), (0.84, 0.16), (0.64, 0.19)],
                0.032,
                axis="X",
                at=(sx * 0.39, 0, 0),
                material="ochre",
                bevel=0.004,
            )
        )
    scoop.append(box("ScoopRubberEdge", (0, 0.872, 0.078), (0.80, 0.034, 0.026), "rubber", 0.003))
    pivot("Scoop", (0, 0.39, 0.36), scoop)

    # -----------------------------------------------------------------------
    # 7. CAGED AMBER BEACON & TAG PLATE
    # -----------------------------------------------------------------------
    box("BeaconPedestal", (0.35, -0.44, 0.485), (0.14, 0.14, 0.075), "cast_iron", 0.005)
    caged_beacon((0.35, -0.44, 0.522), "amber", 1.10)
    box("TagPlate", (-0.22, -0.34, 0.462), (0.24, 0.12, 0.008), "cast_iron", 0.002)
    label("T-01", (-0.22, -0.36, 0.469), 0.072)


def station():
    # Wall-bolted Industrial AGV Charging Bay (depth 0.50m, rear flush with wall at Y = -0.25)
    box("DockBasePlate", (0, 0.02, 0.020), (0.96, 0.54, 0.040), "cast_iron", 0.005)
    box("DockRamp", (0, 0.28, 0.014), (0.86, 0.16, 0.026), "rubber", 0.004)
    hazard_strip("DockEntryHazard", (0, 0.29, 0.030), 0.80, 0.008, 0.042, "X", 8)
    for x in (-0.37, 0.37):
        box("WheelGuideRail", (x, 0.08, 0.068), (0.068, 0.44, 0.068), "ochre", 0.005)
        box("GuideBumper", (x, 0.30, 0.068), (0.074, 0.036, 0.072), "rubber", 0.004)

    # Stepped rectifier cabinet & upper power head
    box("RectifierBase", (0, -0.13, 0.24), (0.78, 0.24, 0.40), "enamel", 0.008)
    box("RectifierUpper", (0, -0.14, 0.62), (0.74, 0.22, 0.36), "enamel", 0.008)
    box("CabinetTopCap", (0, -0.14, 0.82), (0.80, 0.26, 0.044), "ochre", 0.006)
    for z in (0.14, 0.19, 0.24, 0.29):
        box("CoolingLouver", (0, -0.008, z), (0.52, 0.016, 0.018), "cast_iron", 0.002)

    # Recessed charging contact dock + spring-loaded brass prongs
    box("ContactHood", (0, -0.005, 0.20), (0.44, 0.08, 0.15), "cast_iron", 0.005)
    for x in (-0.085, 0.085):
        drum("ProngInsulator", (x, 0.036, 0.20), 0.030, 0.024, "rubber", "Y", 14)
        drum("SpringProng", (x, 0.062, 0.20), 0.018, 0.056, "brass", "Y", 14)

    # Control fascia facing room (+Y Blender = -Z Godot)
    box("FacePlate", (0, -0.025, 0.62), (0.62, 0.022, 0.22), "cast_iron", 0.004)
    drum("ChargeLampBezel", (-0.21, -0.010, 0.65), 0.036, 0.022, "brass", "Y", 16)
    drum("ChargeLamp", (-0.21, 0.002, 0.65), 0.024, 0.016, "green", "Y", 14)
    gauge_dial((0.21, -0.012, 0.65), 0.036, "Y", sign=+1.0)
    label("AGV DOCK / T-01", (0.0, -0.010, 0.56), 0.036, True, rot_z=math.pi)

    # Heavy coiled power cable & wall conduit stub on right side
    ribbed_hose("PowerFeedLoop", [(0.39, -0.14, 0.55), (0.46, -0.14, 0.36), (0.43, -0.14, 0.16), (0.37, -0.14, 0.12)], 0.018, "rubber", "brass", 2)
    caged_beacon((-0.30, -0.14, 0.842), "green", 0.72)
    bolts(0.044, [(-0.42, -0.18), (0.42, -0.18), (-0.42, 0.22), (0.42, 0.22)], 0.011)


# ---------------------------------------------------------------------------
# 2. SORTING CONVEYOR & MODULAR ADAPTERS (Heavy Retro Airport Belt Line)
# ---------------------------------------------------------------------------

def conveyor():
    # Base chassis: length 4.10m (Y in [-2.05, +2.05]), belt top Z = 0.755, slats Z = 0.761
    for x in (-0.475, 0.475):
        side = -1 if x < 0 else 1
        # Recessed C-channel side girder with top & bottom flanges
        box("SideChannelWeb", (x, 0, 0.67), (0.056, 4.10, 0.155), "enamel", 0.004)
        box("TopGirderFlange", (x, 0, 0.748), (0.082, 4.10, 0.022), "cast_iron", 0.003)
        box("BotGirderFlange", (x, 0, 0.588), (0.088, 4.08, 0.024), "cast_iron", 0.003)
        for y in (-1.70, 0.0, 1.70):
            a_frame_leg((x, y), 0.585, -side, 0.066, 0.16, "enamel")
        # Stamped vertical stiffener ribs along girder
        for y in (-1.35, -0.85, -0.35, 0.35, 0.85, 1.35):
            box("GirderRib", (x + side * 0.036, y, 0.67), (0.016, 0.028, 0.138), "steel", 0.002)

    for y in (-1.70, 0.0, 1.70):
        box("CrossTie", (0, y, 0.22), (0.90, 0.052, 0.052), "cast_iron", 0.004)
        box("BedCrossMember", (0, y, 0.625), (0.90, 0.064, 0.068), "cast_iron", 0.004)
    # Diagonal under-frame sway rods between front/mid/rear bents
    for y0, y1 in ((-1.70, 0.0), (0.0, 1.70)):
        rod("SwayRod", (-0.44, y0, 0.22), (0.44, y1, 0.56), 0.013, "steel", 8)

    # Belt bed + animated cleats (keep exact BeltSlats pivot & 0.106m pitch!)
    box("BeltBedPlate", (0, 0, 0.688), (0.86, 3.98, 0.044), "steel", 0.003)
    box("EndlessBelt", (0, 0, 0.728), (0.84, 3.98, 0.054), "rubber", 0.006)
    slats = [box("BeltSlat", (0, (i - 17.5) * 0.106, 0.761), (0.82, 0.020, 0.014), "cast_iron", 0.002) for i in range(36)]
    pivot("BeltSlats", (0, 0, 0), slats)

    # End rollers with pillow-block bearings & brass grease nipples
    for y in (-1.99, 1.99):
        drum("EndRoller", (0, y, 0.718), 0.058, 0.88, "steel", "X", 20)
        for sx in (-1, 1):
            box("PillowBlock", (sx * 0.515, y, 0.718), (0.050, 0.088, 0.072), "cast_iron", 0.004)
            drum("BearingCap", (sx * 0.542, y, 0.718), 0.032, 0.020, "ochre", "X", 14)
            drum("GreaseFitting", (sx * 0.515, y, 0.764), 0.009, 0.016, "brass", "Z", 8)

    # Left rail: continuous full length with rounded ochre bumper cap
    box("LeftRubRail", (-0.475, 0, 0.798), (0.046, 4.04, 0.080), "steel", 0.004)
    box("LeftRailCap", (-0.475, 0, 0.844), (0.056, 4.04, 0.022), "ochre", 0.005, segments=2)

    # Right rail: stops at Y = +1.05 (leaving Y in [+1.05, +2.05] modular for Diverter vs Solid Rail!)
    box("RightRubRailMain", (0.475, -0.50, 0.798), (0.046, 3.04, 0.080), "steel", 0.004)
    box("RightRailCapMain", (0.475, -0.50, 0.844), (0.056, 3.04, 0.022), "ochre", 0.005, segments=2)

    # Under-belt compact base drive gearbox
    box("BaseDriveGearbox", (-0.30, -1.62, 0.50), (0.28, 0.34, 0.18), "cast_iron", 0.006)
    drum("BaseDriveDrum", (0, -1.62, 0.54), 0.068, 0.82, "steel", "X", 18)

    # Coupling pads for modular Motor (left rear) and Flipper (left front)
    box("MotorMountPad", (-0.52, -1.59, 0.67), (0.032, 0.30, 0.14), "cast_iron", 0.003)
    box("FlipperMountPad", (-0.52, 1.56, 0.67), (0.032, 0.46, 0.14), "cast_iron", 0.003)

    # Aisle-facing riveted placard & hazard stripes
    box("PlacardPlate", (0.518, -0.35, 0.67), (0.016, 0.50, 0.105), "cast_iron", 0.003)
    label("SORT LINE / 01", (0.529, -0.35, 0.655), 0.042, True, rot_z=math.pi / 2)
    hazard_strip("EntryHazard", (0.518, -1.80, 0.67), 0.32, 0.065, 0.012, "Y", 4)


def conveyor_entry_manual():
    box("EntryBumper", (0, -2.09, 0.705), (0.98, 0.08, 0.11), "ochre", 0.006)
    box("EntryLoadingLip", (0, -2.15, 0.742), (0.86, 0.14, 0.028), "steel", 0.004, (-0.22, 0, 0))
    for x in (-0.46, 0.46):
        box("EntryCornerGuide", (x, -2.11, 0.80), (0.056, 0.15, 0.095), "cast_iron", 0.004)
        box("EntryCornerPad", (x, -2.18, 0.80), (0.062, 0.028, 0.088), "rubber", 0.004)
    rod("EntryGuardBar", (-0.46, -2.17, 0.60), (0.46, -2.17, 0.60), 0.018, "steel", 12)


def conveyor_rail_solid():
    box("RightRubRailExit", (0.475, 1.54, 0.798), (0.046, 1.00, 0.080), "steel", 0.004)
    box("RightRailCapExit", (0.475, 1.54, 0.844), (0.056, 1.00, 0.022), "ochre", 0.005, segments=2)


def conveyor_diverter_bay():
    box("DiverterApronDeck", (0.63, 1.55, 0.685), (0.32, 0.96, 0.056), "enamel", 0.005)
    for i in range(5):
        y = 1.17 + i * 0.19
        drum("DiverterRoller", (0.63, y, 0.742), 0.026, 0.28, "steel", "Y", 16, 0.002)
    box("DiverterCheekNear", (0.64, 1.07, 0.798), (0.34, 0.046, 0.088), "ochre", 0.004)
    box("DiverterCheekFar", (0.64, 2.025, 0.798), (0.30, 0.046, 0.088), "ochre", 0.004)
    box("DiverterStopLip", (0.785, 1.55, 0.755), (0.034, 0.98, 0.056), "cast_iron", 0.003)


def conveyor_tray_bridge():
    box("OutfeedChutePan", (0, 2.28, 0.742), (0.86, 0.46, 0.032), "steel", 0.004, (-0.16, 0, 0))
    for i in range(3):
        y = 2.13 + i * 0.13
        z = 0.768 - i * 0.020
        drum("BridgeRoller", (0, y, z), 0.026, 0.82, "steel", "X", 16, 0.002)
    for x in (-0.45, 0.45):
        box("ChuteSideWall", (x, 2.28, 0.80), (0.046, 0.46, 0.105), "ochre", 0.004, (-0.16, 0, 0))


# ---------------------------------------------------------------------------
# 3. CONVEYOR MOTOR (TEFC Heavy Industrial Drive bolted to Conveyor)
# ---------------------------------------------------------------------------

def motor():
    # Vibrant terracotta-red TEFC industrial drive motor matching icon_fast_motor.svg!
    a_frame_leg((-0.78, 0.0), 0.44, +1.0, 0.072, 0.24, "cast_iron")
    box("MotorBaseSkid", (-0.78, 0.0, 0.45), (0.42, 0.48, 0.048), "cast_iron", 0.005)
    box("ConveyorBracket", (-0.56, 0.0, 0.66), (0.18, 0.30, 0.092), "cast_iron", 0.004)
    for dy in (-0.15, 0.15):
        box("MotorFootShoe", (-0.78, dy, 0.49), (0.34, 0.085, 0.065), "cast_iron", 0.004)

    # Vibrant terracotta-red cylindrical stator + slim dark cooling fins (lets terracotta shine through!)
    drum("MotorStator", (-0.80, 0.0, 0.64), 0.155, 0.38, "terracotta", "Y", 24)
    for i in range(7):
        drum("CoolingFin", (-0.80, (i - 3.0) * 0.048, 0.64), 0.165, 0.005, "cast_iron", "Y", 24, 0.001)
    # Slim axial cooling ribs framing the bold terracotta cylindrical shell (icon_fast_motor silhouette!)
    for ang_deg in (135, 165, 195, 225):
        ang = math.radians(ang_deg)
        box("AxialRib", (-0.80 + 0.160 * math.cos(ang), 0.0, 0.64 + 0.160 * math.sin(ang)), (0.009, 0.36, 0.009), "cast_iron", 0.002)

    # Brushed steel domed fan shroud (-Y) with radial cooling louvers
    drum("FanShroudMain", (-0.80, -0.23, 0.64), 0.158, 0.11, "steel", "Y", 24)
    drum("FanShroudDome", (-0.80, -0.30, 0.64), 0.128, 0.045, "steel", "Y", 22)
    for z_l in (-0.065, -0.022, 0.022, 0.065):
        box("FanLouverBar", (-0.80, -0.326, 0.64 + z_l), (0.16, 0.008, 0.014), "cast_iron", 0.001)

    # Iconic TOP steel terminal junction box + brass cable gland + armored conduit + tach dial (matching icon_fast_motor.svg!)
    box("JunctionNeck", (-0.80, 0.0, 0.79), (0.12, 0.15, 0.04), "cast_iron", 0.003)
    box("JunctionBox", (-0.80, 0.0, 0.855), (0.17, 0.21, 0.095), "steel", 0.006, segments=2)
    box("JunctionLid", (-0.80, 0.0, 0.908), (0.18, 0.22, 0.018), "cast_iron", 0.003)
    drum("CableGland", (-0.895, 0.0, 0.855), 0.018, 0.032, "brass", "X", 12)
    ribbed_hose("MotorConduit", [(-0.91, 0.0, 0.855), (-0.99, -0.05, 0.62), (-0.96, -0.08, 0.32), (-0.86, -0.08, 0.12)], 0.015, "rubber", "cast_iron", 3)
    gauge_dial((-0.96, 0.02, 0.64), 0.034, "X", sign=-1.0)

    # Exposed open-cage V-belt drive showing grooved flywheel pulleys & twin drive belts (+Y aisle side!)
    box("BeltBackPlate", (-0.64, 0.20, 0.66), (0.36, 0.022, 0.22), "cast_iron", 0.004)
    # Motor drive pulley (+Y) with recessed groove
    drum("DrivePulleyRear", (-0.80, 0.24, 0.64), 0.118, 0.028, "steel", "Y", 22)
    drum("DrivePulleyGroove", (-0.80, 0.265, 0.64), 0.092, 0.026, "rubber", "Y", 20)
    drum("DrivePulleyFront", (-0.80, 0.29, 0.64), 0.118, 0.028, "steel", "Y", 22)
    drum("DriveHubCap", (-0.80, 0.308, 0.64), 0.044, 0.014, "cast_iron", "Y", 14)
    # Driven conveyor pulley (+Y)
    drum("DrivenPulley", (-0.49, 0.265, 0.69), 0.074, 0.058, "steel", "Y", 18)
    drum("DrivenHubCap", (-0.49, 0.298, 0.69), 0.032, 0.014, "ochre", "Y", 12)
    # Visible dark rubber drive belt runs bridging top & bottom between pulleys
    rod("BeltRunTop", (-0.80, 0.265, 0.742), (-0.49, 0.265, 0.752), 0.013, "rubber", 10)
    rod("BeltRunBot", (-0.80, 0.265, 0.538), (-0.49, 0.265, 0.628), 0.013, "rubber", 10)
    drum("CouplingShaft", (-0.46, 0.22, 0.69), 0.036, 0.12, "steel", "X", 14)


# ---------------------------------------------------------------------------
# 4. CONVEYOR ANALYZER (Retro 1980s Leaded X-Ray Tunnel + Side CRT Console)
# ---------------------------------------------------------------------------

def scanner():
    # Deep leaded-steel X-ray inspection arch matching icon_scanner.svg (open glow tunnel, ECG CRT & Pass/Hold jewels!)
    for x in (-0.56, 0.56):
        side = -1 if x < 0 else 1
        a_frame_leg((side * 0.64, -0.22), 0.68, -side, 0.066, 0.16, "cast_iron")
        a_frame_leg((side * 0.64, 0.22), 0.68, -side, 0.066, 0.16, "cast_iron")
        box("GirderClamp", (side * 0.54, 0, 0.67), (0.12, 0.58, 0.14), "cast_iron", 0.004)
        box("ScannerPillar", (x, 0, 1.15), (0.17, 0.72, 0.94), "enamel", 0.012, segments=2)
        box("PillarTrim", (side * 0.650, 0, 1.14), (0.022, 0.56, 0.74), "ochre", 0.004)
        box("TunnelInnerLiner", (side * 0.472, 0, 1.12), (0.024, 0.68, 0.76), "cast_iron", 0.003)
        # Inner tunnel luminous violet X-ray vertical scan emitter strips (icon_scanner open violet portal!)
        box("TunnelScanHousing", (side * 0.456, 0, 1.16), (0.022, 0.12, 0.68), "cast_iron", 0.003)
        box("TunnelScanGlow", (side * 0.443, 0, 1.16), (0.012, 0.068, 0.62), "violet", 0.002)
        for z in (0.80, 0.87, 0.94, 1.01):
            box("SideLouver", (side * 0.662, 0, z), (0.016, 0.36, 0.022), "cast_iron", 0.002)
        hazard_strip("PillarHazard", (side * 0.56, -0.366, 0.86), 0.14, 0.050, 0.012, "X", 3)

    # Chamfered roof hood with sleek ochre crown plate & inset dark radiator bay
    box("TunnelArch", (0, 0, 1.66), (1.32, 0.76, 0.24), "enamel", 0.016, segments=2)
    box("TunnelCrown", (0, 0, 1.795), (1.18, 0.64, 0.062), "ochre", 0.010, segments=2)
    box("RoofVentRecess", (0, 0, 1.825), (0.76, 0.40, 0.022), "cast_iron", 0.004)
    for i in range(6):
        box("RoofRadiatorFin", ((i - 2.5) * 0.115, 0, 1.842), (0.022, 0.34, 0.018), "steel", 0.002)
    box("TunnelSoffit", (0, 0, 1.535), (0.94, 0.70, 0.030), "steel", 0.003)
    # Overhead luminous violet X-ray emitter bar inside tunnel arch
    box("InteriorScanHousing", (0, 0, 1.515), (0.84, 0.10, 0.024), "cast_iron", 0.003)
    box("InteriorScanBar", (0, 0, 1.500), (0.80, 0.058, 0.018), "violet", 0.002)

    # Compact leaded-vinyl strip curtains leaving bottom tunnel clearly open & backlit by scanlight
    for y in (-0.34, 0.34):
        box("CurtainHeader", (0, y, 1.505), (0.92, 0.038, 0.032), "cast_iron", 0.003)
        for i in range(7):
            cx = (i - 3) * 0.124
            h = 0.20 if i in (0, 6) else 0.12
            box("LeadCurtain", (cx, y, 1.49 - h * 0.5), (0.104, 0.016, h), "rubber", 0.002)

    # Front & rear hooded diagnostic marquee + Pass/Hold resting-tinted jewel beacons (preserve exact node names!)
    for y_face, rot_z in ((-0.388, 0.0), (0.388, math.pi)):
        s = -1 if y_face < 0 else 1
        box("ReadoutPanel", (0, y_face, 1.66), (0.86, 0.042, 0.165), "cast_iron", 0.005)
        box("ReadoutVisor", (0, y_face + s * 0.032, 1.740), (0.88, 0.072, 0.018), "ochre", 0.003)
        label("X-RAY / SCAN-04", (0, y_face + s * 0.023, 1.645), 0.038, True, rot_z)

    for x, node_name, idle_mat in ((-0.31, "PassIndicator", "lens_green_idle"), (0.31, "HoldIndicator", "lens_red_idle")):
        drum("SignalHood", (x, -0.405, 1.66), 0.062, 0.062, "cast_iron", "Y", 18, 0.003)
        drum("SignalRim", (x, -0.424, 1.66), 0.054, 0.016, "brass", "Y", 18, 0.002)
        drum(node_name, (x, -0.432, 1.66), 0.042, 0.024, idle_mat, "Y", 18, 0.003)

    # Aisle-side (+X) CRT Diagnostic Console with vivid glowing green ECG waveform (icon_scanner.svg!)
    box("ConsoleMountArm", (0.69, 0.04, 1.18), (0.12, 0.26, 0.12), "cast_iron", 0.004)
    box("ConsoleBody", (0.79, 0.04, 1.24), (0.18, 0.40, 0.38), "enamel", 0.010, segments=2)
    box("ConsoleFaceplate", (0.878, 0.04, 1.24), (0.018, 0.36, 0.34), "cast_iron", 0.004)
    box("CrtHood", (0.888, 0.04, 1.31), (0.036, 0.28, 0.19), "cast_iron", 0.004)
    box("CrtScreen", (0.906, 0.04, 1.31), (0.014, 0.24, 0.15), "glass_dark", 0.002)
    # Bold 3D jagged glowing green oscilloscope waveform mounted proud of CrtScreen (visible across hangar!)
    wave_pts = [
        (0.916, -0.055, 1.305),
        (0.916, -0.025, 1.305),
        (0.916, -0.002, 1.352),
        (0.916, 0.022, 1.268),
        (0.916, 0.048, 1.338),
        (0.916, 0.072, 1.305),
        (0.916, 0.105, 1.305),
    ]
    for p_a, p_b in zip(wave_pts, wave_pts[1:]):
        rod("CrtScanLine", p_a, p_b, 0.0075, "green", 8)
    # Control deck switches & high-contrast red E-stop mushroom + ochre collar
    box("SwitchPanel", (0.885, 0.04, 1.13), (0.036, 0.32, 0.105), "steel", 0.003)
    for dy, s_mat in ((-0.095, "cream_paint"), (-0.045, "ochre"), (0.005, "brass")):
        drum("ToggleSwitch", (0.906, 0.04 + dy, 1.13), 0.011, 0.024, s_mat, "X", 10)
    drum("EStopBase", (0.904, 0.13, 1.13), 0.028, 0.018, "ochre", "X", 14)
    drum("EStopButton", (0.918, 0.13, 1.13), 0.022, 0.020, "terracotta", "X", 14)
    gauge_dial((0.888, -0.09, 1.14), 0.028, "X", sign=+1.0)
    ribbed_hose("ScannerConduit", [(0.79, 0.20, 1.43), (0.77, 0.24, 1.66), (0.58, 0.22, 1.74)], 0.018, "rubber", "cast_iron", 2)


# ---------------------------------------------------------------------------
# 5. PNEUMATIC FLIPPER (Heavy Tie-Rod Diverter Ram bolted to Conveyor)
# ---------------------------------------------------------------------------

def flipper():
    # Pulled back onto clear [-1.06..-0.50] cantilevered deck so chrome piston & steel cylinder are proudly visible!
    for y in (-0.26, 0.26):
        a_frame_leg((-0.90, y), 0.64, +1.0, 0.068, 0.17, "cast_iron")
        box("FlipperTieBar", (-0.70, y, 0.24), (0.36, 0.045, 0.045), "cast_iron", 0.003)
    box("FlipperDeck", (-0.78, 0, 0.68), (0.58, 0.62, 0.12), "enamel", 0.006)
    box("FlipperDeckEdge", (-0.78, 0, 0.745), (0.60, 0.64, 0.022), "cast_iron", 0.003)
    box("ConveyorClampBracket", (-0.51, 0, 0.67), (0.14, 0.54, 0.12), "cast_iron", 0.004)

    # Prominent cylindrical ochre compressed-air accumulator tank firmly slung beneath FlipperDeck
    drum("AirTank", (-0.86, 0, 0.48), 0.092, 0.42, "ochre", "Y", 22)
    for y_cap in (-0.21, 0.21):
        drum("TankEndCap", (-0.86, y_cap, 0.48), 0.096, 0.026, "cast_iron", "Y", 20)
    for y_band in (-0.10, 0.10):
        drum("TankStrap", (-0.86, y_band, 0.48), 0.096, 0.018, "cast_iron", "Y", 20)
        box("TankHangerStrut", (-0.86, y_band, 0.59), (0.075, 0.024, 0.11), "cast_iron", 0.003)

    # Heavy pneumatic valve manifold, dial & coiled air feed loop on top rear
    box("SolenoidManifold", (-0.98, 0.19, 0.80), (0.20, 0.18, 0.12), "cast_iron", 0.004)
    caged_beacon((-0.98, 0.22, 0.865), "amber", 0.62)
    gauge_dial((-1.08, 0.0, 0.90), 0.034, "X", sign=-1.0)
    ribbed_hose("AirFeedLine", [(-0.86, 0.20, 0.57), (-1.04, 0.24, 0.70), (-0.98, 0.20, 0.80)], 0.016, "rubber", "brass", 3)

    # Heavy 4-tie-rod pneumatic cylinder shifted cleanly left (-1.02..-0.68) so 18cm of chrome ram is exposed!
    drum("CylinderBarrel", (-0.85, 0, 0.90), 0.098, 0.34, "steel", "X", 24)
    for x in (-1.02, -0.68):
        box("CylinderEndBlock", (x, 0, 0.90), (0.056, 0.23, 0.23), "ochre", 0.006, segments=2)
    for dy in (-0.088, 0.088):
        for dz in (-0.088, 0.088):
            rod("CylinderTieRod", (-1.05, dy, 0.90 + dz), (-0.65, dy, 0.90 + dz), 0.012, "cast_iron", 8)
    drum("RodSealCollar", (-0.650, 0, 0.90), 0.052, 0.028, "cast_iron", "X", 16)
    for y in (-0.17, 0.17):
        drum("GuideBushing", (-0.650, y, 0.81), 0.028, 0.030, "brass", "X", 12)

    # Moving diverter paddle & exposed chrome PistonRam/GuideRods (keep exact node name "Mechanism" & resting X <= -0.49!)
    moving = [
        rod("PistonRam", (-0.68, 0, 0.90), (-0.505, 0, 0.90), 0.032, "steel", 16),
        rod("GuideRod", (-0.68, -0.17, 0.81), (-0.505, -0.17, 0.81), 0.018, "steel", 12),
        rod("GuideRod", (-0.68, 0.17, 0.81), (-0.505, 0.17, 0.81), 0.018, "steel", 12),
        box("PusherClevis", (-0.530, 0, 0.88), (0.050, 0.18, 0.14), "cast_iron", 0.004),
        box("PusherPaddle", (-0.495, 0, 0.895), (0.054, 0.56, 0.24), "ochre", 0.006, segments=2),
        box("PusherTopCap", (-0.495, 0, 1.015), (0.048, 0.54, 0.022), "cast_iron", 0.003),
        box("PusherRibTop", (-0.525, 0, 0.965), (0.024, 0.52, 0.024), "steel", 0.003),
        box("PusherRibBot", (-0.525, 0, 0.805), (0.024, 0.52, 0.024), "steel", 0.003),
        box("PusherPad", (-0.460, 0, 0.875), (0.022, 0.46, 0.082), "rubber", 0.004),
    ]
    pivot("Mechanism", (0, 0, 0), moving)
    box("PlacardPlate", (-1.075, 0, 0.68), (0.016, 0.28, 0.085), "cast_iron", 0.002)
    label("DIV-09", (-1.086, 0, 0.665), 0.040, True, rot_z=-math.pi / 2)


# ---------------------------------------------------------------------------
# 6. VACUUM OUTLET & GROUND VACUUM (Cyclone Pneumatic Feeder -> Left Wall)
# ---------------------------------------------------------------------------

def vacuum_outlet():
    # Origin at (-2.50, 0, +1.70) flush against Conveyor entry; VacuumNozzle at Blender Y = +0.27
    for x in (-0.54, 0.54):
        side = -1 if x < 0 else 1
        a_frame_leg((x, 0.24), 0.84, -side, 0.066, 0.16, "cast_iron")
        box("EntryClampFlange", (x * 0.90, 0.06, 0.68), (0.08, 0.24, 0.14), "steel", 0.004)
    box("PortalCrossbeam", (0, 0.24, 0.92), (1.18, 0.24, 0.11), "enamel", 0.006)
    hazard_strip("PortalHazard", (0, 0.118, 0.92), 1.06, 0.055, 0.012, "X", 8)

    # Tapered octagonal cyclone decelerator hood (replaces ugly yellow shoebox!)
    box("HoodBaseCollar", (0, 0.27, 1.00), (0.84, 0.50, 0.06), "cast_iron", 0.005)
    cone("CycloneTaperBody", (0, 0.27, 1.18), 0.45, 0.34, 0.32, "ochre", "Z", 8)
    drum("CycloneCrownRing", (0, 0.27, 1.35), 0.35, 0.048, "cast_iron", "Z", 8, 0.004)
    # Top acoustic exhaust muffler drum + caged amber beacon
    drum("ExhaustMuffler", (0.14, 0.27, 1.46), 0.14, 0.20, "enamel", "Z", 18)
    drum("MufflerCap", (0.14, 0.27, 1.57), 0.15, 0.024, "steel", "Z", 18)
    caged_beacon((-0.20, 0.27, 1.375), "amber", 0.85)

    # Front riveted nameplate, brass gauge & rubber air-curtain strips (proud of tapered cyclone front!)
    box("HoodFrontFascia", (0, -0.15, 1.15), (0.46, 0.042, 0.145), "cast_iron", 0.004)
    label("AIR-FEED 01", (0, -0.175, 1.135), 0.036, True)
    gauge_dial((0.28, -0.14, 1.15), 0.032, "Y", sign=-1.0)
    for i in range(5):
        box("OutletFlap", ((i - 2) * 0.145, 0.04, 0.91), (0.128, 0.018, 0.17), "rubber", 0.002)

    # Heavy ribbed corrugated pneumatic delivery duct curving cleanly LEFT into left hangar wall (X = -1.34)!
    flange_collar("HoodDuctFlange", (-0.36, 0.27, 1.18), 0.175, 0.055, "X", "steel", 8)
    ribbed_hose(
        "VacuumDeliveryDuct",
        [(-0.38, 0.27, 1.18), (-0.76, 0.27, 1.22), (-1.08, 0.27, 1.24), (-1.32, 0.27, 1.24)],
        0.138,
        "rubber",
        "cast_iron",
        3,
    )
    # Bolted galvanized wall bulkhead manifold flush with left hangar wall (world X = -3.84)
    flange_collar("WallBulkheadCollar", (-1.30, 0.27, 1.24), 0.195, 0.055, "X", "enamel", 8)
    box("WallBulkheadPlate", (-1.34, 0.27, 1.24), (0.032, 0.56, 0.56), "cast_iron", 0.005)
    bolts(-1.318, [(-1.318, 0.05, 1.02), (-1.318, 0.49, 1.02), (-1.318, 0.05, 1.46), (-1.318, 0.49, 1.46)], 0.014, "X", "brass")
    # Support brace from left portal leg up to duct
    rod("DuctSupportStrut", (-0.54, 0.24, 0.92), (-0.86, 0.27, 1.12), 0.020, "steel", 10)


def vacuum():
    # Heavy airport apron pneumatic blower hopper + side cyclone turbine drum
    for x in (-0.54, 0.54):
        box("ForkliftSkid", (x, 0, 0.065), (0.18, 1.34, 0.11), "cast_iron", 0.005)
        box("SkidWearPad", (x, 0, 0.012), (0.22, 1.38, 0.024), "rubber", 0.003)
    box("BlowerDeck", (0, 0, 0.24), (1.34, 1.22, 0.26), "enamel", 0.008)
    box("DeckTrimFrame", (0, 0, 0.38), (1.38, 1.26, 0.048), "cast_iron", 0.005)
    box("ServiceDoor", (0, -0.615, 0.24), (0.96, 0.028, 0.20), "ochre", 0.004)
    box("DoorLatch", (0.38, -0.635, 0.24), (0.04, 0.024, 0.06), "brass", 0.002)
    label("VAC / 12", (-0.12, -0.632, 0.22), 0.064, True)
    gauge_dial((0.24, -0.632, 0.24), 0.032, "Y", sign=-1.0)
    caged_beacon((-0.56, -0.48, 0.405), "amber", 0.9)

    # Side-mounted detailed volute cyclone turbine fan housing (-X: x=-0.82)
    drum("TurbineDrum", (-0.82, 0.10, 0.36), 0.24, 0.30, "cast_iron", "X", 22)
    box("TurbineBracket", (-0.69, 0.10, 0.30), (0.08, 0.30, 0.18), "steel", 0.004)
    for i in range(4):
        drum("TurbineFin", (-0.84 + i * 0.065, 0.10, 0.36), 0.265, 0.016, "ochre", "X", 22, 0.002)
    # Open slotted blower intake screen & brass hub on outer face (-0.97)
    drum("TurbineIntakeRing", (-0.975, 0.10, 0.36), 0.23, 0.022, "steel", "X", 22, 0.003)
    drum("TurbineIntakeWell", (-0.980, 0.10, 0.36), 0.185, 0.014, "rubber", "X", 20, 0.002)
    for ang_deg in (0, 60, 120):
        ang = math.radians(ang_deg)
        box("TurbineGrille", (-0.990, 0.10, 0.36), (0.012, 0.35, 0.018), "steel", 0.002, (ang, 0, 0))
    drum("TurbineCenterHub", (-0.994, 0.10, 0.36), 0.048, 0.024, "brass", "X", 14)

    # Flared folded sheet-metal intake hopper with dark inner throat & visible upper steel grate (icon_vacuum.svg!)
    rings = [(0.36, 0.34, 0.40), (0.62, 0.54, 0.78), (0.62, 0.54, 0.83),
             (0.56, 0.48, 0.83), (0.56, 0.48, 0.78), (0.30, 0.28, 0.42)]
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
    mesh.materials.append(SURFACES["cast_iron"])
    for poly in mesh.polygons:
        row = poly.index // segs
        poly.material_index = 2 if row >= 3 else (1 if row >= 1 else 0)

    for sx in (-1, 1):
        rod("HopperCornerRib", (sx * 0.36, -0.34, 0.40), (sx * 0.61, -0.53, 0.79), 0.018, "cast_iron", 8)
        rod("HopperCornerRib", (sx * 0.36, 0.34, 0.40), (sx * 0.61, 0.53, 0.79), 0.018, "cast_iron", 8)

    box("IntakeThroat", (0, 0, 0.415), (0.58, 0.54, 0.045), "rubber", 0.004)
    # Elevated visible steel safety grate bars suspended clearly inside hopper throat (z=0.64)
    for x in (-0.28, -0.14, 0.0, 0.14, 0.28):
        rod("SafetyGrateBar", (x, -0.39, 0.64), (x, 0.39, 0.64), 0.015, "steel", 10)
    rod("SafetyGrateCross", (-0.42, 0.0, 0.625), (0.42, 0.0, 0.625), 0.014, "cast_iron", 10)

    flange_collar("CabinetOutletFlange", (0.68, 0.36, 0.24), 0.20, 0.06, "X", "steel", 8)
    ribbed_hose("ApronDuct", [(0.70, 0.36, 0.24), (1.35, 0.52, 0.22), (1.92, 0.68, 0.18), (2.06, 0.74, 0.02)], 0.155, "rubber", "cast_iron", 3)
    flange_collar("ApronPortCollar", (2.06, 0.74, 0.035), 0.195, 0.055, "Z", "enamel", 8)
    box("ApronAnchorPlate", (2.06, 0.74, 0.010), (0.48, 0.48, 0.020), "cast_iron", 0.004)
    drum("BlowerReadyLamp", (0.52, -0.625, 0.31), 0.026, 0.018, "amber", "Y", 14)


# ---------------------------------------------------------------------------
# 7. BENCH OPENER (Manual Workbench Arbor Press, Routed Pedal, C-Frame Inline Press)
# ---------------------------------------------------------------------------

def _opener_bridge_and_head():
    # Shared pneumatic actuator bridge at Z = 0.675 (exact Laser & Hydraulic dock pads!)
    box("PressBridge", (0, 0, 0.675), (0.98, 0.28, 0.17), "ochre", 0.008, segments=2)
    box("BridgeTopPlate", (0, 0, 0.768), (0.96, 0.26, 0.022), "cast_iron", 0.004)
    for x in (-0.495, 0.495):
        box("BridgeEndCap", (x, 0, 0.675), (0.024, 0.29, 0.18), "cast_iron", 0.004)
    # Machined docking pads for LaserCutter (+0.24, -0.07, 0.675) & HydraulicCutters (-0.26, -0.05, 0.675)
    box("LaserDockPad", (0.24, -0.07, 0.784), (0.24, 0.20, 0.018), "enamel", 0.003)
    box("HydraulicDockPad", (-0.26, -0.05, 0.784), (0.24, 0.20, 0.018), "enamel", 0.003)

    # Twin tie-rod pneumatic actuator cylinders + coiled air supply hoses
    moving = []
    for x in (-0.20, 0.20):
        drum("CylinderBarrel", (x, -0.02, 0.555), 0.060, 0.165, "enamel", "Z", 20)
        drum("CylinderCollar", (x, -0.02, 0.475), 0.072, 0.026, "cast_iron", "Z", 18)
        for ang in (0.78, 2.35, 3.92, 5.50):
            tx, ty = x + 0.064 * math.cos(ang), -0.02 + 0.064 * math.sin(ang)
            rod("ActuatorTieRod", (tx, ty, 0.475), (tx, ty, 0.64), 0.007, "brass", 8)
        moving.append(drum("PolishedPiston", (x, -0.02, 0.455), 0.030, 0.125, "steel", "Z", 16))
        moving.append(drum("QuickMount", (x, -0.02, 0.410), 0.064, 0.040, "cast_iron", "Z", 14))
        moving.append(drum("PaddedToolFace", (x, -0.02, 0.382), 0.062, 0.024, "rubber", "Z", 16))
    pivot("Mechanism", (0, 0, 0), moving)

    # Front control fascia facing player (-Y Blender = +Z Godot = -X World)
    box("ControlBox", (0, -0.155, 0.675), (0.42, 0.040, 0.125), "cast_iron", 0.005)
    box("ControlStripSlot", (0, -0.175, 0.708), (0.34, 0.012, 0.028), "rubber", 0.002)
    for ix, p_mat in ((-0.11, "green"), (-0.038, "amber"), (0.038, "cream_paint"), (0.11, "cream_paint")):
        box("TelemetryPip", (ix, -0.181, 0.708), (0.050, 0.008, 0.014), p_mat, 0.001)
    label("BENCH PRESS", (0, -0.178, 0.652), 0.038, True)
    gauge_dial((0.31, -0.152, 0.675), 0.042, "Y", sign=-1.0)
    drum("StartBezel", (-0.31, -0.152, 0.675), 0.036, 0.022, "brass", "Y", 14)
    drum("StartPilot", (-0.31, -0.164, 0.675), 0.024, 0.020, "amber", "Y", 14)


def opener():
    # Manual Workbench Arbor Press: origin at tabletop Z = 0
    for x in (-0.42, 0.42):
        box("BenchClampBase", (x, -0.01, 0.024), (0.15, 0.34, 0.048), "cast_iron", 0.005)
        box("ClampJawUnder", (x, -0.08, -0.042), (0.12, 0.14, 0.042), "cast_iron", 0.004)
        drum("ClampBolt", (x, -0.10, -0.075), 0.020, 0.045, "brass", "Z", 10)
        # Tapered arched side stanchions with recessed lightening ribs
        box("PressColumnLower", (x, 0.02, 0.18), (0.115, 0.16, 0.32), "enamel", 0.006)
        box("PressColumnUpper", (x, 0.01, 0.48), (0.098, 0.13, 0.32), "enamel", 0.006)
        box("ColumnFlange", (x, -0.06, 0.13), (0.042, 0.14, 0.16), "cast_iron", 0.004)
        rod("AirSupplyPipe", (x * 0.86, 0.08, 0.05), (x * 0.86, 0.08, 0.62), 0.012, "brass", 10)
    bolts(0.052, [(-0.42, -0.13), (-0.42, 0.11), (0.42, -0.13), (0.42, 0.11)], 0.010, mat="brass")
    _opener_bridge_and_head()


def opener_pedal():
    # Standalone floor foot-pedal for Manual Opener with hose routed cleanly into workbench!
    box("PedalBase", (0, 0, 0.018), (0.24, 0.30, 0.036), "cast_iron", 0.005)
    box("PedalGuardHood", (0, -0.01, 0.078), (0.22, 0.24, 0.090), "ochre", 0.006, segments=2)
    box("PedalTreadle", (0, 0.03, 0.052), (0.14, 0.19, 0.026), "rubber", 0.003, (0.22, 0, 0))
    for i in range(4):
        box("TreadleRib", (0, -0.02 + i * 0.036, 0.066 - i * 0.007), (0.12, 0.012, 0.008), "cast_iron", 0.001, (0.22, 0, 0))
    # Rear brass air fitting (+Y Blender = -Z Godot = straight back toward Workbench!)
    flange_collar("PedalAirFitting", (0, 0.15, 0.038), 0.024, 0.032, "Y", "brass", 4)
    # Armored hose hugs floor straight back (+Y) to workbench leg and climbs cleanly into bench frame
    ribbed_hose(
        "PedalHose",
        [(0, 0.16, 0.036), (0, 0.42, 0.026), (0.04, 0.66, 0.030), (0.04, 0.68, 0.42), (0.04, 0.68, 0.88)],
        0.014,
        "rubber",
        "cast_iron",
        3,
    )


def opener_inline():
    # Redesigned C-Frame Pass-Through Inline Automatic Press!
    # Mounted at (2.65, 0.80, -2.42) with rotation_y = -90 deg:
    # - Roller bed runs along Blender X in [-0.50, +0.50] (= World Z in [-2.92, -1.92], North-South!)
    # - Width along Blender Y in [-0.475, +0.475] (= World X in [2.175, 3.125])
    # - East (+Y Blender) = Right wall side (full rail + heavy C-Frame cantilever columns!)
    # - West (-Y Blender) = Central aisle side (open low-profile side-entry sill for Flipper!)
    # - Roller tops at Z = -0.030 (= world Y = 0.770), floor at Z = -0.800
    for y in (-0.475, 0.475):
        for x in (-0.42, 0.42):
            box("GantryFloorLeg", (x, y, -0.42), (0.068, 0.068, 0.76), "enamel", 0.004)
            box("GantryShoe", (x, y, -0.75), (0.090, 0.090, 0.07), "cast_iron", 0.003)
            box("GantryAnchor", (x, y, -0.790), (0.16, 0.16, 0.020), "cast_iron", 0.003)
            bolts(-0.777, [(x - 0.05, y - 0.05), (x + 0.05, y - 0.05), (x - 0.05, y + 0.05), (x + 0.05, y + 0.05)], 0.009)
        box("BedSideGirder", (0, y, -0.130), (1.00, 0.072, 0.17), "enamel", 0.005)
        box("BottomFlange", (0, y * 0.96, -0.215), (0.98, 0.095, 0.026), "cast_iron", 0.003)
        box("LowerBrace", (0, y, -0.58), (0.80, 0.052, 0.052), "cast_iron", 0.003)
    for x in (-0.42, 0.42):
        box("CrossTieY", (x, 0, -0.58), (0.052, 0.88, 0.052), "cast_iron", 0.003)

    # Roller deck running along Blender X (roller axes along Y)
    box("RollerSubframe", (0, 0, -0.135), (0.98, 0.86, 0.065), "steel", 0.004)
    for i in range(9):
        x = (i - 4) * 0.108
        drum("PressRoller", (x, 0, -0.058), 0.028, 0.84, "steel", "Y", 16, 0.002)

    # East (+Y) full wall-side guide rail; West (-Y) aisle-side open low-profile transfer sill
    box("EastGuideSkirt", (0, 0.475, -0.008), (0.98, 0.046, 0.074), "steel", 0.004)
    box("EastGuideCap", (0, 0.475, 0.038), (0.98, 0.056, 0.022), "ochre", 0.004)
    for x in (-0.42, 0.42):
        box("WestEntryCorner", (x, -0.475, -0.008), (0.14, 0.052, 0.074), "ochre", 0.004)
        box("WestCornerBracket", (x, -0.475, -0.068), (0.15, 0.062, 0.056), "cast_iron", 0.003)
    box("WestEntrySill", (0, -0.485, -0.042), (0.76, 0.092, 0.032), "steel", 0.003)
    hazard_strip("WestEntryHazard", (0, -0.515, -0.130), 0.72, 0.052, 0.012, "X", 6)

    # Bolted end coupling flanges at X = ±0.50 (South -> Chute, North -> LiftTower)
    for x in (-0.50, 0.50):
        box("CouplingFlange", (x, 0, -0.110), (0.034, 0.96, 0.16), "cast_iron", 0.003)

    # Heavy gusseted rear C-Frame cantilever columns on East (+Y = +0.46) side!
    for x in (-0.38, 0.38):
        box("CFrameBase", (x, 0.46, -0.02), (0.15, 0.18, 0.05), "cast_iron", 0.004)
        box("CFrameSpine", (x, 0.46, 0.37), (0.115, 0.15, 0.78), "enamel", 0.006)
        box("CFrameArm", (x, 0.22, 0.675), (0.115, 0.56, 0.16), "enamel", 0.006)
        rod("CFrameGusset", (x, 0.42, 0.42), (x, 0.12, 0.62), 0.026, "cast_iron", 10)
        box("CFrameTrim", (x, 0.54, 0.37), (0.040, 0.020, 0.68), "ochre", 0.003)

    # South-East steel tube-mount cradle + exhaust standpipe supporting AutoRedTube at (X=+0.45, Y=+0.48)
    box("TubeCradleArm", (0.45, 0.475, -0.14), (0.16, 0.18, 0.065), "cast_iron", 0.004)
    flange_collar("TubeMountCollar", (0.45, 0.48, -0.095), 0.125, 0.045, "Z", "ochre", 8)
    drum("TubeExhaustRiser", (0.45, 0.48, -0.445), 0.068, 0.69, "steel", "Z", 18)
    flange_collar("TubeFloorFlange", (0.45, 0.48, -0.78), 0.115, 0.036, "Z", "cast_iron", 6)

    _opener_bridge_and_head()

    # East-facing (+Y Blender -> +X World aisle-facing) AUTO STATION marquee + gauge + green lamp
    box("AutoControlBox", (0, 0.155, 0.675), (0.44, 0.038, 0.118), "cast_iron", 0.005)
    label("AUTO STATION", (0, 0.177, 0.658), 0.036, True, rot_z=math.pi)
    gauge_dial((-0.32, 0.152, 0.675), 0.034, "Y", sign=+1.0)
    drum("AutoBezel", (0.32, 0.152, 0.675), 0.030, 0.020, "brass", "Y", 14)
    drum("AutoPilot", (0.32, 0.162, 0.675), 0.020, 0.018, "green", "Y", 14)


def laser():
    # Optical CO2 Laser Turret matching icon_laser_cutter.svg (stepped steel & crimson head + downward coaxial nozzle!)
    box("MountPlate", (0, 0, 0.112), (0.22, 0.18, 0.024), "cast_iron", 0.003)
    bolts(0.128, [(-0.082, -0.066), (0.082, -0.066), (-0.082, 0.066), (0.082, 0.066)], 0.010, mat="brass")
    # Forward-cantilevered optical turret carriage so nozzle aims straight down ahead of press lip!
    box("TurretCradle", (0, -0.04, 0.142), (0.16, 0.24, 0.045), "cast_iron", 0.004)
    box("TurretCollarRed", (0, -0.065, 0.180), (0.228, 0.218, 0.046), "terracotta", 0.005, segments=2)
    box("TurretUpperShell", (0, -0.065, 0.248), (0.224, 0.214, 0.095), "steel", 0.008, segments=2)
    # Centered spindle hub & corner deck bolts on top (icon_laser_cutter.svg!)
    box("SpindleMountHub", (0, -0.065, 0.312), (0.115, 0.115, 0.038), "cast_iron", 0.004)
    box("SpindleHubCap", (0, -0.065, 0.334), (0.088, 0.088, 0.014), "steel", 0.003)
    # Cooling vent louvers on both sides (±X)
    for sx in (-1, 1):
        for zv in (0.228, 0.262):
            box("TurretVentBar", (sx * 0.114, -0.065, zv), (0.010, 0.14, 0.016), "cast_iron", 0.002)
    # Front warning optic lens bezel & crimson core
    drum("OpticBezel", (0, -0.175, 0.245), 0.038, 0.022, "cast_iron", "Y", 18, 0.003)
    drum("OpticWarningJewel", (0, -0.186, 0.245), 0.024, 0.016, "red", "Y", 16, 0.002)
    # Coaxial tapered downward focusing nozzle peeking cleanly beneath a solid collar boss (y=-0.125)
    drum("NozzleBossCollar", (0, -0.125, 0.152), 0.052, 0.022, "cast_iron", "Z", 18, 0.002)
    cone("FocusNozzleUpper", (0, -0.125, 0.115), 0.028, 0.048, 0.075, "steel", "Z", 18)
    cone("FocusNozzleTip", (0, -0.125, 0.056), 0.014, 0.026, 0.048, "cast_iron", "Z", 16)
    drum("LaserAperture", (0, -0.125, 0.028), 0.013, 0.014, "red", "Z", 14)
    ribbed_hose("LaserFiber", [(0, 0.04, 0.24), (-0.06, 0.13, 0.20), (-0.06, 0.14, 0.05)], 0.012, "rubber", "brass", 2)


def hydraulic():
    # Sculpted Forged-Steel Pincer Shears + Central Hydraulic Actuator matching icon_hydraulic_cutters.svg!
    box("MountPlate", (0, 0, 0.112), (0.22, 0.18, 0.024), "cast_iron", 0.003)
    box("PumpHousing", (0, 0.01, 0.178), (0.23, 0.16, 0.110), "ochre", 0.007, segments=2)
    # Twin front mounting bolts on ochre manifold (icon_hydraulic_cutters.svg!)
    for bx in (-0.070, 0.070):
        drum("ManifoldBolt", (bx, -0.072, 0.195), 0.016, 0.016, "cast_iron", "Y", 12, 0.002)
    drum("FluidReservoir", (-0.088, -0.055, 0.180), 0.024, 0.085, "glass_dark", "Z", 14)
    gauge_dial((0.0, -0.075, 0.172), 0.026, "Y", sign=-1.0)

    # Angled shear head turret pitched proudly forward-upward so pincer silhouette reads from front & 3/4 view!
    tilt = 0.26
    box("ShearHeadClevis", (0, 0.0, 0.248), (0.17, 0.10, 0.042), "cast_iron", 0.004)
    # Center chrome hydraulic actuator cylinder + clevis hub
    rod("ActuatorRam", (0, -0.005, 0.235), (0, -0.032, 0.345), 0.019, "steel", 14)
    drum("ClevisCenterPin", (0, -0.032, 0.345), 0.022, 0.058, "steel", "Y", 14)

    # Sculpted sweeping curved forged-steel pincer jaws (2.5D bmesh extrusion, aligned flush at same pivot!)
    jaw_l = [(-0.082, 0.0), (-0.044, 0.005), (-0.006, 0.175), (-0.042, 0.148), (-0.095, 0.068)]
    jaw_r = [(0.082, 0.0), (0.044, 0.005), (0.006, 0.175), (0.042, 0.148), (0.095, 0.068)]
    edge_l = [(-0.048, 0.022), (-0.036, 0.016), (-0.006, 0.175), (-0.026, 0.156)]
    edge_r = [(0.048, 0.022), (0.036, 0.016), (0.006, 0.175), (0.026, 0.156)]
    for pts, mat, name in (
        (jaw_l, "steel", "ShearJawLeft"),
        (jaw_r, "steel", "ShearJawRight"),
        (edge_l, "cream_paint", "ShearBevelLeft"),
        (edge_r, "cream_paint", "ShearBevelRight"),
    ):
        j_obj = sculpt_poly(name, pts, 0.024 if "Jaw" in name else 0.027, axis="Y", at=(0, -0.018, 0.275), material=mat, bevel=0.003)
        j_obj.rotation_euler.x = tilt

    # Heavy fixed side clevis brackets + chrome link arms + brass pivot hubs
    for sx in (-1, 1):
        rod("ClevisSupport", (sx * 0.066, 0.015, 0.235), (sx * 0.068, -0.012, 0.282), 0.018, "cast_iron", 10)
        rod("ClevisToggle", (0, -0.032, 0.345), (sx * 0.062, -0.016, 0.305), 0.013, "cast_iron", 10)
        drum("JawPivotHub", (sx * 0.068, -0.014, 0.285), 0.025, 0.044, "steel", "Y", 14)
        drum("JawPivotPin", (sx * 0.068, -0.014, 0.285), 0.011, 0.052, "brass", "Y", 10)
    ribbed_hose("HydraulicLine", [(-0.07, 0.08, 0.18), (-0.11, 0.18, 0.15), (-0.08, 0.22, 0.05)], 0.015, "rubber", "brass", 2)


# ---------------------------------------------------------------------------
# 8. CONFISCATOR ARM (Articulated Counterweighted Industrial Manipulator)
# ---------------------------------------------------------------------------

def arm():
    # Heavy cast-iron rail-carriage base & ribbed turret column
    box("FloorAnchorPlate", (0, 0, 0.018), (0.48, 0.48, 0.036), "cast_iron", 0.005)
    bolts(0.038, [(-0.18, -0.18), (0.18, -0.18), (-0.18, 0.18), (0.18, 0.18)], 0.012, mat="brass")
    box("BasePlinth", (0, 0, 0.09), (0.34, 0.34, 0.11), "enamel", 0.008)
    hazard_strip("BaseHazard", (0, -0.174, 0.09), 0.30, 0.048, 0.010, "X", 4)
    drum("PedestalColumn", (0, 0, 0.58), 0.112, 0.94, "enamel", "Z", 22)
    for z_r in (0.28, 0.56, 0.84):
        drum("ColumnRing", (0, 0, z_r), 0.128, 0.036, "cast_iron", "Z", 20)
    box("ControlCabinet", (0, -0.145, 0.68), (0.22, 0.12, 0.26), "cast_iron", 0.005)
    drum("StatusLED", (0, -0.208, 0.75), 0.020, 0.016, "green", "Y", 12)
    gauge_dial((0, -0.208, 0.66), 0.030, "Y", sign=-1.0)

    # Turret swivel collar at Z = 1.12
    drum("TurretSwivel", (0, 0, 1.10), 0.142, 0.11, "cast_iron", "Z", 22)
    drum("TurretRing", (0, 0, 1.16), 0.132, 0.035, "brass", "Z", 20)
    fixed = set(bpy.context.scene.objects)

    # Articulated counterweighted dual-link manipulator arm reaching +0.62m (+X Blender -> -X World)
    j0 = (0.0, 0.0, 1.20)
    j1 = (0.06, 0.04, 1.56)
    j2 = (0.44, 0.05, 1.64)
    j3 = (0.62, -0.02, 1.40)

    # Rear counterweight housing behind shoulder
    box("ShoulderCounterweight", (-0.14, 0.0, 1.24), (0.22, 0.18, 0.16), "ochre", 0.010)
    drum("ShoulderServo", (0.0, -0.11, 1.22), 0.072, 0.085, "cast_iron", "Y", 18)

    # Twin-spar lower boom + hydraulic assist piston
    for dy in (-0.048, 0.048):
        rod("LowerBoomSpar", (j0[0], j0[1] + dy, j0[2]), (j1[0], j1[1] + dy, j1[2]), 0.030, "ochre", 14)
    rod("AssistCylinder", (-0.06, 0.0, 1.26), (0.04, 0.02, 1.49), 0.026, "steel", 12)

    # Upper forearm (brushed steel matching icon_confiscator!) + ribbed cable loom over elbow
    rod("UpperBoom", j1, j2, 0.048, "ochre", 16)
    rod("ForearmBoom", j2, j3, 0.042, "steel", 16)
    for j in (j2, j3):
        drum("JointHousing", j, 0.072, 0.105, "cast_iron", "Y", 18)
        drum("ServoCap", (j[0], j[1] - 0.058, j[2]), 0.050, 0.024, "brass", "Y", 16)
    drum("JointHousing", j1, 0.080, 0.122, "cast_iron", "Y", 18)
    drum("ServoCap", (j1[0], j1[1] - 0.066, j1[2]), 0.055, 0.024, "brass", "Y", 16)
    ribbed_hose("ArmCableLoom", [(-0.04, 0.08, 1.22), (0.06, 0.10, 1.62), (0.44, 0.11, 1.70), (0.60, 0.05, 1.44)], 0.016, "rubber", "cast_iron", 3)

    # Iconic Terracotta Horseshoe / U-Yoke Electromagnet Gripper Head (matching icon_confiscator.svg!)
    # Top riveted steel yoke clamp collar bolted straight onto wrist gimbal
    box("MagnetYokeBracket", (0.62, -0.02, 1.388), (0.095, 0.092, 0.048), "steel", 0.004)
    drum("MagnetYokePin", (0.62, -0.068, 1.388), 0.016, 0.012, "cast_iron", "Y", 12)
    u_pts = []
    for i in range(13):
        a = math.radians(180 - i * 15)
        u_pts.append((0.082 * math.cos(a), 0.082 * math.sin(a)))
    for i in range(12, -1, -1):
        a = math.radians(180 - i * 15)
        u_pts.append((0.044 * math.cos(a), 0.044 * math.sin(a)))
    sculpt_poly("MagnetYoke", u_pts, 0.082, axis="Y", at=(0.62, -0.02, 1.315), material="terracotta", bevel=0.004)
    # Left & Right pole legs descending to chamfered silver Pole Shoes at z = 1.25..1.32
    for px in (0.558, 0.682):
        box("MagnetPoleLeg", (px, -0.02, 1.298), (0.042, 0.082, 0.042), "terracotta", 0.003)
        box("MagnetPoleShoe", (px, -0.02, 1.264), (0.052, 0.088, 0.028), "steel", 0.004)
    drum("MagnetCoilLED", (0.62, -0.070, 1.372), 0.012, 0.012, "red", "Y", 10)
    moving = list(set(bpy.context.scene.objects) - fixed)
    # Preserve exact animated pivot names "ClawJawLeft" & "ClawJawRight" nested cleanly beneath the pole shoes!
    for jaw_name, x in (("ClawJawLeft", 0.56), ("ClawJawRight", 0.68)):
        finger = box("JawFinger", (x, -0.02, 1.238), (0.024, 0.048, 0.052), "steel", 0.003)
        pad = box("JawPad", (x, -0.02, 1.208), (0.022, 0.044, 0.016), "rubber", 0.002)
        moving.append(pivot(jaw_name, (x, -0.02, 1.26), [finger, pad]))
    pivot("Mechanism", (0, 0, 0), moving)


# ---------------------------------------------------------------------------
# 9. ARCHIVE CHUTE (North-Feeding Powered Intake Flush with Workbench!)
# ---------------------------------------------------------------------------

def chute():
    # Origin at floor (2.65, 0, -1.49), unrotated (0 deg):
    # - Blender -Y (Godot +Z) = Workbench North edge at Y = -0.43 (world Z = -1.06)
    # - Blender +Y (Godot -Z) = North discharge at Y = +0.43 (world Z = -1.92, mating InlineOpener / WorkshopFull!)
    # - Blender -X = West (aisle-facing), +X = East (wall-facing)
    for x in (-0.475, 0.475):
        side = -1 if x < 0 else 1
        for y in (-0.34, 0.34):
            a_frame_leg((x, y), 0.585, -side, 0.064, 0.15, "enamel")
        box("LegTieX", (x, 0.0, 0.22), (0.050, 0.66, 0.050), "cast_iron", 0.003)
        # Side girder C-channel + guide rail
        box("SideChannel", (x, 0.0, 0.67), (0.072, 0.86, 0.17), "enamel", 0.005)
        box("SideFlange", (x, 0.0, 0.585), (0.090, 0.84, 0.024), "cast_iron", 0.003)
        box("SideSkirt", (x, 0.0, 0.794), (0.046, 0.86, 0.076), "steel", 0.004)
        box("SideCap", (x, 0.0, 0.840), (0.056, 0.86, 0.022), "ochre", 0.005, segments=2)

    for y in (-0.34, 0.34):
        box("LegTieY", (0, y, 0.22), (0.88, 0.050, 0.050), "cast_iron", 0.003)

    # Roller pan + 8 North-feeding powered galvanized rollers (roller tops at Z = 0.770!)
    box("ChutePan", (0, 0.0, 0.680), (0.88, 0.84, 0.050), "steel", 0.004)
    for i in range(8):
        y = (i - 3.5) * 0.104
        drum("ChuteRoller", (0.0, y, 0.742), 0.028, 0.84, "steel", "X", 16, 0.002)

    # Under-deck visible chain-drive gearbox, exposed side sprocket & steel roller drive accents
    box("DriveGearbox", (0.22, 0.0, 0.54), (0.24, 0.30, 0.16), "cast_iron", 0.005)
    drum("DriveMotor", (-0.06, 0.0, 0.54), 0.078, 0.24, "ochre", "X", 18)
    for i in range(4):
        box("ChuteBoltBoss", (-0.515, -0.32 + i * 0.21, 0.68), (0.014, 0.022, 0.022), "brass", 0.002)
    for y_r in (-0.34, 0.34):
        drum("RollerAxleCap", (-0.516, y_r, 0.742), 0.018, 0.016, "ochre", "X", 12)

    # South (-Y) flared stainless loading lip flush with Workbench north edge
    box("WorkbenchIntakeLip", (0.0, -0.46, 0.785), (0.86, 0.12, 0.028), "steel", 0.004, (-0.18, 0, 0))
    box("SouthApron", (0.0, -0.43, 0.67), (0.94, 0.044, 0.17), "cast_iron", 0.004)

    # North (+Y) bolted discharge flange mating InlineOpener / WorkshopFull at Y = +0.43
    box("DischargeFlange", (0.0, 0.43, 0.685), (0.96, 0.036, 0.16), "cast_iron", 0.003)

    # West (-X) aisle-facing nameplate & amber ready indicator
    box("WestPlacard", (-0.518, 0.0, 0.67), (0.016, 0.52, 0.105), "cast_iron", 0.003)
    label("ARCHIVE CHUTE", (-0.529, 0.0, 0.655), 0.038, True, rot_z=-math.pi / 2)
    drum("ChuteReadyLamp", (-0.520, -0.32, 0.67), 0.020, 0.016, "amber", "X", 12)


def chute_press_bridge():
    # Sleek bolted steel coupling collar & transition roller spanning Chute -> InlineOpener seam (Y = +0.43)
    for x in (-0.475, 0.475):
        box("CouplingClamp", (x, 0.43, 0.67), (0.095, 0.11, 0.19), "cast_iron", 0.004)
        box("CouplingRailBridge", (x, 0.43, 0.81), (0.062, 0.10, 0.085), "ochre", 0.004)
    drum("SeamRoller", (0.0, 0.43, 0.742), 0.026, 0.84, "steel", "X", 16, 0.002)


# ---------------------------------------------------------------------------
# 10. MANUAL REVIEW RACK (Industrial Customs Inspection / Hold Desk)
# ---------------------------------------------------------------------------

def review_rack():
    # Tubular steel frame + lower binder shelf + warm wooden writing ledge + luggage cradle
    for x in (-0.36, 0.36):
        for y in (-0.32, 0.32):
            a_frame_leg((x, y), 0.76, -1 if x > 0 else 1, 0.054, 0.13, "cast_iron")
        box("SideBrace", (x, 0, 0.24), (0.040, 0.62, 0.040), "cast_iron", 0.003)
        box("RackSideRail", (x, 0, 0.855), (0.048, 0.70, 0.13), "ochre", 0.005)
    for y in (-0.32, 0.32):
        box("CrossBrace", (0, y, 0.24), (0.70, 0.040, 0.040), "cast_iron", 0.003)

    # Lower storage shelf with stacked inspection binders/clipboards
    box("LowerShelf", (0, 0, 0.265), (0.70, 0.62, 0.026), "steel", 0.003)
    for i, mat in enumerate(("ochre", "enamel", "bakelite")):
        box("HoldBinder", (-0.18 + i * 0.09, 0.06, 0.38), (0.055, 0.26, 0.21), mat, 0.003)
    box("ClipboardStack", (0.18, -0.04, 0.295), (0.22, 0.30, 0.036), "wood_warm", 0.003)

    # Luggage cradle deck + warm oak front writing lip
    box("RackDeck", (0, 0, 0.785), (0.74, 0.68, 0.048), "enamel", 0.005)
    box("RackMat", (0, 0.02, 0.816), (0.66, 0.56, 0.020), "rubber", 0.003)
    box("WritingLedge", (0, -0.35, 0.80), (0.76, 0.11, 0.034), "wood_warm", 0.005)
    box("BackStop", (0, 0.33, 0.865), (0.74, 0.048, 0.13), "cast_iron", 0.004)
    hazard_strip("FrontHazard", (0, -0.395, 0.785), 0.68, 0.030, 0.010, "X", 6)

    # Overhead framed retro marquee + amber hold beacon + gooseneck lamp stub
    for x in (-0.33, 0.33):
        rod("SignPost", (x, 0.32, 0.86), (x, 0.32, 1.24), 0.020, "steel", 12)
    box("SignPlate", (0, 0.32, 1.16), (0.72, 0.038, 0.145), "cast_iron", 0.005)
    box("SignTrimTop", (0, 0.32, 1.24), (0.76, 0.052, 0.024), "ochre", 0.004)
    label("MANUAL REVIEW", (0, 0.297, 1.145), 0.042, True)
    caged_beacon((0.28, 0.32, 1.252), "amber", 0.62)


# ---------------------------------------------------------------------------
# 11. AMENITIES (Cozy Break-Nook Coffee Credenza, Tape Deck, Cassette Caddy, Desk Fan)
# ---------------------------------------------------------------------------

def coffee_maker():
    # Cozy retro workshop break credenza (0.54 x 0.44 x 0.82m) matching Workbench wood & steel
    for x in (-0.23, 0.23):
        for y in (-0.18, 0.18):
            floor_leg((x, y), 0.79, 0.038, 0.076, "cast_iron")
    box("CabinetLowerShelf", (0, 0, 0.22), (0.48, 0.38, 0.024), "steel", 0.003)
    # Enclosed upper drawer cabinet
    box("CabinetBody", (0, 0, 0.67), (0.49, 0.39, 0.22), "enamel", 0.005)
    box("DrawerFace", (0, -0.198, 0.67), (0.43, 0.018, 0.16), "enamel", 0.003)
    rod("DrawerHandle", (-0.08, -0.222, 0.67), (0.08, -0.222, 0.67), 0.008, "brass", 10)
    # Warm varnished oak countertop + rear backsplash rim
    box("CounterTop", (0, 0, 0.805), (0.54, 0.44, 0.038), "wood_warm", 0.006, segments=2)
    box("BackSplash", (0, 0.205, 0.855), (0.54, 0.024, 0.068), "wood_warm", 0.004)

    # Lower shelf props: retro coffee bean tin & stacked ceramic mugs
    drum("CoffeeTin", (-0.13, 0.02, 0.315), 0.062, 0.165, "ochre", "Z", 18)
    drum("TinLid", (-0.13, 0.02, 0.402), 0.065, 0.016, "cast_iron", "Z", 18)
    for i, dx in enumerate((0.06, 0.16)):
        drum("SpareMug", (dx, -0.02, 0.278), 0.040, 0.088, "ceramic", "Z", 16)
    drum("StackedMug", (0.11, -0.02, 0.366), 0.040, 0.086, "ceramic", "Z", 16)

    # Detailed 1980s Commercial Drip Coffee Brewer on countertop (z0 = 0.824)
    z0 = 0.824
    bx = -0.06
    box("BrewerBase", (bx, 0.01, z0 + 0.032), (0.28, 0.28, 0.064), "bakelite", 0.006, segments=2)
    drum("HotplateRing", (bx, -0.045, z0 + 0.068), 0.082, 0.012, "cast_iron", "Z", 20)
    drum("HotplateTrim", (bx, -0.045, z0 + 0.068), 0.088, 0.008, "brass", "Z", 20)
    # Brushed stainless cylindrical water boiler column
    drum("BoilerColumn", (bx, 0.085, z0 + 0.21), 0.086, 0.30, "steel", "Z", 22)
    drum("BoilerBandTop", (bx, 0.085, z0 + 0.32), 0.090, 0.018, "brass", "Z", 22)
    # Overhanging brew head with steel cap, bright indicator, crimson power switch & water sight gauge (icon_coffee_maker!)
    box("BrewHead", (bx, -0.01, z0 + 0.37), (0.27, 0.28, 0.088), "bakelite", 0.007, segments=2)
    box("BrewHeadTopCap", (bx, -0.01, z0 + 0.420), (0.26, 0.27, 0.020), "steel", 0.004)
    box("BrewFrontFascia", (bx, -0.152, z0 + 0.370), (0.23, 0.012, 0.056), "steel", 0.003)
    cone("FilterFunnel", (bx, -0.045, z0 + 0.302), 0.024, 0.068, 0.058, "cast_iron", "Z", 18)
    box("PowerToggle", (bx + 0.065, -0.160, z0 + 0.370), (0.028, 0.018, 0.036), "terracotta", 0.002)
    drum("WarmerPilotBezel", (bx - 0.065, -0.158, z0 + 0.370), 0.022, 0.014, "cast_iron", "Y", 14)
    drum("WarmerPilot", (bx - 0.065, -0.164, z0 + 0.370), 0.015, 0.014, "amber", "Y", 12)
    # Vertical sight-glass housing anchored firmly into BoilerColumn, BrewerBase & BrewHead (icon_coffee_maker!)
    box("WaterSightHousing", (bx - 0.082, 0.020, z0 + 0.21), (0.044, 0.130, 0.29), "cast_iron", 0.004)
    box("WaterSightRecess", (bx - 0.082, -0.044, z0 + 0.21), (0.032, 0.008, 0.175), "rubber", 0.002)
    for cap_z in (z0 + 0.120, z0 + 0.300):
        box("SightFerrule", (bx - 0.082, -0.045, cap_z), (0.036, 0.014, 0.012), "brass", 0.002)
    for iz in range(3):
        box("WaterGaugeBar", (bx - 0.082, -0.048, z0 + 0.165 + iz * 0.042), (0.028, 0.010, 0.024), "cream_paint", 0.002)
    # Expressive brewed coffee-filled glass carafe + cream lid collar + ochre hotplate glow rim
    drum("HotplateGlowRim", (bx, -0.045, z0 + 0.068), 0.094, 0.010, "ochre", "Z", 22)
    cone("CarafeCoffeeFill", (bx, -0.045, z0 + 0.118), 0.074, 0.064, 0.088, "carafe_brew", "Z", 20)
    cone("CarafeBodyUpper", (bx, -0.045, z0 + 0.178), 0.064, 0.054, 0.048, "glass_dark", "Z", 20)
    drum("CarafeCollar", (bx, -0.045, z0 + 0.214), 0.058, 0.024, "cream_paint", "Z", 18)
    elbow_pipe("CarafeHandle", [(bx + 0.056, -0.045, z0 + 0.215), (bx + 0.115, -0.045, z0 + 0.18), (bx + 0.105, -0.045, z0 + 0.11), (bx + 0.070, -0.045, z0 + 0.095)], 0.011, "bakelite", 3, 10)
    # Ready ceramic mug + sugar jar beside brewer
    drum("ServingMug", (0.16, -0.05, z0 + 0.048), 0.044, 0.094, "ceramic", "Z", 18)
    drum("CoffeeSurface", (0.16, -0.05, z0 + 0.092), 0.037, 0.004, "bakelite", "Z", 16)
    drum("SugarJar", (0.16, 0.09, z0 + 0.055), 0.046, 0.108, "ceramic", "Z", 16)
    drum("SugarLid", (0.16, 0.09, z0 + 0.114), 0.048, 0.014, "wood_warm", "Z", 16)


def tape_deck():
    # Compact 1980s retro-industrial radio-cassette boombox (already high craft — preserved!)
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
    for i in range(6):
        box("HeatsinkFin", (-0.125 + i * 0.016, 0.106, 0.072), (0.005, 0.010, 0.076), "steel", 0.001)
    box("SpecPlate", (0.025, 0.106, 0.074), (0.088, 0.004, 0.052), "steel", 0.001)
    bolts(0.1095, [(0.025 + dx, 0.1095, 0.074 + dz) for dx in (-0.036, 0.036) for dz in (-0.018, 0.018)], 0.0028, axis="Y")
    box("PowerSocket", (0.122, 0.106, 0.038), (0.030, 0.008, 0.020), "rubber", 0.002)
    for px in (0.116, 0.128):
        drum("PowerPin", (px, 0.109, 0.038), 0.0022, 0.010, "steel", "Y", 8, 0.0005)
    box("FacePanel", (0, -0.104, 0.072), (0.344, 0.012, 0.106), "steel", 0.003)
    bolts(-0.111, [(x, -0.111, z) for x in (-0.162, 0.162) for z in (0.028, 0.116)], 0.0035, axis="Y")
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
    box("DialHousing", (0, -0.111, 0.106), (0.114, 0.008, 0.022), "bakelite", 0.002)
    box("DialBacklight", (0, -0.114, 0.106), (0.104, 0.004, 0.014), "amber", 0.001)
    for i in range(9):
        box("DialTick", (-0.044 + i * 0.011, -0.1162, 0.106), (0.0018, 0.002, 0.009), "bakelite", 0.0003)
    box("DialNeedle", (0.014, -0.117, 0.106), (0.003, 0.003, 0.016), "red", 0.0005)
    drum("PowerLED", (-0.063, -0.112, 0.114), 0.0030, 0.006, "green", "Y", 10)
    for i, mat in enumerate(("green", "amber", "red")):
        drum("SignalLED", (0.063, -0.112, 0.098 + i * 0.008), 0.0022, 0.005, mat, "Y", 8)
    box("CassetteBezel", (0, -0.111, 0.056), (0.114, 0.008, 0.056), "ochre", 0.002)
    box("CassetteWell", (0, -0.114, 0.056), (0.102, 0.006, 0.046), "rubber", 0.001)
    box("CassetteBody", (0, -0.115, 0.056), (0.092, 0.006, 0.038), "bakelite", 0.001)
    box("CassetteLabel", (0, -0.1178, 0.066), (0.076, 0.002, 0.010), "ceramic", 0.0005)
    box("TapeWindow", (0, -0.1178, 0.052), (0.052, 0.002, 0.014), "rubber", 0.0005)
    for x in (-0.020, 0.020):
        drum("TapeSpool", (x, -0.1185, 0.052), 0.0085, 0.004, "ceramic", "Y", 12, 0.0008)
        drum("SpoolCore", (x, -0.1195, 0.052), 0.0038, 0.005, "bakelite", "Y", 8, 0.0004)
    label("TR-60", (0, -0.118, 0.021), 0.013, True)
    for x in (-0.152, 0.152):
        drum("JackCollar", (x, -0.111, 0.022), 0.005, 0.005, "steel", "Y", 12, 0.0008)
        drum("JackBore", (x, -0.1135, 0.022), 0.0026, 0.003, "rubber", "Y", 10, 0.0003)
    box("BandTray", (-0.132, -0.058, 0.138), (0.044, 0.020, 0.004), "rubber", 0.001)
    box("BandSwitch", (-0.140, -0.058, 0.143), (0.014, 0.014, 0.009), "ochre", 0.0015)
    for i, mat in enumerate(("red", "ceramic", "ceramic", "ceramic", "ochre")):
        h = 0.014 if i == 2 else 0.011
        box("TransportKey", ((i - 2) * 0.025, -0.062, 0.137 + h * 0.5), (0.019, 0.030, h), mat, 0.002)
    for x, r, tick_mat in ((0.114, 0.018, "ochre"), (0.152, 0.013, "mark")):
        drum("ControlCollar", (x, -0.058, 0.139), r * 1.15, 0.004, "steel", "Z", 18, 0.001)
        drum("ControlKnob", (x, -0.058, 0.146), r, 0.014, "bakelite", "Z", 18, 0.002)
        box("KnobPointer", (x, -0.058 - r * 0.55, 0.153), (0.003, r * 0.6, 0.002), tick_mat, 0.0005)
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
    # Iconic retro 1980s cassettes fanned cleanly in walnut desk rack with cream labels & dual reels (icon_cassette_set!)
    box("CaddyBase", (0, 0, 0.007), (0.146, 0.106, 0.014), "wood_warm", 0.003)
    for x in (-0.069, 0.069):
        box("CaddySide", (x, 0.004, 0.038), (0.010, 0.094, 0.056), "wood_warm", 0.002)
    for idx, (y_off, z_off, yaw, shell_mat, stripe_mat) in enumerate((
        (-0.024, 0.050, 0.09, "bakelite", "terracotta"),
        (0.006, 0.060, -0.06, "terracotta", "ochre"),
        (0.036, 0.070, 0.04, "enamel", "cream_paint"),
    )):
        rot = (-0.24, 0.0, yaw)
        rot_m = Euler(rot).to_matrix()
        origin = Vector((0.0, y_off, z_off))

        def place_sub(local_vec):
            return tuple(origin + rot_m @ Vector(local_vec))

        box("CassetteBody", tuple(origin), (0.112, 0.016, 0.072), shell_mat, 0.002, rot)
        box("CassetteBridge", place_sub((0.0, -0.0085, -0.025)), (0.074, 0.004, 0.018), shell_mat, 0.001, rot)
        box("CassetteLabel", place_sub((0.0, -0.0085, 0.004)), (0.094, 0.003, 0.042), "cream_paint", 0.0008, rot)
        box("CassetteStripe", place_sub((0.0, -0.010, 0.018)), (0.090, 0.002, 0.007), stripe_mat, 0.0005, rot)
        box("TapeWindow", place_sub((0.0, -0.010, 0.002)), (0.054, 0.0025, 0.016), "rubber", 0.0005, rot)
        for sx in (-0.020, 0.020):
            r_spool = drum("CassetteReel", place_sub((sx, -0.011, 0.002)), 0.0085, 0.004, "cream_paint", "Y", 12, 0.0005)
            r_spool.rotation_euler = (rot[0] + math.pi / 2, rot[1], rot[2])
            r_hub = drum("CassetteCore", place_sub((sx, -0.0125, 0.002)), 0.0038, 0.005, "cast_iron", "Y", 8, 0.0003)
            r_hub.rotation_euler = (rot[0] + math.pi / 2, rot[1], rot[2])


def fan():
    # Vintage cast-iron teardrop desk fan + Rubber Duck & Retro Camera souvenirs (icon_desk_fan.svg!)
    drum("FanBaseFoot", (0, 0.01, 0.016), 0.115, 0.032, "cast_iron", "Z", 22, 0.005)
    drum("FanBaseCollar", (0, 0.015, 0.038), 0.085, 0.024, "enamel", "Z", 20, 0.004)
    for i, mat in enumerate(("ceramic", "ochre", "brass")):
        box("SpeedSwitch", (-0.042 + i * 0.042, -0.065, 0.036), (0.022, 0.024, 0.014), mat, 0.002)
    rod("NeckPost", (0, 0.028, 0.042), (0, 0.020, 0.285), 0.020, "steel", 14)
    drum("TiltJoint", (0, 0.020, 0.285), 0.024, 0.048, "brass", "X", 14)
    drum("MotorHousing", (0, 0.020, 0.31), 0.056, 0.115, "cast_iron", "Y", 20)
    drum("OscillationKnob", (0, 0.055, 0.372), 0.014, 0.026, "brass", "Z", 12)

    # Domed front & rear wire safety cage
    for r, y_off in ((0.148, -0.065), (0.100, -0.092), (0.132, -0.028)):
        bpy.ops.mesh.primitive_torus_add(
            location=(0, y_off, 0.31), rotation=(math.pi / 2, 0, 0), major_radius=r, minor_radius=0.0042
        )
        apply_finish(bpy.context.object, "CageRing", "steel", 0.0, 1)
    for i in range(16):
        ang = i * math.tau / 16
        x, z = 0.148 * math.cos(ang), 0.148 * math.sin(ang)
        rod("CageWireFront", (0, -0.108, 0.31), (x, -0.065, 0.31 + z), 0.003, "steel", 8)
        rod("CageWireRear", (x, -0.065, 0.31 + z), (x * 0.45, -0.010, 0.31 + z * 0.45), 0.003, "steel", 8)
    drum("CageBadge", (0, -0.110, 0.31), 0.028, 0.010, "brass", "Y", 16)

    # Pitched brass/ochre blades inside "Rotor" pivot at (0, -0.075, 0.31)
    blades = [drum("RotorHub", (0, -0.075, 0.31), 0.028, 0.034, "brass", "Y", 16)]
    for i in range(4):
        ang = i * math.pi / 2
        b = box("FanBlade", (0.068 * math.cos(ang), -0.075, 0.31 + 0.068 * math.sin(ang)),
                (0.118, 0.006, 0.048), "ochre", 0.004)
        b.rotation_euler.y = -ang + 0.40
        blades.append(b)
    pivot("Rotor", (0, -0.075, 0.31), blades)

    # Compact flanking Souvenirs neatly nested inside desk clearance (±0.108m, slightly ahead of round base):
    # 1. Left souvenir: Miniature Rubber Ducky on slate desk coaster
    dx, dy = -0.106, -0.092
    box("DuckPad", (dx, dy, 0.005), (0.062, 0.054, 0.010), "slate_trim", 0.002)
    duck_prof = [(-0.024, 0.006), (0.022, 0.006), (0.018, 0.034), (0.004, 0.028), (-0.014, 0.028), (-0.026, 0.040)]
    sculpt_poly("DuckBody", duck_prof, 0.034, axis="Y", at=(dx, dy, 0.008), material="duck_yellow", bevel=0.004)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.017, location=(dx + 0.012, dy, 0.046))
    apply_finish(bpy.context.object, "DuckHead", "duck_yellow", 0.0, 1)
    box("DuckBeak", (dx + 0.028, dy, 0.044), (0.016, 0.016, 0.008), "terracotta", 0.002)
    drum("DuckEye", (dx + 0.019, dy - 0.014, 0.050), 0.003, 0.004, "cast_iron", "Y", 8)

    # 2. Right souvenir: Miniature Retro Film Camera on matching desk pad
    cx, cy = 0.110, -0.092
    box("CamPad", (cx, cy, 0.005), (0.068, 0.052, 0.010), "slate_trim", 0.002)
    box("CamBody", (cx, cy, 0.032), (0.062, 0.034, 0.042), "steel", 0.003)
    box("CamTopPlate", (cx, cy, 0.047), (0.063, 0.035, 0.014), "cast_iron", 0.002)
    box("CamViewfinder", (cx - 0.018, cy - 0.018, 0.047), (0.014, 0.004, 0.009), "cream_paint", 0.001)
    box("CamFlashBump", (cx + 0.016, cy, 0.058), (0.014, 0.018, 0.010), "ochre", 0.002)
    drum("CamLensRing", (cx, cy - 0.020, 0.028), 0.015, 0.016, "cast_iron", "Y", 16, 0.002)
    drum("CamLensGlass", (cx, cy - 0.028, 0.028), 0.009, 0.006, "glass_dark", "Y", 14, 0.001)


# ---------------------------------------------------------------------------
# 12. HANDHELD TOOLS & LOCK PROPS (Preserved)
# ---------------------------------------------------------------------------

def master_key():
    drum("KeyBow", (0, -0.041, 0), 0.024, 0.007, "ochre", "Z", 16)
    drum("KeyRingHole", (0, -0.053, 0), 0.008, 0.009, "steel", "Z", 12)
    box("KeyBlade", (0, 0.012, 0), (0.016, 0.076, 0.005), "steel", 0.001)
    for i in range(4):
        box("KeyBit", (0.010 + (i % 2) * 0.003, 0.012 + i * 0.009, 0), (0.011, 0.005, 0.005), "steel", 0.001)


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
    "master_key": master_key,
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


def _prepare_mesh_for_join(obj):
    """Convert CURVE/TEXT to MESH, bake modifiers, and normalize UV layer name."""
    if obj.type not in ("MESH", "CURVE", "FONT", "SURFACE"):
        return None
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    if obj.type != "MESH" or len(obj.modifiers) > 0:
        bpy.ops.object.convert(target="MESH")
        obj = bpy.context.view_layer.objects.active
    mesh = obj.data
    if mesh is not None:
        if len(mesh.uv_layers) == 0:
            mesh.uv_layers.new(name="UVMap")
        else:
            mesh.uv_layers[0].name = "UVMap"
    return obj


def _join_mesh_group(meshes, target_name, parent=None):
    """Join a list of MESH objects into a single multi-material mesh."""
    meshes = [m for m in meshes if m is not None and m.name in bpy.data.objects and m.type == "MESH"]
    if not meshes:
        return None
    if len(meshes) == 1:
        only = meshes[0]
        only.name = target_name
        return only
    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = target_name
    if parent is not None and joined.parent != parent:
        pose = joined.matrix_world.copy()
        joined.parent = parent
        joined.matrix_world = pose
    return joined


def join_scene_meshes(preserve_names=()):
    """Join static meshes into a single Body mesh and merge direct children per pivot."""
    preserve = set(preserve_names)
    # 1. Convert all curves/text and bake modifiers while preserving hierarchy.
    all_objs = list(bpy.context.scene.objects)
    for obj in all_objs:
        if obj.name in bpy.data.objects and obj.type in ("MESH", "CURVE", "FONT", "SURFACE"):
            _prepare_mesh_for_join(obj)

    bpy.context.view_layer.update()

    # 2. For each EMPTY pivot, merge ONLY its direct child MESH objects (not nested pivots).
    empties = [o for o in bpy.context.scene.objects if o.type == "EMPTY"]
    for empty in empties:
        direct_meshes = [
            c for c in list(empty.children)
            if c.type == "MESH" and c.name not in preserve
        ]
        if len(direct_meshes) > 1:
            _join_mesh_group(direct_meshes, f"{empty.name}Mesh", parent=empty)

    # 3. Merge all unparented MESH objects outside preserve_names into a single Body mesh.
    root_meshes = [
        o for o in list(bpy.context.scene.objects)
        if o.type == "MESH" and o.parent is None and o.name not in preserve
    ]
    if len(root_meshes) > 1:
        _join_mesh_group(root_meshes, "Body", parent=None)


def export(name, destination):
    dest = Path(destination)
    (dest / "src").mkdir(parents=True, exist_ok=True)
    gdignore = dest / "src" / ".gdignore"
    if not gdignore.exists():
        gdignore.write_text("", encoding="utf-8")
    if name in HANDHELD_MODELS:
        sys.path.insert(0, str(ROOT / "assets" / "3d" / "_shared" / "src"))
        from inspection_tools import build_tool
        from modeling import build_asset

        build_asset(dest / "src" / f"{name}.py", lambda root: build_tool(root, name))
        return

    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials()
    MODELS[name]()
    preserve = ("PassIndicator", "HoldIndicator") if name == "conveyor_analyzer" else ()
    join_scene_meshes(preserve_names=preserve)
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.preferences.filepaths.save_version = 0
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
