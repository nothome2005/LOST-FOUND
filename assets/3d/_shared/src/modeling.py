"""Mesh primitives and Blender-to-GLB export for Lost & Found."""

import math
from pathlib import Path

import bpy
from mathutils import Vector


def _linear(value):
    channel = value / 255
    if channel <= 0.04045:
        return channel / 12.92
    return ((channel + 0.055) / 1.055) ** 2.4


def material(name, hex_color, roughness=0.65, metallic=0.0, emission=0.0, alpha=1.0, coat=0.0):
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    rgba = tuple(_linear(int(hex_color[i:i + 2], 16)) for i in (0, 2, 4)) + (alpha,)
    mat.diffuse_color = rgba
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = rgba[:3] + (1.0,)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    if emission:
        shader.inputs["Emission Color"].default_value = rgba[:3] + (1.0,)
        shader.inputs["Emission Strength"].default_value = emission
    if alpha < 0.999:
        if "Alpha" in shader.inputs:
            shader.inputs["Alpha"].default_value = alpha
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
    if coat > 0.0 and "Coat Weight" in shader.inputs:
        shader.inputs["Coat Weight"].default_value = coat
    return mat


def empty(name, pos=(0, 0, 0), parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = pos
    obj.empty_display_size = 0.045
    return obj


def mesh(name, vertices, faces, mat, pos, parent):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    data.materials.append(mat)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = pos
    return obj


def box(name, pos, size, mat, parent, bevel=0.008, rotation=(0, 0, 0)):
    x, y, z = (axis / 2 for axis in size)
    vertices = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z),
                (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
    faces = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4),
             (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    obj = mesh(name, vertices, faces, mat, pos, parent)
    obj.rotation_euler = rotation
    if bevel:
        mod = obj.modifiers.new("Chamfer", "BEVEL")
        mod.width = bevel
        mod.segments = 1
    return obj


def outline(width, depth, radius, steps=3):
    """Counterclockwise rounded rectangle in the XY plane."""
    centers = ((1, 1), (-1, 1), (-1, -1), (1, -1))
    points = []
    for corner, (sx, sy) in enumerate(centers):
        for step in range(steps + 1):
            angle = (corner + step / steps) * math.pi / 2
            x = sx * (width / 2 - radius) + math.cos(angle) * radius
            y = sy * (depth / 2 - radius) + math.sin(angle) * radius
            points.append((x, y))
    return points


def rings(name, profiles, mat, pos, parent, direction=1):
    """Join successive (z, width, depth, radius) outlines and cap both ends."""
    vertices = [(x, y, z * direction) for z, width, depth, radius in profiles
                for x, y in outline(width, depth, radius)]
    count = len(vertices) // len(profiles)
    faces = [tuple(reversed(range(count)))]
    for start in range(0, len(vertices) - count, count):
        for i in range(count):
            a, b = start + i, start + (i + 1) % count
            faces.append((a, b, b + count, a + count))
    faces.append(tuple(range(len(vertices) - count, len(vertices))))
    if direction < 0:
        faces = [tuple(reversed(face)) for face in faces]
    return mesh(name, vertices, faces, mat, pos, parent)


def tube(name, points, radius, mat, parent, *, sides=6, closed=False):
    """Low-poly tubing along a path. Positions are in parent space."""
    centers = [Vector(point) for point in points]
    vertices = []
    for i, center in enumerate(centers):
        before = centers[(i - 1) % len(centers)] if closed else centers[max(i - 1, 0)]
        after = centers[(i + 1) % len(centers)] if closed else centers[min(i + 1, len(centers) - 1)]
        tangent = (after - before).normalized()
        u = tangent.cross(Vector((0, 0, 1)))
        if u.length < 0.001:
            u = tangent.cross(Vector((0, 1, 0)))
        u.normalize()
        v = tangent.cross(u)
        for j in range(sides):
            angle = j * math.tau / sides
            vertices.append(center + radius * (u * math.cos(angle) + v * math.sin(angle)))
    faces = []
    edge_count = len(centers) if closed else len(centers) - 1
    for i in range(edge_count):
        for j in range(sides):
            a, b = i * sides + j, i * sides + (j + 1) % sides
            n = ((i + 1) % len(centers)) * sides
            faces.append((a, b, n + (j + 1) % sides, n + j))
    if not closed:
        faces.insert(0, tuple(reversed(range(sides))))
        faces.append(tuple(range(len(vertices) - sides, len(vertices))))
    return mesh(name, vertices, faces, mat, (0, 0, 0), parent)


def cylinder(name, pos, radius, height, mat, parent, *, sides=12, upper=None, axis="Z"):
    top = radius if upper is None else upper
    vertices = [(r * math.cos(i * math.tau / sides), r * math.sin(i * math.tau / sides), z)
                for r, z in ((radius, -height / 2), (top, height / 2)) for i in range(sides)]
    faces = [tuple(reversed(range(sides))), tuple(range(sides, sides * 2))]
    for i in range(sides):
        j = (i + 1) % sides
        faces.append((i, j, j + sides, i + sides))
    obj = mesh(name, vertices, faces, mat, pos, parent)
    if axis == "X":
        obj.rotation_euler.y = math.pi / 2
    elif axis == "Y":
        obj.rotation_euler.x = -math.pi / 2
    return obj


def sphere(name, pos, size, mat, parent, *, segments=12, belts=6):
    rx, ry, rz = (axis / 2 for axis in size)
    vertices = [(0, 0, -rz)]
    for ring in range(1, belts):
        elevation = -math.pi / 2 + ring * math.pi / belts
        radius = math.cos(elevation)
        for segment in range(segments):
            angle = segment * math.tau / segments
            vertices.append((rx * radius * math.cos(angle), ry * radius * math.sin(angle),
                             rz * math.sin(elevation)))
    vertices.append((0, 0, rz))
    faces = []
    last = len(vertices) - segments - 1
    for i in range(segments):
        j = (i + 1) % segments
        faces.append((0, 1 + j, 1 + i))
        faces.append((last + i, last + j, len(vertices) - 1))
    for start in range(1, last, segments):
        for i in range(segments):
            j = (i + 1) % segments
            faces.append((start + i, start + j, start + j + segments, start + i + segments))
    return mesh(name, vertices, faces, mat, pos, parent)


def panel(name, points, z, thickness, mat, parent):
    """Extrude a polygon in the XY plane. Accepts either winding."""
    winding = sum(a[0] * b[1] - a[1] * b[0] for a, b in zip(points, points[1:] + points[:1]))
    points = points if winding > 0 else points[::-1]
    count = len(points)
    vertices = [(x, y, level) for level in (z, z + thickness) for x, y in points]
    faces = [tuple(reversed(range(count))), tuple(range(count, count * 2))]
    for i in range(count):
        j = (i + 1) % count
        faces.append((i, j, j + count, i + count))
    return mesh(name, vertices, faces, mat, (0, 0, 0), parent)


def paint_group(name, pigments, roughness, *, coat=0.0):
    """Batch opaque colors with identical finish using glTF vertex color."""
    finish = material(name, "FFFFFF", roughness, coat=coat)
    nodes = finish.node_tree.nodes
    paint = nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Paint"
    finish.node_tree.links.new(paint.outputs["Color"], nodes.get("Principled BSDF").inputs["Base Color"])
    for pigment in pigments:
        pigment["paint_group"] = finish.name


def _merge_export_meshes(scene):
    """Bake rigid pieces into one mesh per moving part for the game export."""
    groups = {}
    for obj in scene.objects:
        if obj.type == "MESH" and not obj.get("preserve_uvs"):
            groups.setdefault((obj.parent, obj.get("merge_name", "")), []).append(obj)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    batches = []
    for (parent, merge_name), pieces in groups.items():
        vertices, faces, face_materials, face_smooth, materials = [], [], [], [], []
        colors = []
        for piece in pieces:
            evaluated = piece.evaluated_get(depsgraph)
            baked = evaluated.to_mesh()
            offset = len(vertices)
            vertices.extend(piece.matrix_basis @ vertex.co for vertex in baked.vertices)
            for polygon in baked.polygons:
                faces.append(tuple(offset + i for i in polygon.vertices))
                mat = piece.data.materials[polygon.material_index]
                if "paint_group" in mat:
                    layers = baked.color_attributes.get("Pigment")
                    colors.append([layers.data[i].color[:] if layers else mat.diffuse_color[:]
                                   for i in polygon.vertices])
                    mat = bpy.data.materials[mat["paint_group"]]
                else:
                    colors.append(None)
                if mat not in materials:
                    materials.append(mat)
                face_materials.append(materials.index(mat))
                face_smooth.append(bool(polygon.use_smooth))
            evaluated.to_mesh_clear()
        batches.append((parent, merge_name, pieces, vertices, faces, face_materials, face_smooth, materials, colors))

    for parent, merge_name, pieces, vertices, faces, face_materials, face_smooth, materials, colors in batches:
        name = merge_name or (pieces[0].name if len(pieces) == 1 else parent.name + "Mesh")
        for piece in pieces:
            bpy.data.objects.remove(piece, do_unlink=True)
        combined = mesh(name, vertices, faces, materials[0], (0, 0, 0), parent)
        for mat in materials[1:]:
            combined.data.materials.append(mat)
        for polygon, index, is_smooth in zip(combined.data.polygons, face_materials, face_smooth):
            polygon.material_index = index
            polygon.use_smooth = is_smooth
        if any(colors):
            paint = combined.data.color_attributes.new(name="Paint", type="FLOAT_COLOR", domain="CORNER")
            for polygon, values in zip(combined.data.polygons, colors):
                for j, loop in enumerate(polygon.loop_indices):
                    paint.data[loop].color = values[j] if values else (1, 1, 1, 1)
        if not combined.data.uv_layers:
            bpy.context.view_layer.objects.active = combined
            combined.select_set(True)
            bpy.ops.object.mode_set(mode='EDIT')
            bpy.ops.mesh.select_all(action='SELECT')
            bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.02)
            bpy.ops.object.mode_set(mode='OBJECT')
            combined.select_set(False)


def build_asset(source, builder, *, animation_mode="ACTIONS"):
    """Build one clean Blender scene and export its default model and colorways."""
    source = Path(source).resolve()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.fps = 30
    scene.frame_start = 1
    scene.frame_end = 23
    scene.name = source.stem
    root_name = "".join(word.title() for word in source.stem.split("_"))
    root = empty(root_name)
    variants = builder(root) or {}
    scene.frame_set(1)
    bpy.context.view_layer.objects.active = root
    root.select_set(True)
    bpy.ops.wm.save_as_mainfile(filepath=str(source.with_suffix(".blend")))
    _merge_export_meshes(scene)
    has_uvs = any(obj.type == "MESH" and obj.data.uv_layers for obj in scene.objects)

    def export(suffix=""):
        target = source.parents[1] / (source.stem + suffix + ".glb")
        # Stage inside the ignored source directory so Godot never reads a partial GLB.
        staged = source.parent / target.name
        bpy.ops.export_scene.gltf(filepath=str(staged), export_format="GLB",
                                  export_yup=True, export_apply=True,
                                  export_animations=True, export_animation_mode=animation_mode,
                                  export_texcoords=has_uvs)
        staged.replace(target)

    export()
    for suffix, (original, replacement) in variants.items():
        for obj in scene.objects:
            if obj.type != "MESH":
                continue
            for slot in obj.material_slots:
                if slot.material == original:
                    slot.material = replacement
        export("_" + suffix)
        for obj in scene.objects:
            if obj.type != "MESH":
                continue
            for slot in obj.material_slots:
                if slot.material == replacement:
                    slot.material = original
