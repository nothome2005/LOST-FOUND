"""
Builds the Antonov An-225 Mriya used by the hangar landing sequence.

The aircraft is authored in metres with the nose pointing along Blender -Y
(Godot +Z after glTF conversion).  It is exported closed, with a rear belly
cargo hold and a hydraulically lowered ramp.

Run:
    blender --background --factory-startup --python create_an225_mriya.py
"""

import json
import math
import struct
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

TAU = math.tau
SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT = SCRIPT_DIR.parents[4]
SOURCE = SCRIPT_DIR / "an225_mriya.blend"
EXPORT = PROJECT / "assets" / "3d" / "aircraft" / "an225_mriya" / "an225_mriya.glb"
PREVIEW = PROJECT / "_DevTest" / "screenshots"

RAMP_LENGTH = 11.0
RAMP_CLOSED = math.radians(15.0)
RAMP_OPEN = math.radians(-25.5)
HOLD_FLOOR = 5.0
HOLD_CEILING = 9.2
HOLD_Y0 = 2.0
HOLD_Y1 = 25.0
HOLD_HALF_WIDTH = 2.2


# ---------------------------------------------------------------------------
# Scene and materials
# ---------------------------------------------------------------------------

def init_clean_scene():
    bpy.ops.wm.read_homefile(use_empty=True, use_factory_startup=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    bpy.context.preferences.filepaths.save_version = 0


init_clean_scene()

MATERIAL_SPECS = {
    "Mriya Paint": dict(color=(0.88, 0.89, 0.87, 1), metallic=0.02, roughness=0.36),
    "Mriya Paint Grey": dict(color=(0.55, 0.57, 0.60, 1), metallic=0.08, roughness=0.44),
    "Mriya Paint Blue": dict(color=(0.05, 0.11, 0.45, 1), metallic=0.04, roughness=0.35),
    "Mriya Paint Yellow": dict(color=(0.86, 0.44, 0.02, 1), metallic=0.03, roughness=0.40),
    "Mriya Paint Dark": dict(color=(0.035, 0.040, 0.055, 1), metallic=0.05, roughness=0.45),
    "Mriya Metal": dict(color=(0.56, 0.58, 0.63, 1), metallic=1.0, roughness=0.30),
    "Mriya Dark Metal": dict(color=(0.09, 0.095, 0.11, 1), metallic=0.85, roughness=0.48),
    "Mriya Rubber": dict(color=(0.012, 0.012, 0.014, 1), metallic=0.0, roughness=0.82),
    "Mriya Glass": dict(color=(0.025, 0.055, 0.085, 1), metallic=0.65, roughness=0.08),
    "Mriya Interior": dict(color=(0.20, 0.24, 0.21, 1), metallic=0.25, roughness=0.68),
    "Mriya Interior Dark": dict(color=(0.075, 0.085, 0.08, 1), metallic=0.3, roughness=0.75),
    "Mriya Light": dict(color=(1.0, 0.96, 0.86, 1), metallic=0.0, roughness=0.25,
                        emission=(1.0, 0.94, 0.82, 1), emission_strength=7.0),
    "Mriya Paint Ramp": dict(color=(0.80, 0.81, 0.79, 1), metallic=0.04, roughness=0.42),
    "Mriya Interior Ramp": dict(color=(0.13, 0.15, 0.135, 1), metallic=0.35, roughness=0.66),
}


def make_materials():
    materials = {}
    for name, spec in MATERIAL_SPECS.items():
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nodes = mat.node_tree.nodes
        for node in list(nodes):
            nodes.remove(node)
        output = nodes.new("ShaderNodeOutputMaterial")
        output.location = (320, 0)
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.location = (40, 0)
        bsdf.inputs["Base Color"].default_value = spec["color"]
        bsdf.inputs["Metallic"].default_value = spec.get("metallic", 0.0)
        bsdf.inputs["Roughness"].default_value = spec.get("roughness", 0.5)
        if "emission" in spec:
            bsdf.inputs["Emission Color"].default_value = spec["emission"]
            bsdf.inputs["Emission Strength"].default_value = spec["emission_strength"]
        mat.node_tree.links.new(bsdf.outputs["BSDF"], output.inputs["Surface"])
        materials[name] = mat
    return materials


MATERIALS = make_materials()

MATERIAL_FOR = {
    "WHITE": "Mriya Paint",
    "LIGHT_GREY": "Mriya Paint Grey",
    "BLUE": "Mriya Paint Blue",
    "YELLOW": "Mriya Paint Yellow",
    "DARK_SLATE": "Mriya Paint Dark",
    "DARK_GREY": "Mriya Dark Metal",
    "BLACK": "Mriya Rubber",
    "STEEL": "Mriya Metal",
    "GLASS": "Mriya Glass",
    "INTERIOR": "Mriya Interior",
    "INTERIOR_DARK": "Mriya Interior Dark",
    "LIGHT": "Mriya Light",
    "RAMP_PAINT": "Mriya Paint Ramp",
    "RAMP_DECK": "Mriya Interior Ramp",
}

model_collection = bpy.data.collections.new("AN225_Mriya")
bpy.context.scene.collection.children.link(model_collection)
root = bpy.data.objects.new("AN225_Mriya", None)
model_collection.objects.link(root)
root["aircraft"] = "Antonov An-225 Mriya / UR-82060"
root["length_m"] = 84.0
root["wingspan_m"] = 88.0
root["engine_count"] = 6
root["godot_forward"] = "+Z"
root["ramp_hinge"] = "RearCargoRampHinge"
root["ramp_closed_deg"] = 15.0
root["ramp_open_deg"] = -25.5


# ---------------------------------------------------------------------------
# Mesh helpers
# ---------------------------------------------------------------------------

def group(name, parent=root):
    obj = bpy.data.objects.new(name, None)
    model_collection.objects.link(obj)
    obj.parent = parent
    return obj


def adopt(obj, parent):
    for collection in list(obj.users_collection):
        collection.objects.unlink(obj)
    model_collection.objects.link(obj)
    obj.parent = parent
    return obj


def ensure_slot(mesh, key):
    mat = MATERIALS[MATERIAL_FOR[key]]
    for index, existing in enumerate(mesh.materials):
        if existing == mat:
            return index
    mesh.materials.append(mat)
    return len(mesh.materials) - 1


def set_face_key(obj, key, indices):
    index = ensure_slot(obj.data, key)
    for polygon_index in indices:
        obj.data.polygons[polygon_index].material_index = index


def mesh_object(name, vertices, faces, colors, parent=None, smooth=False,
                recalc_normals=True):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    model_collection.objects.link(obj)
    slots = {}
    for key in dict.fromkeys(colors):
        slots[key] = ensure_slot(mesh, key)
    for polygon, key in zip(mesh.polygons, colors):
        polygon.material_index = slots[key]
    if recalc_normals:
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
    for polygon in mesh.polygons:
        polygon.use_smooth = smooth
    if parent is not None:
        obj.parent = parent
    return obj


def join_objects(objects, name, parent=None, smooth=False):
    objects = [obj for obj in objects if obj is not None]
    if not objects:
        return None
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = name
    for polygon in merged.data.polygons:
        polygon.use_smooth = smooth
    if parent is not None:
        adopt(merged, parent)
    return merged


def add_beveled_box(name, location, dimensions, key, bevel_width=0.03,
                    bevel_segments=1, rotation=(0, 0, 0), parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel_width > 0:
        bevel = obj.modifiers.new(name="Bevel", type="BEVEL")
        bevel.width = bevel_width
        bevel.segments = bevel_segments
        bevel.limit_method = "ANGLE"
        bevel.angle_limit = math.radians(40)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier="Bevel")
    obj.data.materials.append(MATERIALS[MATERIAL_FOR[key]])
    if parent is not None:
        adopt(obj, parent)
    return obj


def add_beveled_cylinder(name, location, radius, depth, key, vertices=16,
                         bevel_width=0.02, rotation=(0, 0, 0), parent=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth,
                                        location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel_width > 0:
        bevel = obj.modifiers.new(name="Bevel", type="BEVEL")
        bevel.width = bevel_width
        bevel.segments = 1
        bevel.limit_method = "ANGLE"
        bevel.angle_limit = math.radians(45)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier="Bevel")
    obj.data.materials.append(MATERIALS[MATERIAL_FOR[key]])
    if parent is not None:
        adopt(obj, parent)
    return obj


def add_torus(name, location, major_radius, minor_radius, key, major_segments=20,
              minor_segments=8, rotation=(0, 0, 0), parent=None):
    bpy.ops.mesh.primitive_torus_add(major_segments=major_segments,
                                     minor_segments=minor_segments,
                                     major_radius=major_radius,
                                     minor_radius=minor_radius,
                                     location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(MATERIALS[MATERIAL_FOR[key]])
    if parent is not None:
        adopt(obj, parent)
    return obj


def add_solidify(obj, thickness):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    modifier = obj.modifiers.new(name="Solidify", type="SOLIDIFY")
    modifier.thickness = thickness
    bpy.ops.object.modifier_apply(modifier="Solidify")
    obj.select_set(False)


def append_box(verts, faces, colors, center, dims, key, rot_z=0.0):
    cx, cy, cz = center
    sx, sy, sz = dims
    corners = [(-sx / 2, -sy / 2, -sz / 2), (sx / 2, -sy / 2, -sz / 2),
               (sx / 2, sy / 2, -sz / 2), (-sx / 2, sy / 2, -sz / 2),
               (-sx / 2, -sy / 2, sz / 2), (sx / 2, -sy / 2, sz / 2),
               (sx / 2, sy / 2, sz / 2), (-sx / 2, sy / 2, sz / 2)]
    base = len(verts)
    cos_r, sin_r = math.cos(rot_z), math.sin(rot_z)
    for x, y, z in corners:
        verts.append((cx + x * cos_r - y * sin_r,
                      cy + x * sin_r + y * cos_r, cz + z))
    for face in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
                 (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]:
        faces.append(tuple(base + i for i in face))
        colors.append(key)


def append_wall(verts, faces, colors, side, y0, y1, w0, w1, thickness,
                z0, z1, key_inner, key_outer, key_top):
    xi0, xo0 = side * w0, side * (w0 + thickness)
    xi1, xo1 = side * w1, side * (w1 + thickness)
    base = len(verts)
    verts.extend([(xi0, y0, z0), (xo0, y0, z0), (xi1, y1, z0), (xo1, y1, z0),
                  (xi0, y0, z1), (xo0, y0, z1), (xi1, y1, z1), (xo1, y1, z1)])
    faces.extend([(base + 0, base + 2, base + 3, base + 1),
                  (base + 4, base + 5, base + 7, base + 6),
                  (base + 0, base + 1, base + 5, base + 4),
                  (base + 2, base + 6, base + 7, base + 3),
                  (base + 0, base + 4, base + 6, base + 2),
                  (base + 1, base + 3, base + 7, base + 5)])
    colors.extend([key_outer, key_top, key_outer, key_outer, key_inner, key_outer])


def append_tapered_wall(verts, faces, colors, side, y0, y1, w0, w1, thickness,
                        z0_start, z0_end, z1, key_inner, key_outer, key_top):
    xi0, xo0 = side * w0, side * (w0 + thickness)
    xi1, xo1 = side * w1, side * (w1 + thickness)
    base = len(verts)
    verts.extend([(xi0, y0, z0_start), (xo0, y0, z0_start),
                  (xi1, y1, z0_end), (xo1, y1, z0_end),
                  (xi0, y0, z1), (xo0, y0, z1), (xi1, y1, z1), (xo1, y1, z1)])
    faces.extend([(base + 0, base + 2, base + 3, base + 1),
                  (base + 4, base + 5, base + 7, base + 6),
                  (base + 0, base + 1, base + 5, base + 4),
                  (base + 2, base + 6, base + 7, base + 3),
                  (base + 0, base + 4, base + 6, base + 2),
                  (base + 1, base + 3, base + 7, base + 5)])
    colors.extend([key_outer, key_top, key_outer, key_outer, key_inner, key_outer])


def append_ceiling(verts, faces, colors, y0, y1, w0, w1, z0, z1, key):
    base = len(verts)
    verts.extend([(-w0, y0, z0), (w0, y0, z0), (-w1, y1, z0), (w1, y1, z0),
                  (-w0, y0, z1), (w0, y0, z1), (-w1, y1, z1), (w1, y1, z1)])
    faces.extend([(base + 0, base + 2, base + 3, base + 1),
                  (base + 4, base + 5, base + 7, base + 6),
                  (base + 0, base + 1, base + 5, base + 4),
                  (base + 2, base + 6, base + 7, base + 3),
                  (base + 0, base + 4, base + 6, base + 2),
                  (base + 1, base + 3, base + 7, base + 5)])
    colors.extend([key] * 6)


def taper_width(y, y0, y1, w0, w1):
    t = (y - y0) / (y1 - y0)
    return w0 + (w1 - w0) * t


# ---------------------------------------------------------------------------
# Fuselage
# ---------------------------------------------------------------------------

ANGLES = [math.radians(i * 5.0) for i in range(72)]

FUSELAGE = [
    (-42.0, 0.55, 0.45, 7.6),
    (-41.9, 1.05, 0.86, 7.6),
    (-41.68, 1.50, 1.24, 7.6),
    (-41.3, 2.35, 1.95, 7.6),
    (-40.8, 3.15, 2.60, 7.6),
    (-40.1, 3.75, 3.15, 7.6),
    (-39.1, 4.05, 3.50, 7.6),
    (-38.25, 4.20, 4.00, 8.0),
    (-37.95, 4.20, 4.05, 8.03),
    (-36.55, 4.17, 4.05, 8.05),
    (-36.3, 4.15, 4.02, 8.03),
    (-34.95, 4.08, 3.97, 7.98),
    (-32.5, 3.96, 3.88, 7.82),
    (-29.0, 3.87, 3.72, 7.62),
    (-25.0, 3.76, 3.60, 7.50),
    (-23.0, 3.74, 3.60, 7.50),
    (-12.0, 3.70, 3.60, 7.50),
    (0.0, 3.70, 3.60, 7.50),
    (12.0, 3.70, 3.60, 7.50),
    (13.0, 3.68, 3.58, 7.52),
    (20.0, 3.55, 3.45, 7.65),
    (25.0, 3.10, 3.15, 8.05),
    (26.5, 2.89, 3.00, 8.23),
    (28.0, 2.68, 2.85, 8.41),
    (30.0, 2.40, 2.65, 8.65),
    (32.0, 2.04, 2.31, 8.89),
    (34.0, 1.68, 1.97, 9.13),
    (35.6, 1.376, 1.658, 9.338),
    (36.0, 1.30, 1.58, 9.39),
    (37.5, 1.00, 1.28, 9.59),
    (39.0, 0.70, 0.90, 9.80),
    (42.0, 0.34, 0.32, 10.10),
]

CUTOUT = (25.0, 35.6, 24, 48)


def fuselage_section(y):
    for start, end in zip(FUSELAGE, FUSELAGE[1:]):
        if start[0] <= y <= end[0]:
            t = (y - start[0]) / (end[0] - start[0])
            return tuple(a + t * (b - a) for a, b in zip(start[1:], end[1:]))
    return FUSELAGE[0][1:] if y < FUSELAGE[0][0] else FUSELAGE[-1][1:]


def fuselage_surface(y, z):
    rx, rz, center = fuselage_section(y)
    return rx * math.sqrt(max(0.0, 1.0 - ((z - center) / rz) ** 2))


def fuselage_color(height):
    if 7.8 <= height < 8.8:
        return "YELLOW"
    if 5.7 <= height < 7.8:
        return "BLUE"
    return "LIGHT_GREY" if height < 5.7 else "WHITE"


def loft(name, stations, parent, color_at, smooth=True, angles=ANGLES,
         bands=(), band_color=None, cutout=None):
    vertices = []
    for y, rx, rz, center in stations:
        for angle in angles:
            vertices.append((rx * math.sin(angle), y, center + rz * math.cos(angle)))
    faces = []
    colors = []
    count = len(angles)
    for station in range(len(stations) - 1):
        y0 = stations[station][0]
        y1 = stations[station + 1][0]
        for sector in range(count):
            if cutout is not None:
                cut_y0, cut_y1, cut_s0, cut_s1 = cutout
                if (y0 >= cut_y0 - 1e-6 and y1 <= cut_y1 + 1e-6
                        and cut_s0 <= sector < cut_s1):
                    continue
            following = (sector + 1) % count
            faces.append((station * count + sector,
                          station * count + following,
                          (station + 1) * count + following,
                          (station + 1) * count + sector))
            angle_end = angles[following] if following else TAU
            angle = (angles[sector] + angle_end) / 2
            colors.append(color_at(station, angle))
    faces.extend([tuple(reversed(range(count))),
                  tuple((len(stations) - 1) * count + i for i in range(count))])
    colors.extend(["LIGHT_GREY", "WHITE"])
    obj = mesh_object(name, vertices, faces, colors, parent, smooth,
                      recalc_normals=(cutout is None))
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.000001)
    bmesh.ops.dissolve_degenerate(bm, edges=list(bm.edges), dist=0.000001)
    if cutout is None:
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    else:
        for face in bm.faces:
            fc = face.calc_center_median()
            if abs(fc.y - stations[0][0]) < 1e-4:
                if face.normal.y > 0:
                    face.normal_flip()
            elif abs(fc.y - stations[-1][0]) < 1e-4:
                if face.normal.y < 0:
                    face.normal_flip()
            else:
                _, _, cy = fuselage_section(fc.y)
                radial = Vector((fc.x, 0.0, fc.z - cy))
                if radial.length > 1e-4 and radial.dot(face.normal) < 0:
                    face.normal_flip()
    if bands:
        for height in bands:
            bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges)
                                   + list(bm.faces), plane_co=(0, 0, height),
                                   plane_no=(0, 0, 1))
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    if bands:
        groups = {}
        for polygon in obj.data.polygons:
            if (abs(polygon.center.y - stations[0][0]) < 1e-6
                    or abs(polygon.center.y - stations[-1][0]) < 1e-6):
                continue
            groups.setdefault(band_color(polygon.center.z), []).append(polygon.index)
        for key, indices in groups.items():
            set_face_key(obj, key, indices)
    return obj


# ---------------------------------------------------------------------------
# Cargo hold and rear ramp
# ---------------------------------------------------------------------------

def build_cargo_hold(parent_group):
    verts = []
    faces = []
    colors = []
    y0, y1 = HOLD_Y0, HOLD_Y1
    mid_y = (y0 + y1) * 0.5
    span = y1 - y0
    floor_top = HOLD_FLOOR
    wall_h = HOLD_CEILING - floor_top

    append_box(verts, faces, colors, (0, mid_y, floor_top - 0.09),
               (HOLD_HALF_WIDTH * 2 + 0.1, span + 0.2, 0.18), "INTERIOR_DARK")
    append_box(verts, faces, colors, (0, mid_y, floor_top - 0.15),
               (HOLD_HALF_WIDTH * 2 + 0.2, span, 0.10), "WHITE")
    append_box(verts, faces, colors, (0, mid_y, HOLD_CEILING + 0.06),
               (HOLD_HALF_WIDTH * 2 + 0.1, span + 0.2, 0.12), "INTERIOR")
    for side in (-1, 1):
        append_box(verts, faces, colors,
                   (side * (HOLD_HALF_WIDTH + 0.05), mid_y, floor_top + wall_h * 0.5),
                   (0.1, span + 0.2, wall_h), "INTERIOR")
    append_box(verts, faces, colors, (0, y0 + 0.06, floor_top + wall_h * 0.5),
               (HOLD_HALF_WIDTH * 2 + 0.1, 0.16, wall_h), "INTERIOR")
    append_box(verts, faces, colors, (0, y0 + 0.15, floor_top + 1.15),
               (1.10, 0.06, 2.10), "INTERIOR_DARK")
    for offset, dims in [((0, y0 + 0.15, floor_top + 2.22), (1.28, 0.08, 0.08)),
                         ((0, y0 + 0.15, floor_top + 0.08), (1.28, 0.08, 0.08)),
                         ((-0.64, y0 + 0.15, floor_top + 1.15), (0.08, 0.08, 2.24)),
                         ((0.64, y0 + 0.15, floor_top + 1.15), (0.08, 0.08, 2.24))]:
        append_box(verts, faces, colors, offset, dims, "YELLOW")

    # Structural ribs and tie-down rails.
    for rib_y in (5.0, 9.0, 13.0, 17.0, 21.0):
        for side in (-1, 1):
            append_box(verts, faces, colors,
                       (side * (HOLD_HALF_WIDTH - 0.03), rib_y, floor_top + wall_h * 0.5),
                       (0.14, 0.16, wall_h), "LIGHT_GREY")
        append_box(verts, faces, colors, (0, rib_y, HOLD_CEILING - 0.03),
                   (HOLD_HALF_WIDTH * 2 - 0.04, 0.16, 0.14), "LIGHT_GREY")
    for side in (-1, 1):
        append_box(verts, faces, colors,
                   (side * (HOLD_HALF_WIDTH - 0.30), mid_y, floor_top + 0.05),
                   (0.14, span - 0.6, 0.05), "YELLOW")
        for anchor_y in (5.5, 9.5, 13.5, 17.5, 21.5):
            append_box(verts, faces, colors,
                       (side * (HOLD_HALF_WIDTH - 0.30), anchor_y, floor_top + 0.09),
                       (0.28, 0.28, 0.03), "DARK_GREY")

    # Ceiling light bars.
    for lamp_y in (5.0, 9.0, 13.0, 17.0, 21.0):
        append_box(verts, faces, colors, (0, lamp_y, HOLD_CEILING - 0.04),
                   (0.46, 2.30, 0.08), "LIGHT")

    # Aft doorway frame and tunnel lining.
    for side in (-1, 1):
        append_box(verts, faces, colors,
                   (side * 2.45, y1 + 0.09, floor_top + wall_h * 0.5),
                   (0.20, 0.22, wall_h), "YELLOW")
    append_box(verts, faces, colors, (0, y1 + 0.09, HOLD_CEILING - 0.04),
               (5.10, 0.22, 0.20), "YELLOW")
    append_box(verts, faces, colors, (0, y1 + 0.12, floor_top + 0.03),
               (5.00, 0.30, 0.06), "DARK_GREY")

    tunnel_y0 = y1 + 0.2
    tunnel_y1 = 35.7
    wall_bottom0 = floor_top + 0.02
    wall_bottom1 = floor_top + (tunnel_y1 - y1) * math.tan(RAMP_CLOSED) + 0.02
    for side in (-1, 1):
        append_tapered_wall(verts, faces, colors, side, tunnel_y0, tunnel_y1,
                            2.60, 1.12, 0.06, wall_bottom0, wall_bottom1,
                            HOLD_CEILING, "INTERIOR", "WHITE", "YELLOW")
    append_ceiling(verts, faces, colors, tunnel_y0, tunnel_y1,
                   2.70, 1.22, HOLD_CEILING, HOLD_CEILING + 0.12, "INTERIOR")
    for rib_y in (28.0, 32.0):
        w = taper_width(rib_y, tunnel_y0, tunnel_y1, 2.60, 1.12)
        rib_bottom = floor_top + (rib_y - y1) * math.tan(RAMP_CLOSED) + 0.02
        rib_height = HOLD_CEILING - rib_bottom
        for side in (-1, 1):
            append_box(verts, faces, colors,
                       (side * (w - 0.04), rib_y, rib_bottom + rib_height * 0.5),
                       (0.12, 0.14, rib_height), "INTERIOR_DARK")
        append_box(verts, faces, colors, (0, rib_y, HOLD_CEILING - 0.05),
                   (w * 2.0 - 0.06, 0.14, 0.12), "INTERIOR_DARK")
    for lamp_y in (27.5, 31.5, 34.6):
        w = taper_width(lamp_y, tunnel_y0, tunnel_y1, 2.60, 1.12)
        append_box(verts, faces, colors, (0, lamp_y, HOLD_CEILING - 0.04),
                   (min(0.40, w * 1.4), 1.6, 0.08), "LIGHT")

    return mesh_object("CargoHoldInterior", verts, faces, colors, parent_group,
                       smooth=False)


def build_cargo_ramp():
    hinge = group("RearCargoRampHinge", root)
    hinge.location = (0.0, 25.0, HOLD_FLOOR)
    hinge.rotation_euler = (RAMP_CLOSED, 0.0, 0.0)

    verts = []
    faces = []
    colors = []
    w0, w1 = 2.45, 1.02
    thickness = 0.22
    base = len(verts)
    verts.extend([(-w0, 0.0, 0.0), (w0, 0.0, 0.0),
                  (w1, RAMP_LENGTH, 0.0), (-w1, RAMP_LENGTH, 0.0),
                  (-w0, 0.0, -thickness), (w0, 0.0, -thickness),
                  (w1, RAMP_LENGTH, -thickness), (-w1, RAMP_LENGTH, -thickness)])
    faces.extend([(base + 0, base + 1, base + 2, base + 3),
                  (base + 7, base + 6, base + 5, base + 4),
                  (base + 0, base + 3, base + 7, base + 4),
                  (base + 1, base + 5, base + 6, base + 2),
                  (base + 0, base + 4, base + 5, base + 1),
                  (base + 3, base + 2, base + 6, base + 7)])
    colors.extend(["RAMP_DECK", "RAMP_PAINT", "RAMP_PAINT",
                   "RAMP_PAINT", "RAMP_PAINT", "RAMP_PAINT"])

    for side in (-1, 1):
        wall_w0 = taper_width(0.25, 0.0, RAMP_LENGTH, w0, w1)
        wall_w1 = taper_width(10.85, 0.0, RAMP_LENGTH, w0, w1)
        append_wall(verts, faces, colors, side, 0.25, 10.85,
                    wall_w0, wall_w1, 0.06, 0.0, 0.90,
                    "RAMP_DECK", "RAMP_PAINT", "YELLOW")

    for tread_idx in range(9):
        tread_y = 0.75 + tread_idx * 1.10
        tread_w = taper_width(tread_y, 0.0, RAMP_LENGTH, w0, w1) * 2.0 - 0.34
        append_box(verts, faces, colors, (0, tread_y, 0.07),
                   (tread_w, 0.18, 0.06), "STEEL")

    append_box(verts, faces, colors, (0, RAMP_LENGTH - 0.08, 0.08),
               (w1 * 2.0 - 0.10, 0.18, 0.10), "YELLOW")
    append_box(verts, faces, colors, (0, RAMP_LENGTH - 0.72, 0.13),
               (0.62, 0.36, 0.14), "DARK_GREY")
    for side in (-1, 1):
        for lamp_y in (2.2, 5.6, 9.0):
            width = taper_width(lamp_y, 0.0, RAMP_LENGTH, w0, w1) + 0.03
            append_box(verts, faces, colors,
                       (side * width, lamp_y, 0.93), (0.08, 0.26, 0.06), "LIGHT")
    for side in (-1, 1):
        for y_anchor in (1.8, 4.3, 6.8, 9.3):
            width = taper_width(y_anchor, 0.0, RAMP_LENGTH, w0, w1)
            append_box(verts, faces, colors,
                       (side * (width - 0.28), y_anchor, 0.03),
                       (0.16, 0.16, 0.03), "DARK_GREY")

    ramp = mesh_object("RearCargoRamp", verts, faces, colors, None,
                       smooth=False)
    ramp.parent = hinge
    return hinge


def build_ramp_frame(parent_group):
    adopt(add_beveled_cylinder("RearCargoRampHingeAxis", (0, 25.0, HOLD_FLOOR),
                               0.12, 5.55, "STEEL", vertices=14, bevel_width=0.01,
                               rotation=(0, math.pi / 2, 0)), parent_group)
    for side in (-1, 1):
        adopt(add_beveled_box(f"RearCargoHydraulicRam_{side}",
                              (side * 1.65, 23.2, 4.62), (0.18, 3.2, 0.18),
                              "DARK_GREY", bevel_width=0.02,
                              rotation=(math.radians(-4.0), 0, 0)), parent_group)


def build_cutout_trim(parent_group):
    for angle_deg in (120.0, 240.0):
        verts = []
        faces = []
        colors = []
        stations = [station for station in FUSELAGE
                    if 25.0 - 1e-6 <= station[0] <= 35.6 + 1e-6]
        angle = math.radians(angle_deg)
        radial = Vector((math.sin(angle), 0.0, math.cos(angle))).normalized()
        tangential = Vector((math.cos(angle), 0.0, -math.sin(angle))).normalized()
        for y, rx, rz, center in stations:
            point = Vector((rx * math.sin(angle), y, center + rz * math.cos(angle)))
            point += radial * 0.035
            for r_off, t_off in [(-0.075, -0.065), (-0.075, 0.065),
                                 (0.075, -0.065), (0.075, 0.065)]:
                corner = point + radial * r_off + tangential * t_off
                verts.append(tuple(corner))
        for index in range(len(stations) - 1):
            base = index * 4
            following = (index + 1) * 4
            for edge in range(4):
                nxt = (edge + 1) % 4
                faces.append((base + edge, base + nxt, following + nxt, following + edge))
                colors.append("YELLOW")
        mesh_object(f"CargoMouthTrim_{int(angle_deg)}", verts, faces, colors,
                    parent_group, smooth=False)


# ---------------------------------------------------------------------------
# Fuselage assembly, livery and glazing
# ---------------------------------------------------------------------------

body_group = group("Fuselage")
loft("CargoFuselage_IntegratedCockpit", FUSELAGE, body_group,
     lambda station, angle: "WHITE", bands=(8.8, 7.8, 5.7),
     band_color=fuselage_color, cutout=CUTOUT)
build_cargo_hold(body_group)
build_cutout_trim(body_group)
build_ramp_frame(body_group)
build_cargo_ramp()
adopt(add_beveled_cylinder("APU_Exhaust", (0, 41.8, 10.1), 0.22, 0.4,
                           "DARK_GREY", vertices=12, bevel_width=0.02,
                           rotation=(math.pi / 2, 0, 0)), body_group)

markings = group("LiveryMarkings", body_group)
font_path = Path("C:/Windows/Fonts/arialbd.ttf")
font = bpy.data.fonts.load(str(font_path)) if font_path.exists() else None


def lettering(text, side, y, z, size, name, key="BLUE"):
    curve = bpy.data.curves.new(name, "FONT")
    curve.body = text
    curve.size = size
    curve.align_y = "BOTTOM_BASELINE"
    curve.resolution_u = 3
    if font:
        curve.font = font
    obj = bpy.data.objects.new(name, curve)
    model_collection.objects.link(obj)
    obj.location = (0, y, z)
    obj.rotation_euler = (math.pi / 2, 0, side * math.pi / 2)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for vertex in obj.data.vertices:
        vertex.co.x = side * (fuselage_surface(vertex.co.y, vertex.co.z) + 0.025)
    obj.data.materials.clear()
    obj.data.materials.append(MATERIALS[MATERIAL_FOR[key]])
    for polygon in obj.data.polygons:
        polygon.material_index = 0
    add_solidify(obj, 0.015)
    obj.parent = markings
    return obj


for side, label in [(1, "Starboard"), (-1, "Port")]:
    lettering("ANTONOV 225", side, -31.0 if side == 1 else -23.6,
              9.15, 0.85, f"{label}_Antonov225")
    lettering("INTERNATIONAL CARGO", side, -29.9 if side == 1 else -24.3,
              10.12, 0.38, f"{label}_Cargo")
    lettering("UR-82060", side, 18.0 if side == 1 else 23.3,
              9.05, 0.75, f"{label}_Registration", "DARK_SLATE")

cockpit_group = group("CockpitGlazing", body_group)


def glazing(name, side, y0, y1, a0, a1, parent):
    steps_y, steps_a = 4, 3
    row = steps_a + 1
    vertices = []
    for iy in range(steps_y + 1):
        y = y0 + (y1 - y0) * iy / steps_y
        rx, rz, center = fuselage_section(y)
        for ia in range(row):
            angle = math.radians(a0 + (a1 - a0) * ia / steps_a)
            nx, nz = math.sin(angle) / rx, math.cos(angle) / rz
            length = math.hypot(nx, nz)
            vertices.append((side * (rx * math.sin(angle) + nx / length * 0.045), y,
                             center + rz * math.cos(angle) + nz / length * 0.045))
    faces = [(iy * row + ia, iy * row + ia + 1,
              (iy + 1) * row + ia + 1, (iy + 1) * row + ia)
             for iy in range(steps_y) for ia in range(steps_a)]
    obj = mesh_object(name, vertices, faces, ["GLASS"] * len(faces), parent,
                      smooth=True)
    add_solidify(obj, 0.025)
    return obj


for side, label in [(1, "Starboard"), (-1, "Port")]:
    for index, (a0, a1) in enumerate([(22.0, 36.0), (38.0, 52.0)], start=1):
        glazing(f"{label}_Windshield_{index}", side, -40.3, -38.8,
                a0, a1, cockpit_group)
    for index, (a0, a1) in enumerate([(54.0, 62.0), (64.0, 70.0)], start=1):
        glazing(f"{label}_SideWindow_{index}", side, -38.6, -36.4,
                a0, a1, cockpit_group)


# ---------------------------------------------------------------------------
# Wings, tail, engines and gear
# ---------------------------------------------------------------------------

wings_group = group("Wings")
AIRFOIL = [(0.0, 0.0), (0.065, 0.34), (0.22, 0.55), (0.48, 0.46),
           (0.76, 0.24), (1.0, 0.0), (0.76, -0.14), (0.34, -0.23), (0.075, -0.15)]
MAIN_WING = [(0.0, -12.5, 9.0, 10.5, 2.05),
             (3.5, -12.0, 8.8, 10.5, 1.9),
             (10.5, -9.7, 9.0, 10.65, 1.6),
             (21.5, -3.8, 11.0, 10.85, 1.15),
             (33.0, 3.8, 13.6, 11.2, 0.68),
             (41.6, 9.65, 15.3, 11.6, 0.36),
             (43.0, 10.7, 15.8, 11.7, 0.25),
             (44.0, 11.6, 15.85, 11.85, 0.12)]
TAIL_WING = [(0.0, 24.5, 35.2, 10.2, 1.0),
             (5.0, 25.5, 36.2, 10.35, 0.9),
             (13.0, 29.0, 38.1, 10.5, 0.55),
             (16.0, 31.0, 38.6, 10.7, 0.2)]


def wing(name, stations, side, parent, trim=False):
    vertices = []
    for span, leading, trailing, z, thickness in stations:
        for fraction, height in AIRFOIL:
            vertices.append((side * span, leading + fraction * (trailing - leading),
                             z + height * thickness))
    faces = []
    colors = []
    count = len(AIRFOIL)
    for section in range(len(stations) - 1):
        for index in range(count):
            faces.append((section * count + index,
                          section * count + (index + 1) % count,
                          (section + 1) * count + (index + 1) % count,
                          (section + 1) * count + index))
            color = "WHITE" if index < 5 else "LIGHT_GREY"
            if trim and section == len(stations) - 3:
                color = "BLUE"
            if trim and section == len(stations) - 2:
                color = "YELLOW"
            colors.append(color)
    faces.extend([tuple(reversed(range(count))),
                  tuple((len(stations) - 1) * count + i for i in range(count))])
    colors.extend(["WHITE", "WHITE"])
    return mesh_object(name, vertices, faces, colors, parent)


for side, label in [(1, "Starboard"), (-1, "Port")]:
    wing(f"{label}_SweptWing", MAIN_WING, side, wings_group, trim=True)


def wing_station(span):
    for start, end in zip(MAIN_WING, MAIN_WING[1:]):
        if start[0] <= span <= end[0]:
            t = (span - start[0]) / (end[0] - start[0])
            return tuple(a + t * (b - a) for a, b in zip(start[1:], end[1:]))
    return MAIN_WING[-1][1:]


for side, label in [(1, "Starboard"), (-1, "Port")]:
    for index, span in enumerate((7.0, 13.0, 19.0, 25.0, 31.0, 37.0), start=1):
        leading, trailing, z, thickness = wing_station(span)
        add_beveled_box(f"{label}_FlapTrackFairing_{index}",
                        (side * span, trailing + 0.2, z - 0.42),
                        (0.80, 4.0, 0.70), "LIGHT_GREY",
                        bevel_width=0.16, parent=wings_group)

tail_group = group("TwinTail")
FIN_X = 16.0
for side, label in [(1, "Starboard"), (-1, "Port")]:
    wing(f"{label}_HorizontalStabilizer", TAIL_WING, side, tail_group)
    outline = [(30.8, 10.2), (33.6, 15.4), (35.3, 18.3),
               (38.5, 18.3), (39.3, 10.2)]
    vertices = [(side * FIN_X + offset, y, z)
                for offset in (-0.25, 0.25) for y, z in outline]
    faces = [tuple(range(4, -1, -1)), tuple(range(5, 10))]
    faces += [(i, (i + 1) % 5, (i + 1) % 5 + 5, i + 5) for i in range(5)]
    mesh_object(f"{label}_VerticalFin", vertices, faces, ["WHITE"] * len(faces),
                tail_group)
    for z0, z1, key in [(11.2, 12.6, "BLUE"), (12.6, 13.3, "YELLOW")]:
        def leading_at(z):
            return 30.8 + (z - 10.2) / (15.4 - 10.2) * 2.8

        def trailing_at(z):
            return 39.3 + (z - 10.2) / (18.3 - 10.2) * (38.5 - 39.3)

        for face_side in (-1, 1):
            x = side * FIN_X + face_side * 0.255
            vertices = [(x, leading_at(z0) + 0.03, z0),
                        (x, trailing_at(z0) - 0.03, z0),
                        (x, trailing_at(z1) - 0.03, z1),
                        (x, leading_at(z1) + 0.03, z1)]
            mesh_object(f"{label}_FinStripe_{key}_{face_side}", vertices,
                        [(0, 1, 2, 3), (3, 2, 1, 0)], [key, key], tail_group)

engines_group = group("SixEngines")
NACELLE_PROFILE = [(-3.8, 1.48), (-3.64, 1.70), (-3.22, 1.83),
                   (-1.6, 1.88), (1.6, 1.63), (3.35, 1.25),
                   (3.55, 1.08), (3.55, 0.86), (2.65, 0.92)]


def engine(side, slot, x, y, z, size):
    parent = group(f"{'Starboard' if side == 1 else 'Port'}_Engine_{slot}", engines_group)
    angles = 36
    vertices = []
    for distance, radius in NACELLE_PROFILE:
        for sector in range(angles):
            angle = TAU * sector / angles
            vertices.append((side * x + size * radius * math.sin(angle),
                             y + distance, z + size * radius * math.cos(angle)))
    faces = []
    colors = []
    for section in range(len(NACELLE_PROFILE) - 1):
        for sector in range(angles):
            following = (sector + 1) % angles
            faces.append((section * angles + sector,
                          section * angles + following,
                          (section + 1) * angles + following,
                          (section + 1) * angles + sector))
            angle = min((sector + 0.5) * 360 / angles, 360 - (sector + 0.5) * 360 / angles)
            color = "WHITE"
            if section == 0:
                color = "LIGHT_GREY"
            elif section >= 6:
                color = "DARK_GREY"
            elif section in (2, 3) and 78 <= angle < 95:
                color = "YELLOW"
            elif section in (2, 3) and 95 <= angle < 113:
                color = "BLUE"
            colors.append(color)
    shell = mesh_object("Nacelle", vertices, faces, colors, parent, smooth=True)
    rim_vertices = []
    for yy, radius in [(-3.8, 1.48), (-3.8, 1.24), (-2.84, 1.19)]:
        for sector in range(angles):
            angle = TAU * sector / angles
            rim_vertices.append((side * x + radius * size * math.sin(angle),
                                 y + yy, z + radius * size * math.cos(angle)))
    rim_faces = []
    for section in range(2):
        for sector in range(angles):
            rim_faces.append((section * angles + sector,
                              section * angles + (sector + 1) % angles,
                              (section + 1) * angles + (sector + 1) % angles,
                              (section + 1) * angles + sector))
    rim = mesh_object("IntakeLip_InnerDuct", rim_vertices, rim_faces,
                      ["STEEL"] * angles + ["DARK_GREY"] * angles, parent, True)
    fan_y = y - 2.83
    fan = adopt(add_beveled_cylinder("FanBack", (side * x, fan_y + 0.08, z),
                1.19 * size, 0.12, "BLACK", vertices=32, bevel_width=0,
                rotation=(math.pi / 2, 0, 0)), parent)
    blades_vertices = []
    blades_faces = []
    blades_colors = []
    for blade in range(12):
        angle = TAU * blade / 12
        index = len(blades_vertices)
        for radius, offset in [(0.26, -0.045), (1.11, 0.19),
                               (1.11, 0.43), (0.26, 0.30)]:
            blades_vertices.append((side * x + radius * size * math.sin(angle + offset),
                                    fan_y - 0.025,
                                    z + radius * size * math.cos(angle + offset)))
        blades_faces.extend([tuple(index + i for i in range(4)),
                             tuple(index + i for i in (3, 2, 1, 0))])
        blades_colors.extend(["STEEL", "STEEL"])
    blades = mesh_object("TurbofanBlades", blades_vertices, blades_faces,
                         blades_colors, parent)
    spinner = adopt(add_beveled_cylinder("FanSpinner", (side * x, fan_y - 0.20, z),
                    0.29 * size, 0.48, "LIGHT_GREY", vertices=16, bevel_width=0.10,
                    rotation=(math.pi / 2, 0, 0)), parent)
    join_objects([shell, rim, fan, blades, spinner],
                 f"Engine_{slot}_NacelleAndFan", parent, True)
    pylon = adopt(add_beveled_box("SweptPylon", (side * x, y + 2.0, z + 2.15),
                  (0.60, 4.1, 1.7), "WHITE", bevel_width=0.15,
                  rotation=(math.radians(-12), 0, 0)), parent)
    pylon.name = f"Engine_{slot}_Pylon"


for side in (-1, 1):
    for slot, (x, y, z, size) in enumerate([(10.5, -11.8, 7.72, 1.0),
                                           (21.5, -5.7, 7.95, 0.98),
                                           (33.0, 1.7, 8.2, 0.95)], start=1):
        engine(side, slot, x, y, z, size)

gear_group = group("LandingGear_Extended")
main_gear = group("MainGear_28Wheels", gear_group)
nose_gear = group("NoseGear_4Wheels", gear_group)


def wheel(name, x, y, z, radius, parent):
    tire = add_torus("Tire", (x, y, z), radius * 0.76, radius * 0.24, "BLACK",
                     major_segments=20, minor_segments=8,
                     rotation=(0, math.pi / 2, 0))
    hub = add_beveled_cylinder("Hub", (x, y, z), radius * 0.46, radius * 0.57,
                               "STEEL", vertices=16, bevel_width=0.045,
                               rotation=(0, math.pi / 2, 0))
    center = add_beveled_cylinder("AxleCap", (x, y, z), radius * 0.19,
                                  radius * 0.62, "DARK_GREY", vertices=12,
                                  bevel_width=0.025, rotation=(0, math.pi / 2, 0))
    return join_objects([tire, hub, center], name, parent, True)


for side, label in [(-1, "Port"), (1, "Starboard")]:
    for axle in range(7):
        y = -0.8 + axle * 1.70
        for pair, x in enumerate((2.73, 3.65), start=1):
            wheel(f"{label}_MainWheel_{axle + 1:02}_{pair}", side * x, y, 0.9,
                  0.9, main_gear)
        adopt(add_beveled_cylinder(f"{label}_MainStrut_{axle + 1:02}",
              (side * 2.80, y, 2.5), 0.15, 3.25, "STEEL", vertices=10,
              bevel_width=0.03), main_gear)
        adopt(add_beveled_box(f"{label}_Axle_{axle + 1:02}",
              (side * 3.17, y, 0.98), (1.50, 0.22, 0.25), "DARK_GREY",
              bevel_width=0.05), main_gear)
    adopt(add_beveled_box(f"{label}_GearBayDoor", (side * 3.19, 4.3, 3.9),
          (0.25, 13.5, 0.80), "WHITE", bevel_width=0.18), main_gear)

for strut, x in enumerate((-0.90, 0.90), start=1):
    for pair, wheel_x in enumerate((x - 0.36, x + 0.36), start=1):
        wheel(f"NoseWheel_{strut}_{pair}", wheel_x, -29.0, 0.74, 0.74, nose_gear)
    adopt(add_beveled_cylinder(f"NoseStrut_{strut}", (x, -29.0, 2.75),
          0.16, 4.0, "STEEL", vertices=12, bevel_width=0.03), nose_gear)
    adopt(add_beveled_box(f"NoseDoor_{strut}", (x * 1.60, -29.0, 4.15),
          (0.20, 2.65, 1.0), "WHITE", bevel_width=0.08), nose_gear)


# ---------------------------------------------------------------------------
# Export and inspect
# ---------------------------------------------------------------------------

EXPORT.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action="DESELECT")
for obj in model_collection.objects:
    obj.select_set(True)
bpy.context.view_layer.objects.active = root
bpy.ops.export_scene.gltf(filepath=str(EXPORT), export_format="GLB",
                          use_selection=True, export_apply=True, export_yup=True,
                          export_cameras=False, export_lights=False,
                          export_extras=True, export_animations=False,
                          export_texcoords=False, export_tangents=False,
                          export_image_format="AUTO")

triangle_count = 0
for obj in model_collection.objects:
    if obj.type == "MESH":
        obj.data.calc_loop_triangles()
        triangle_count += len(obj.data.loop_triangles)

with open(EXPORT, "rb") as handle:
    glb = handle.read()
chunk_length = struct.unpack_from("<I", glb, 12)[0]
document = json.loads(glb[20:20 + chunk_length])
print("GLB_MATERIALS:", [material.get("name") for material in document.get("materials", [])])
print("GLB_NODES:")
for node_index, node in enumerate(document.get("nodes", [])):
    name = node.get("name", "")
    if "AN225" in name or "Ramp" in name or "Cargo" in name or name in (
            "Fuselage", "Wings", "TwinTail", "SixEngines", "LandingGear_Extended"):
        print(f"  [{node_index}] {name} children={node.get('children', [])}")

# ---------------------------------------------------------------------------
# Preview studio (never exported)
# ---------------------------------------------------------------------------

studio = bpy.data.collections.new("PreviewStudio_NotForExport")
bpy.context.scene.collection.children.link(studio)


def studio_object(name, data, location):
    obj = bpy.data.objects.new(name, data)
    studio.objects.link(obj)
    obj.location = location
    return obj


floor_mat = bpy.data.materials.new("Preview_Backdrop")
floor_mat.use_nodes = True
floor_nodes = floor_mat.node_tree.nodes
floor_nodes.clear()
floor_output = floor_nodes.new("ShaderNodeOutputMaterial")
floor_bsdf = floor_nodes.new("ShaderNodeBsdfPrincipled")
floor_bsdf.inputs["Base Color"].default_value = (0.18, 0.23, 0.24, 1)
floor_bsdf.inputs["Roughness"].default_value = 0.82
floor_mat.node_tree.links.new(floor_bsdf.outputs["BSDF"], floor_output.inputs["Surface"])
floor_mesh = bpy.data.meshes.new("PreviewGround")
floor_mesh.from_pydata([(-400, -400, -0.015), (400, -400, -0.015),
                        (400, 400, -0.015), (-400, 400, -0.015)], [], [(0, 1, 2, 3)])
floor = studio_object("PreviewGround", floor_mesh, (0, 0, 0))
floor_mesh.materials.append(floor_mat)

scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.resolution_x = 1600
scene.render.resolution_y = 1000
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.view_settings.view_transform = "AgX"
scene.world = bpy.data.worlds.new("PreviewSky")
scene.world.use_nodes = True
world_nodes = scene.world.node_tree.nodes
world_nodes.clear()
world_output = world_nodes.new("ShaderNodeOutputWorld")
background = world_nodes.new("ShaderNodeBackground")
background.inputs["Color"].default_value = (0.52, 0.68, 0.82, 1)
background.inputs["Strength"].default_value = 0.55
scene.world.node_tree.links.new(background.outputs["Background"],
                                world_output.inputs["Surface"])
sun_data = bpy.data.lights.new("PreviewSun", "SUN")
sun_data.energy = 2.8
sun_data.angle = math.radians(8)
sun = studio_object("PreviewSun", sun_data, (-60, -70, 100))
sun.rotation_euler = Vector((60, 70, -100)).to_track_quat("-Z", "Y").to_euler()
fill_data = bpy.data.lights.new("PreviewFill", "AREA")
fill_data.energy = 95000
fill_data.shape = "DISK"
fill_data.size = 80
fill = studio_object("PreviewFill", fill_data, (70, -70, 90))
fill.rotation_euler = (Vector((0, 0, 6)) - fill.location).to_track_quat("-Z", "Y").to_euler()
camera_data = bpy.data.cameras.new("PreviewCamera")
camera_data.type = "ORTHO"
camera_data.clip_end = 1200
camera = studio_object("PreviewCamera", camera_data, (115, -140, 76))
scene.camera = camera


def set_view(location, scale, target=(0, 0, 7), ortho=True, lens=32.0):
    camera.location = location
    camera.rotation_euler = (Vector(target) - Vector(location)).to_track_quat("-Z", "Y").to_euler()
    camera_data.type = "ORTHO" if ortho else "PERSP"
    if ortho:
        camera_data.ortho_scale = scale
    else:
        camera_data.lens = lens


set_view((115, -140, 76), 121)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.region_3d.view_distance = 110
            area.spaces.active.region_3d.view_location = Vector((0, 0, 7))
            area.spaces.active.clip_end = 2000
            area.spaces.active.shading.type = "MATERIAL"
PREVIEW.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE))

for name, location, scale, target in [
    ("hero", (115, -140, 76), 121, (0, 0, 7)),
    ("side", (145, -8, 30), 101, (0, 0, 7)),
    ("top", (0, -0.01, 180), 149, (0, 0, 7)),
    ("tail", (-95, 155, 60), 125, (0, 4, 8)),
    ("nose", (18, -63, 17), 22, (0, -36, 8.6)),
]:
    set_view(location, scale, target)
    scene.render.filepath = str(PREVIEW / f"an225_preview_{name}.png")
    bpy.ops.render.render(write_still=True)

# Temporary open-ramp and hold renders.
ramp_hinge = bpy.data.objects.get("RearCargoRampHinge")
if ramp_hinge:
    ramp_hinge.rotation_euler.x = RAMP_OPEN
    interior_light_data = bpy.data.lights.new("PreviewHoldLight", "AREA")
    interior_light_data.energy = 1200
    interior_light_data.shape = "DISK"
    interior_light_data.size = 3.0
    interior_light = studio_object("PreviewHoldLight", interior_light_data, (0, 10, 8.0))
    interior_light.rotation_euler = (Vector((0, 20, 5.5)) - interior_light.location)\
        .to_track_quat("-Z", "Y").to_euler()

    floor.hide_render = False
    set_view((84, 150, 35), 55, (0, 12, 5.5))
    scene.render.filepath = str(PREVIEW / "an225_preview_ramp_open.png")
    bpy.ops.render.render(write_still=True)

    floor.hide_render = True
    set_view((0, 8.0, 7.0), 18, (0, 28.0, 6.3), ortho=False, lens=18.0)
    scene.render.filepath = str(PREVIEW / "an225_preview_hold.png")
    bpy.ops.render.render(write_still=True)

    floor.hide_render = False
    ramp_hinge.rotation_euler.x = RAMP_CLOSED
    bpy.data.objects.remove(interior_light, do_unlink=True)
set_view((115, -140, 76), 121)
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE))

print(f"AN225_COMPLETE: {triangle_count} triangles, {EXPORT.stat().st_size} GLB bytes")
print(f"SOURCE: {SOURCE}")
print(f"EXPORT: {EXPORT}")
print(f"PREVIEWS: {PREVIEW}")
