"""Generate the sorting equipment kits with Blender and export their packed GLBs."""

import math
from pathlib import Path

import bpy

SURFACES = {}
ROOT = Path(__file__).resolve().parents[4]
TEXTURES = ROOT / "assets" / "textures" / "automation"


def materials():
    for finish in ("enamel", "ochre", "steel", "rubber", "bakelite", "ceramic"):
        name = "equipment_" + finish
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
        SURFACES[finish] = mat
    for finish, rgb in (
        ("amber", (1.0, .34, .025)), ("red", (.8, .02, .015)), ("green", (.055, .82, .22)),
        ("violet", (.41, .10, .95)), ("mark", (.78, .73, .54)),
    ):
        mat = bpy.data.materials.new(finish)
        mat.diffuse_color = (*rgb, 1.0)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = mat.diffuse_color
        shader.inputs["Emission Color"].default_value = mat.diffuse_color
        shader.inputs["Emission Strength"].default_value = 0.08 if finish == "mark" else 1.5
        SURFACES[finish] = mat


def finish(obj, name, material, bevel=0.0):
    obj.name = name
    obj.data.materials.append(SURFACES[material])
    if bevel:
        modifier = obj.modifiers.new("Machined edges", "BEVEL")
        modifier.width = bevel
        modifier.segments = 3
        modifier = obj.modifiers.new("Weighted corners", "WEIGHTED_NORMAL")
        modifier.keep_sharp = True
    return obj


def box(name, at, size, material, bevel=.02):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=at)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(obj, name, material, bevel)


def drum(name, at, radius, depth, material, axis="Z", vertices=32):
    rotate = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=at, rotation=rotate[axis])
    obj = bpy.context.object
    for polygon in obj.data.polygons:
        polygon.use_smooth = len(polygon.vertices) == 4
    return finish(obj, name, material, min(radius * .12, depth * .10, .015))


def rod(name, start, end, radius, material="steel"):
    from mathutils import Vector
    a, b = Vector(start), Vector(end)
    result = drum(name, (a + b) * .5, radius, (b - a).length, material)
    result.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    return result


def label(body, at, size=.065, face=False):
    bpy.ops.object.text_add(location=at, rotation=(math.pi / 2, 0, 0) if face else (0, 0, 0))
    obj = bpy.context.object
    obj.data.body = body
    obj.data.align_x = "CENTER"
    obj.data.size = size
    obj.data.extrude = .00045
    bpy.ops.object.convert(target="MESH")
    return finish(bpy.context.object, "Stencil", "mark")


def bolts(z, points, radius=.018):
    for x, y in points:
        drum("Hex fastener", (x, y, z), radius, radius * .55, "steel", vertices=6)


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
    box("Lower chassis", (0, 0, height * .38), (width, depth, height * .76), color, min(.06, height * .19))
    box("Perimeter flange", (0, 0, height * .77), (width * 1.02, depth * 1.02, height * .20), "steel", .013)
    for x in (-width * .42, width * .42):
        for y in (-depth * .40, depth * .40):
            drum("Isolator", (x, y, height * .08), height * .18, height * .16, "rubber")
    bolts(height * .88, [(x, y) for x in (-width * .44, width * .44) for y in (-depth * .44, depth * .44)])


def turtle():
    chassis(1.04, 1.23, .36, "ochre")
    top_treads = []
    bottom_treads = []
    for x in (-.55, .55):
        box("Track loop", (x, 0, .19), (.23, 1.33, .34), "rubber", .10)
        for y in (-.45, -.22, 0, .22, .45):
            drum("Road wheel", (x * 1.19, y, .19), .125, .05, "steel", "X")
            drum("Hub cap", (x * 1.24, y, .19), .052, .025, "enamel", "X", 12)
        for i in range(15):
            y = (i - 7) * .079
            top_treads.append(box("Tread cleat", (x, y, .35), (.25, .029, .025), "rubber", .006))
            bottom_treads.append(box("Tread cleat", (x, y, .035), (.25, .029, .025), "rubber", .006))
    pivot("UpperTreads", (0, 0, 0), top_treads)
    pivot("LowerTreads", (0, 0, 0), bottom_treads)
    box("Ribbed shell", (0, -.04, .42), (.91, 1.03, .20), "enamel", .079)
    box("Rear equipment bumper", (0, -.67, .265), (.91, .087, .11), "ochre", .03)
    box("Battery door", (0, -.574, .396), (.57, .024, .17), "ochre", .016)
    for x in (-.31, .31):
        box("Fork guard", (x, .55, .29), (.075, .22, .101), "enamel", .02)
        drum("Tow point", (x, -.721, .264), .048, .037, "steel", "Y", 20)
        drum("Direction lamp", (x, .595, .372), .033, .025, "amber", "Y", 16)
    for x in (-.14, -.07, 0, .07, .14):
        box("Battery seam vent", (x, -.59, .411), (.027, .009, .056), "rubber", .003)
    for y in (-.34, -.20, -.06, .08, .22, .36):
        box("Load grip", (0, y, .531), (.72, .04, .025), "rubber", .009)
    scoop = []
    for x in (-.46, .46):
        box("Load retaining rail", (x, -.02, .57), (.05, .88, .10), "ochre")
        scoop.append(rod("Loading fork", (x * .82, .39, .36), (x * .82, .78, .095), .032))
    scoop.append(box("Scoop lip", (0, .77, .095), (.77, .17, .055), "steel"))
    pivot("Scoop", (0, .39, .36), scoop)
    drum("Beacon gasket", (.29, -.48, .56), .092, .038, "rubber")
    drum("Beacon lens", (.29, -.48, .624), .071, .10, "amber")
    label("T-01", (-.19, -.36, .537), .11)


def conveyor():
    for x in (-.48, .48):
        box("Side girder", (x, 0, .65), (.09, 4.1, .19), "enamel")
        for y in (-1.63, 0, 1.63):
            box("Leg", (x, y, .32), (.085, .10, .64), "steel", .012)
            box("Anchor foot", (x, y, .025), (.23, .24, .05), "rubber", .008)
    box("Endless rubber belt", (0, 0, .706), (.88, 3.97, .09), "rubber", .032)
    slats = [box("Belt rib", (0, (i - 17.5) * .106, .756), (.85, .016, .014), "rubber", .004)
             for i in range(36)]
    pivot("BeltSlats", (0, 0, 0), slats)
    for y in (-1.97, 1.97):
        drum("End roller", (0, y, .701), .084, .91, "steel", "X")
        bolts(.76, [(-.49, y), (.49, y)])
    for x in (-.48, .48):
        box("Replaceable rub rail", (x, 0, .774), (.058, 3.72, .058), "steel", .008)
        box("Service kick strip", (x * 1.07, 0, .617), (.025, 3.79, .063), "ochre", .009)
        for y in (-1.61, 0, 1.61):
            box("Stanchion gusset", (x * .91, y, .51), (.27, .12, .23), "enamel", .016)
    for y in (-1.62, 1.62):
        box("Galvanized crossmember", (0, y, .26), (.93, .076, .077), "steel", .01)
    box("Motor service guard", (.59, 1.30, .57), (.22, .48, .23), "ochre", .033)
    for y in (1.17, 1.23, 1.29, 1.35, 1.41):
        box("Cooling slot", (.704, y, .57), (.011, .022, .126), "rubber", .003)
    label("SORT / 01", (-.48, -.25, .805), .065)


def scanner():
    for x in (-.58, .58):
        box("Sensor pillar", (x, 0, .84), (.18, .33, 1.68), "enamel")
        box("Floor plate", (x, 0, .035), (.29, .48, .07), "steel")
        box("Optical strip", (x * .84, 0, 1.10), (.04, .23, .46), "violet", .009)
    box("Analyzer bridge", (0, 0, 1.69), (1.35, .46, .28), "enamel", .043)
    box("Service header", (0, .062, 1.77), (1.31, .32, .168), "ochre", .033)
    box("Readout bezel", (0, -.242, 1.70), (.71, .045, .174), "rubber")
    label("BAGGAGE SCAN", (0, -.271, 1.68), .053, True)
    for x in (-.58, .58):
        box("Rear cable duct", (x, .19, .74), (.10, .09, 1.31), "steel", .012)
        box("Louver panel", (x, -.175, .53), (.13, .032, .47), "rubber", .014)
        for z in (.36, .42, .48, .54, .60, .66):
            box("Vent louver", (x, -.195, z), (.095, .018, .020), "enamel", .004)
    for x, color in ((-.28, "green"), (.28, "red")):
        drum("Lamp bezel", (x, -.251, 1.71), .052, .043, "steel", "Y")
        indicator = "PassIndicator" if color == "green" else "HoldIndicator"
        drum(indicator, (x, -.282, 1.71), .036, .028, "rubber", "Y")
    bolts(1.838, [(-.58, -.16), (-.58, .16), (.58, -.16), (.58, .16)])


def vacuum():
    for x in (-.52, .52):
        box("Forklift skid", (x, 0, .074), (.21, 1.30, .132), "steel", .027)
        box("Skid plate", (x, 0, .031), (.26, 1.40, .040), "rubber", .009)
    box("Blower cabinet", (0, 0, .272), (1.35, 1.23, .32), "enamel", .044)
    box("Gasket frame", (0, 0, .433), (1.21, 1.07, .073), "rubber", .026)
    box("Front access panel", (0, -.623, .284), (1.05, .039, .253), "ochre", .025)
    box("Front pull handle", (0, -.653, .353), (.28, .045, .027), "steel", .008)
    for x in (-.447, .447):
        drum("Quarter turn latch", (x, -.651, .272), .031, .025, "steel", "Y", 12)
    for x in (-.47, -.395, -.32, .32, .395, .47):
        badge = box("Intake hazard stripe", (x, -.647, .181), (.017, .008, .051), "rubber", .002)
        badge.rotation_euler.y = -.52
    label("VAC / 12", (0, -.647, .227), .082, True)

    rings = [(.39, .36, .45), (.64, .55, .78), (.64, .55, .824),
             (.581, .491, .824), (.581, .491, .789), (.30, .27, .467)]
    segments = 8
    vertices = []
    for width, depth, z in rings:
        chamfer = .075
        corners = [(width, -depth + chamfer), (width, depth - chamfer),
                   (width - chamfer, depth), (-width + chamfer, depth),
                   (-width, depth - chamfer), (-width, -depth + chamfer),
                   (-width + chamfer, -depth), (width - chamfer, -depth)]
        vertices.extend((x, y, z) for x, y in corners)
    faces = [(j * segments + i, j * segments + (i + 1) % segments,
              (j + 1) * segments + (i + 1) % segments, (j + 1) * segments + i)
             for j in range(len(rings) - 1) for i in range(segments)]
    mesh = bpy.data.meshes.new("Folded sheet intake")
    mesh.from_pydata(vertices, [], faces)
    obj = bpy.data.objects.new("Hopper mouth", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.smart_project()
    bpy.ops.object.mode_set(mode="OBJECT")
    finish(obj, "Hopper mouth", "ochre", .009)
    mesh.materials.append(SURFACES["steel"])
    for polygon in mesh.polygons:
        polygon.material_index = int(polygon.index >= segments)
    box("Intake throat", (0, 0, .463), (.61, .55, .056), "rubber", .022)
    for x in (-.25, -.18, -.11, -.04, .04, .11, .18, .25):
        box("Welded screen bar", (x, 0, .499), (.025, .51, .024), "steel", .004)
    for x in (-.60, .60):
        box("Side stiffener", (x, 0, .724), (.027, .85, .042), "enamel", .008)
    drum("Outlet coupling", (.678, .43, .245), .192, .136, "steel", "X")
    hose((.72, .43, .245), (1.79, .73, .23), .155)
    elbow = bpy.data.curves.new("Apron swept coupling", "CURVE")
    elbow.dimensions = "3D"
    elbow.resolution_u = 16
    elbow.bevel_depth = .149
    elbow.bevel_resolution = 4
    spline = elbow.splines.new("BEZIER")
    spline.bezier_points.add(2)
    for point, position in zip(spline.bezier_points, [(1.72, .71, .226), (1.98, .787, .201), (2.085, .82, .05)]):
        point.co = position
        point.handle_left_type = "AUTO"
        point.handle_right_type = "AUTO"
    coupling = bpy.data.objects.new("Apron sweep elbow", elbow)
    bpy.context.collection.objects.link(coupling)
    elbow.materials.append(SURFACES["steel"])
    drum("Apron port collar", (2.085, .82, .035), .187, .053, "enamel")
    drum("Anchored apron plate", (2.085, .82, .013), .235, .026, "steel")
    bolts(.03, [(1.894, .82), (2.276, .82), (2.085, .63), (2.085, 1.01)], .012)
    drum("Blower ready bezel", (.534, -.613, .439), .039, .031, "steel", "Y")
    drum("Blower ready pilot", (.534, -.634, .439), .028, .018, "amber", "Y")


def hose(start, end, radius):
    from mathutils import Vector
    a, b = Vector(start), Vector(end)
    rod("Reinforced hose", start, end, radius, "rubber")
    direction = (b - a).to_track_quat("Z", "Y").to_euler()
    steps = max(2, int((b - a).length / (radius * .27)))
    for i in range(steps + 1):
        obj = drum("Hose convolution", a.lerp(b, i / steps), radius * 1.12, radius * .13, "rubber", vertices=24)
        obj.rotation_euler = direction


def flipper():
    chassis(.53, .62, .77)
    box("Valve cover", (0, 0, .79), (.5, .54, .095), "ochre")
    box("Valve manifold", (-.125, .16, .866), (.24, .15, .105), "enamel", .012)
    drum("Cylinder case", (0, 0, .93), .103, .43, "steel", "X")
    for x in (-.213, .214):
        drum("Cylinder end cap", (x, 0, .93), .123, .05, "ochre", "X")
    for y in (-.15, .15):
        rod("Linear guide", (-.22, y, .86), (.31, y, .86), .022)
    moving_parts = [
        drum("Ram", (.32, 0, .93), .039, .31, "steel", "X"),
        box("Pusher plate", (.46, 0, .93), (.08, .52, .24), "ochre"),
        box("Rubber bumper", (.512, 0, .93), (.035, .48, .17), "rubber"),
    ]
    pivot("Mechanism", (0, 0, 0), moving_parts)
    label("P-09", (0, -.318, .65), .075, True)


def opener():
    for x in (-.40, .40):
        box("Bench clamp", (x, -.035, .025), (.14, .31, .07), "steel")
        box("Press leg", (x, .02, .31), (.11, .13, .62), "enamel")
    box("Press bridge", (0, 0, .67), (.97, .29, .18), "ochre", .035)
    box("Bridge service seam", (0, .078, .762), (.77, .121, .017), "enamel", .008)
    moving_parts = []
    for x in (-.23, .23):
        drum("Hydraulic barrel", (x, -.02, .55), .073, .22, "enamel")
        moving_parts.append(drum("Polished piston", (x, -.02, .425), .038, .22, "steel"))
        moving_parts.append(drum("Quick mount", (x, -.02, .34), .077, .07, "steel", vertices=12))
        moving_parts.append(drum("Padded tool face", (x, -.02, .291), .072, .035, "rubber", vertices=16))
    pivot("Mechanism", (0, 0, 0), moving_parts)
    box("Control plate", (0, -.162, .65), (.40, .028, .105), "rubber")
    label("BENCH PRESS", (0, -.18, .634), .045, True)
    drum("Pressure selector", (.34, -.157, .655), .043, .040, "rubber", "Y")
    box("Foot pedal", (.41, -.45, -.83), (.21, .28, .075), "ochre")


def arm():
    chassis(.30, .29, .13, "ochre")
    drum("Swivel", (0, 0, .16), .103, .12, "steel")
    fixed_parts = set(bpy.context.scene.objects)
    for a, b in (((0, 0, .19), (.04, .07, .51)), ((.04, .07, .51), (.30, .09, .61)),
                 ((.30, .09, .61), (.44, -.04, .43))):
        rod("Link arm", a, b, .045, "ochre")
        rod("Protected cable", (a[0], a[1] + .046, a[2]), (b[0], b[1] + .046, b[2]), .012, "rubber")
        drum("Bearing", b, .072, .093, "steel", "Y")
        drum("Servo cap", (b[0], b[1] - .059, b[2]), .055, .03, "enamel", "Y", 24)
    drum("Magnet", (.44, -.04, .397), .078, .065, "rubber")
    moving_parts = list(set(bpy.context.scene.objects) - fixed_parts)
    for name, x in (("ClawJawLeft", .385), ("ClawJawRight", .495)):
        tooth = box("Gripping finger", (x, -.04, .365), (.032, .051, .083), "steel", .008)
        pad = box("Finger pad", (x, -.04, .327), (.029, .044, .02), "rubber", .004)
        moving_parts.append(pivot(name, (x, -.04, .405), [tooth, pad]))
    pivot("Mechanism", (0, 0, 0), moving_parts)
    drum("Status LED", (0, -.125, .119), .024, .023, "green")


def chute():
    for x in (-.34, .34):
        box("Chute cheek", (x, 0, .12), (.075, .71, .26), "ochre", .037)
        box("Folded guide flange", (x * .91, 0, .244), (.078, .703, .03), "steel", .01)
        box("Service bracket", (x, .19, .046), (.12, .31, .083), "enamel", .009)
        bolts(.255, [(x, -.25), (x, .25)])
    for i in range(7):
        drum("Gravity roller", (0, (i - 3) * .09, .145 + i * .007), .039, .63, "steel", "X")
    box("Intake lip", (0, -.375, .13), (.78, .11, .075), "enamel")
    box("Archive fascia", (0, -.32, .01), (.72, .08, .15), "rubber")
    label("ARCHIVE / 02", (0, -.363, .0), .055, True)


def motor():
    chassis(.43, .40, .16)
    drum("Motor casing", (0, 0, .28), .139, .34, "ochre", "X")
    for i in range(9):
        drum("Cooling fin", ((i - 4) * .037, 0, .28), .155, .015, "enamel", "X")
    drum("Shaft shroud", (.24, 0, .28), .088, .14, "steel", "X")
    for y in (-.051, 0, .051):
        box("Fan guard", (.314, y, .28), (.014, .013, .119), "rubber", .004)
    drum("Painted fan cap", (-.181, 0, .28), .144, .052, "ochre", "X")
    box("Terminal block", (0, 0, .44), (.19, .17, .11), "bakelite")


def uv_light():
    drum("Lamp grip", (0, -.032, 0), .024, .139, "rubber", "Y")
    drum("Anodized head", (0, .052, 0), .034, .052, "enamel", "Y")
    drum("UV filter", (0, .082, 0), .028, .008, "violet", "Y")
    box("Thumb switch", (0, -.026, .026), (.024, .036, .009), "ochre", .003)


def seal_cutters():
    drum("Pivot", (0, .018, 0), .015, .022, "steel")
    for sign in (-1, 1):
        rod("Insulated handle", (sign * .006, .014, 0), (sign * .049, -.093, 0), .012, "bakelite")
        rod("Cutting jaw", (sign * .013, .018, 0), (sign * .003, .069, 0), .012, "steel")


def master_key():
    drum("Key bow", (0, -.041, 0), .027, .008, "ochre")
    box("Key shaft", (0, .012, 0), (.019, .078, .006), "steel", .002)
    for i in range(4):
        box("Bitting", (.012 + (i % 2) * .004, .012 + i * .009, 0), (.013, .006, .006), "steel", .001)


def decoder():
    box("Decoder shell", (0, 0, 0), (.084, .164, .036), "bakelite", .012)
    box("Meter bezel", (0, .025, .021), (.062, .048, .009), "rubber", .004)
    box("Meter glass", (0, .025, .027), (.051, .031, .005), "green", .002)
    for x in (-.022, 0, .022):
        drum("Key", (x, -.028, .024), .007, .013, "ochre")
        rod("Pickup prong", (x, .067, 0), (x, .112, 0), .004, "steel")


def laser():
    box("Resonator", (0, 0, .075), (.23, .18, .15), "enamel")
    drum("Heat shield", (0, -.11, .086), .063, .09, "steel", "Y")
    drum("Laser aperture", (0, -.161, .086), .027, .017, "red", "Y")
    label("LASER", (0, -.025, .152), .048)


def hydraulic():
    chassis(.24, .24, .14)
    drum("Hydraulic carrier", (0, 0, .19), .075, .16, "ochre")
    for x in (-.046, .046):
        rod("Shear jaw", (x, 0, .22), (x * .45, .1, .34), .022)
    hose((-.07, .09, .13), (-.11, .28, .15), .024)


def tape_deck():
    chassis(.54, .29, .13, "bakelite")
    box("Face plate", (0, -.155, .083), (.50, .03, .152), "steel")
    for x in (-.165, .165):
        drum("Speaker surround", (x, -.18, .088), .063, .024, "rubber", "Y")
        for i in range(5):
            box("Speaker slot", (x, -.194, .056 + i * .015), (.081, .005, .006), "steel", .001)
    box("Tape window", (0, -.18, .088), (.17, .021, .07), "rubber")
    for x in (-.043, .043):
        drum("Reel", (x, -.195, .088), .018, .01, "steel", "Y")
    for i in range(5):
        box("Transport key", ((i - 2) * .044, -.076, .155), (.029, .042, .015), "ceramic", .004)
    label("TR-60", (0, -.199, .034), .026, True)


def cassette_set():
    for i, material in enumerate(("bakelite", "enamel", "ochre")):
        at = (.013 * i, 0, .015 + i * .024)
        box("Cassette case", at, (.124, .081, .021), material, .005)
    for x in (-.014, .061):
        drum("Spool window", (x, .006, .076), .016, .007, "rubber")
    label("SIDE A", (.026, -.023, .076), .013)


def coffee_maker():
    chassis(.39, .37, .11, "bakelite")
    box("Reservoir", (0, .112, .26), (.32, .18, .32), "enamel", .045)
    box("Heater housing", (0, -.02, .42), (.34, .33, .14), "bakelite", .033)
    drum("Drip spout", (0, -.08, .314), .024, .09, "steel")
    drum("Cup", (0, -.075, .159), .059, .105, "ceramic")
    drum("Coffee surface", (0, -.075, .212), .051, .004, "bakelite")
    drum("Heater switch", (.115, -.193, .445), .021, .021, "amber", "Y")


def fan():
    chassis(.29, .29, .085, "enamel")
    rod("Support", (0, 0, .08), (0, 0, .32), .031)
    drum("Motor", (0, 0, .356), .074, .109, "bakelite", "Y")
    for i in range(24):
        angle = i * math.tau / 24
        x, z = .169 * math.cos(angle), .169 * math.sin(angle)
        rod("Cage spoke", (0, -.14, .356), (x, -.065, .356 + z), .0048)
    bpy.ops.mesh.primitive_torus_add(location=(0, -.065, .356), rotation=(math.pi / 2, 0, 0),
                                     major_radius=.17, minor_radius=.007)
    finish(bpy.context.object, "Cage ring", "steel")
    blades = []
    for i in range(4):
        angle = i * math.pi / 2
        blade = box("Rotor vane", (.081 * math.cos(angle), -.093, .356 + .081 * math.sin(angle)),
                    (.137, .013, .049), "ochre", .013)
        blade.rotation_euler.y = -angle + .35
        blades.append(blade)
    pivot("Rotor", (0, -.093, .356), blades)
    box("Souvenir stand", (.23, -.02, .03), (.10, .10, .06), "bakelite")
    box("Aircraft fuselage", (.23, -.02, .082), (.025, .096, .02), "steel", .005)
    box("Aircraft wings", (.23, -.02, .082), (.11, .025, .011), "ochre", .003)


def padlock():
    box("Padlock body", (0, 0, 0), (.063, .027, .064), "ochre", .009)
    bpy.ops.mesh.primitive_torus_add(location=(0, 0, .034), rotation=(math.pi / 2, 0, 0),
                                     major_radius=.021, minor_radius=.005)
    finish(bpy.context.object, "Padlock shackle", "steel")
    drum("Keyway", (0, -.016, -.011), .008, .007, "rubber", "Y")


def seal():
    bpy.ops.mesh.primitive_torus_add(location=(0, 0, .016), rotation=(math.pi / 2, 0, 0),
                                     major_radius=.027, minor_radius=.004)
    finish(bpy.context.object, "Seal loop", "ochre")
    box("Serial seal", (0, -.004, 0), (.046, .013, .027), "ochre", .003)
    label("027", (0, -.012, -.005), .015, True)


def station():
    chassis(.92, .72, .18, "ochre")
    for x in (-.31, .31):
        box("Charge guide", (x, 0, .18), (.065, .61, .07), "steel")
    box("Charging cabinet", (0, -.31, .39), (.71, .16, .49), "enamel")
    box("Charge socket shield", (0, -.21, .26), (.57, .087, .19), "rubber", .015)
    for x in (-.12, .12):
        drum("Recessed charge contact", (x, -.16, .255), .029, .030, "steel", "Y", 16)
    box("Service lid", (0, -.32, .643), (.65, .151, .036), "ochre", .011)
    label("T-01 / CHARGE", (0, -.395, .47), .059, True)
    drum("Charge indicator", (0, -.401, .34), .03, .027, "green", "Y")


def vacuum_outlet():
    chassis(.52, .42, .82, "enamel")
    hose((0, -.02, .19), (0, -.02, .82), .15)
    box("Discharge bonnet", (0, .116, .934), (.58, .33, .32), "ochre", .036)
    box("Recessed outlet", (0, .29, .937), (.49, .019, .23), "rubber", .029)
    box("Skid plate", (0, .31, .813), (.49, .17, .029), "steel", .009)
    for x in (-.252, .252):
        box("Discharge guide", (x, .315, .88), (.034, .12, .12), "steel", .008)
    drum("Discharge lamp", (.19, -.232, .64), .042, .026, "amber", "Y")
    label("VAC / OUT", (0, -.236, .56), .06, True)


MODELS = {
    "baggage_turtle": turtle, "charging_station": station, "sorting_conveyor": conveyor,
    "conveyor_analyzer": scanner, "ground_vacuum": vacuum, "pneumatic_flipper": flipper,
    "bench_opener": opener, "confiscator_arm": arm, "archive_chute": chute, "conveyor_motor": motor,
    "uv_light": uv_light, "seal_cutters": seal_cutters, "master_key": master_key,
    "dial_decoder": decoder, "laser_cutter": laser, "hydraulic_cutters": hydraulic,
    "tape_deck": tape_deck, "cassette_set": cassette_set, "coffee_maker": coffee_maker,
    "desk_fan": fan, "padlock": padlock, "security_seal": seal, "vacuum_outlet": vacuum_outlet,
}


def export(name, destination):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials()
    MODELS[name]()
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.preferences.filepaths.save_version = 0
    for image in bpy.data.images:
        if image.filepath:
            image.filepath = bpy.path.relpath(image.filepath, start=str(destination / "src"))
    bpy.ops.wm.save_as_mainfile(filepath=str(destination / "src" / f"{name}.blend"))
    bpy.ops.export_scene.gltf(filepath=str(destination / f"{name}.glb"), export_format="GLB",
                              export_apply=True, export_yup=True, export_image_format="NONE")

