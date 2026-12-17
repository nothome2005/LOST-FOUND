"""
Builds the Antonov An-225 Mriya used by the hangar landing sequence.

The aircraft is authored in metres with the nose pointing along Blender -Y
(Godot +Z after glTF conversion).  It is exported closed, with a rear belly
cargo hold and a hydraulically lowered ramp.

Run:
    blender --background --factory-startup --python create_an225_mriya.py
    Add `-- --render-previews` to render the studio reference views.
"""

import json
import math
import struct
import sys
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

RAMP_LENGTH = 11.57
RAMP_END = 36.24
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
    "Mriya Red": dict(color=(0.78, 0.047, 0.025, 1), roughness=0.38),
    "Mriya Seam": dict(color=(0.19, 0.24, 0.30, 1), roughness=0.54),
    "Mriya Paint": dict(color=(0.94, 0.915, 0.85, 1), metallic=0.02, roughness=0.36),
    "Mriya Paint Grey": dict(color=(0.48, 0.53, 0.60, 1), metallic=0.08, roughness=0.44),
    "Mriya Paint Blue": dict(color=(0.014, 0.124, 0.36, 1), metallic=0.04, roughness=0.35),
    "Mriya Paint Yellow": dict(color=(1.0, 0.66, 0.012, 1), metallic=0.03, roughness=0.40),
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
    "RED": "Mriya Red",
    "SEAM": "Mriya Seam",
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
root["wingspan_m"] = 88.4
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


def add_solidify(obj, thickness):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    modifier = obj.modifiers.new(name="Solidify", type="SOLIDIFY")
    modifier.thickness = thickness
    bpy.ops.object.modifier_apply(modifier="Solidify")
    obj.select_set(False)


def section_mesh(name, sections, material_at, parent, closed=False):
    """Skin equal-sized cross sections, with caps or a continuous inner wall."""
    count = len(sections[0])
    vertices = [vertex for section in sections for vertex in section]
    faces = []
    colors = []
    for section in range(len(sections) if closed else len(sections) - 1):
        first = section * count
        second = ((section + 1) % len(sections)) * count
        for sector in range(count):
            following = (sector + 1) % count
            faces.append((first + sector, first + following,
                          second + following, second + sector))
            colors.append(material_at(section, sector))
    if not closed:
        faces.extend([tuple(reversed(range(count))),
                      tuple((len(sections) - 1) * count + sector for sector in range(count))])
        colors.extend([material_at(0, 0), material_at(len(sections) - 2, 0)])
    return mesh_object(name, vertices, faces, colors, parent, smooth=True)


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


# ---------------------------------------------------------------------------
# Fuselage
# ---------------------------------------------------------------------------

# Longitudinal stations: distance, half beam, keel, crown, cheatline,
# gold and blue stripe widths. The keel rises into the existing ramp opening.
FUSELAGE = [
    (-42, .29, 4.94, 6.03, 5.40, .55, .435),
    (-41.88, .83, 4.83, 6.18, 5.40, .57, .53),
    (-41.50, 1.42, 4.55, 6.50, 5.38, .63, .65),
    (-40.70, 2.04, 4.05, 7.19, 5.41, .67, .76),
    (-39.50, 2.63, 3.62, 7.99, 5.52, .77, .86),
    (-38, 3.09, 3.22, 8.83, 5.68, .82, .87),
    (-36, 3.51, 2.88, 9.64, 5.87, .84, .84),
    (-34, 3.78, 2.64, 10.22, 6.02, .83, .80),
    (-32, 3.97, 2.48, 10.87, 6.13, .80, .78),
    (-30, 4.08, 2.39, 11.47, 6.20, .76, .76),
    (-28, 4.14, 2.32, 11.82, 6.22, .73, .73),
    (-25, 4.18, 2.28, 11.98, 6.20, .70, .70),
    (-20, 4.20, 2.25, 12.02, 6.02, .68, .67),
    (-13, 4.20, 2.25, 12.02, 5.64, .63, .65),
    (-5, 4.20, 2.25, 12.02, 5.26, .56, .64),
    (3, 4.20, 2.25, 12.02, 5.00, .49, .62),
    (10, 4.19, 2.32, 12.02, 5.04, .39, .58),
    (15, 4.13, 2.71, 11.99, 5.45, .30, .57),
    (20, 3.95, 3.45, 11.93, 6.21, .22, .56),
    (23, 3.72, 4.19, 11.89, 6.85, .16, .53),
    (25, 3.52, 4.76, 11.86, 7.31, .11, .50),
    (26.5, 3.32, 5.22, 11.83, 7.65, .08, .45),
    (28, 3.10, 5.63, 11.80, 7.98, .06, .39),
    (30, 2.98, 6.19, 11.74, 8.42, .04, .33),
    (32, 2.85, 6.74, 11.65, 8.86, .03, .26),
    (34, 2.73, 7.28, 11.53, 9.30, .02, .17),
    (RAMP_END, 2.61, 7.78, 11.43, 9.65, .01, .09),
    (37, 2.34, 8.05, 11.31, 9.92, .01, .05),
    (39, 1.55, 8.67, 11.11, 10.13, .01, .04),
    (41, .78, 9.32, 10.77, 10.16, .01, .03),
    (42, .32, 9.78, 10.42, 10.10, .01, .02),
]


def half_ring(y, width, bottom, top, line, gold, blue):
    center = (top + bottom) / 2
    radius = (top - bottom) / 2
    def angle(z):
        return math.acos((z - center) / radius)
    upper = angle(line + gold)
    lower = angle(line - blue)
    lip = max(math.radians(120), lower + .12)
    angles = [upper * i / 14 for i in range(15)]
    angles += [angle(line + .065 * gold), angle(line - .055 * blue), lower]
    angles += [(lower + lip) / 2, lip]
    angles += [lip + (math.pi - lip) * i / 9 for i in range(1, 10)]
    ring = [(width * math.sin(a), y, center + radius * math.cos(a)) for a in angles]
    if HOLD_Y1 <= y <= RAMP_END:
        # The sill wraps the full-width deck. The last two rings close the
        # underside fore and aft without spanning the opening itself.
        deck = HOLD_FLOOR + (y - HOLD_Y1) * math.tan(RAMP_CLOSED)
        ring[18] = (ring[17][0] * .984, y, (ring[17][2] + deck) / 2)
        ring[19] = (2.41, y, deck + .035)
        for k in range(1, 10):
            ring[19+k] = (2.41*(1-k/9), y, deck - .215 - .07*math.sin(k*math.pi/18))
    return ring


RINGS = [half_ring(*station) for station in FUSELAGE]


def fuselage_surface(y, z):
    # Intersect the actual faceted skin so the decals follow even the tapered nose.
    for a, b in zip(RINGS, RINGS[1:]):
        if a[0][1] <= y <= b[0][1]:
            t = (y - a[0][1]) / (b[0][1] - a[0][1])
            row = [Vector(p).lerp(Vector(q), t) for p, q in zip(a, b)]
            for p, q in zip(row, row[1:]):
                if p.z >= z >= q.z:
                    return p.lerp(q, (p.z - z) / (p.z - q.z)).x
    raise ValueError(f"Mark outside skin at {y}, {z}")


def build_skin(parent):
    rows = [ring + [(-x, y, z) for x, y, z in ring[-2:0:-1]] for ring in RINGS]
    count = len(rows[0])
    faces, colors = [], []
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        y = a[0][1]
        for j in range(count):
            edge = min(j, count - 1 - j)
            if HOLD_Y1 <= y < RAMP_END and edge >= 19:
                continue
            k = (j + 1) % count
            faces.append((i*count+j, i*count+k, (i+1)*count+k, (i+1)*count+j))
            color = "WHITE"
            if edge == 14 and y < 32:
                color = "YELLOW"
            elif edge == 16 and y < 37:
                color = "BLUE"
            elif edge >= 17:
                color = "LIGHT_GREY"
            colors.append(color)
    # Carry both colours and their white separator right across the radome.
    for j in range(count // 2):
        corners = (j, -j % count, (-j-1) % count, j+1)
        faces.append(tuple(dict.fromkeys(corners)))
        colors.append(colors[j])
    faces.append(tuple(range((len(rows)-1)*count, len(rows)*count)))
    colors.append("LIGHT_GREY")
    mesh_object("CargoFuselage", [v for row in rows for v in row], faces, colors,
                parent, smooth=False, recalc_normals=False)


# Cargo hold and rear ramp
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
    tunnel_y1 = RAMP_END
    w = 2.34
    wall_bottom0 = floor_top + 0.02
    wall_bottom1 = floor_top + (tunnel_y1 - y1) * math.tan(RAMP_CLOSED) + 0.02
    for side in (-1, 1):
        append_tapered_wall(verts, faces, colors, side, tunnel_y0, tunnel_y1,
                            w, w, 0.06, wall_bottom0, wall_bottom1,
                            HOLD_CEILING, "INTERIOR", "WHITE", "YELLOW")
    append_ceiling(verts, faces, colors, tunnel_y0, tunnel_y1,
                   2.37, 2.37, HOLD_CEILING, HOLD_CEILING + 0.12, "INTERIOR")
    append_box(verts, faces, colors, (0, tunnel_y1, (HOLD_CEILING + wall_bottom1)/2),
               (4.78, .12, HOLD_CEILING - wall_bottom1 + .13), "INTERIOR")
    for rib_y in (26.5, 28.5, 30.5, 32.5, 34.5):
        rib_bottom = floor_top + (rib_y - y1) * math.tan(RAMP_CLOSED) + 0.02
        rib_height = HOLD_CEILING - rib_bottom
        for side in (-1, 1):
            append_box(verts, faces, colors,
                       (side * (w - 0.04), rib_y, rib_bottom + rib_height * 0.5),
                       (0.12, 0.14, rib_height), "INTERIOR_DARK")
        append_box(verts, faces, colors, (0, rib_y, HOLD_CEILING - 0.05),
                   (w * 2.0 - 0.06, 0.14, 0.12), "INTERIOR_DARK")
    for lamp_y in (27.5, 31.5, 34.6):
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
    width = 2.25
    thickness = 0.22
    base = len(verts)
    verts.extend([(-width, 0.0, 0.0), (width, 0.0, 0.0),
                  (width, RAMP_LENGTH, 0.0), (-width, RAMP_LENGTH, 0.0),
                  (-width, 0.0, -thickness), (width, 0.0, -thickness),
                  (width, RAMP_LENGTH, -thickness), (-width, RAMP_LENGTH, -thickness)])
    faces.extend([(base + 0, base + 1, base + 2, base + 3),
                  (base + 7, base + 6, base + 5, base + 4),
                  (base + 0, base + 3, base + 7, base + 4),
                  (base + 1, base + 5, base + 6, base + 2),
                  (base + 0, base + 4, base + 5, base + 1),
                  (base + 3, base + 2, base + 6, base + 7)])
    colors.extend(["RAMP_DECK", "RAMP_PAINT", "RAMP_PAINT",
                   "RAMP_PAINT", "RAMP_PAINT", "RAMP_PAINT"])

    for side in (-1, 1):
        append_wall(verts, faces, colors, side, .15, RAMP_LENGTH-.22,
                    2.15, 2.15, .14, 0.0, .96, "RAMP_DECK", "RAMP_PAINT", "YELLOW")
        for i in range(8):
            y = .74 + i*1.38
            append_box(verts, faces, colors, (side*2.143, y, .48),
                       (.05, .09, .89), "STEEL")
            append_box(verts, faces, colors, (side*2.30, y, .46),
                       (.04, .085, .88), "LIGHT_GREY")
        append_box(verts, faces, colors, (side*1.92, RAMP_LENGTH/2, .009),
                   (.062, RAMP_LENGTH-.25, .018), "YELLOW")
        append_box(verts, faces, colors, (side*2.30, RAMP_LENGTH/2, .17),
                   (.045, RAMP_LENGTH-.55, .11), "BLUE")

    for tread_idx in range(19):
        tread_y = 0.48 + tread_idx * .57
        append_box(verts, faces, colors, (0, tread_y, .012),
                   (2*width - .98, .09, .024), "SEAM")

    append_box(verts, faces, colors, (0, RAMP_LENGTH - 0.08, .012),
               (width * 2.0 - 0.10, 0.16, 0.024), "YELLOW")
    append_box(verts, faces, colors, (0, RAMP_LENGTH - 0.72, .01),
               (0.62, 0.36, 0.02), "DARK_GREY")
    for side in (-1, 1):
        for lamp_y in (2.2, 5.6, 9.0):
            append_box(verts, faces, colors,
                       (side * 2.22, lamp_y, .982), (0.08, 0.26, 0.06), "LIGHT")
    for side in (-1, 1):
        for y_anchor in (1.8, 4.3, 6.8, 9.3):
            append_box(verts, faces, colors,
                       (side * (width - 0.28), y_anchor, .015),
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
        stations = [ring[19] for ring in RINGS if HOLD_Y1 <= ring[0][1] <= RAMP_END]
        angle = math.radians(angle_deg)
        radial = Vector((math.sin(angle), 0.0, math.cos(angle))).normalized()
        tangential = Vector((math.cos(angle), 0.0, -math.sin(angle))).normalized()
        for x, y, z in stations:
            point = Vector((math.copysign(x, radial.x), y, z))
            point += radial * 0.035
            for r_off, t_off in [(-0.075, -0.065), (-0.075, 0.065),
                                 (0.075, 0.065), (0.075, -0.065)]:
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
build_skin(body_group)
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
    curve.align_x = "CENTER"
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
        vertex.co.x = side * (fuselage_surface(vertex.co.y, vertex.co.z) + 0.034)
    obj.data.materials.clear()
    obj.data.materials.append(MATERIALS[MATERIAL_FOR[key]])
    for polygon in obj.data.polygons:
        polygon.material_index = 0
    obj.parent = markings
    return obj


def paint_patch(name, side, corners, key):
    # Corners in longitudinal / vertical coordinates, counterclockwise on starboard.
    verts = [(side * (fuselage_surface(y, z) + .026), y, z) for y, z in corners]
    face = tuple(range(len(verts)))
    mesh_object(name, verts, [face if side > 0 else face[::-1]], [key], markings,
                recalc_normals=False)


def badge(name, side, y, z, width, height, key):
    paint_patch(name, side, [(y + i*width/2, z + j*height/2)
                             for i, j in [(-1,-1), (1,-1), (1,1), (-1,1)]], key)


def hatch(side, y, z, width, height):
    # Rounded access panel projected onto the hull, with a recessed handle.
    verts, faces = [], []
    for i in range(32):
        angle = TAU * i / 32
        c, s = math.cos(angle), math.sin(angle)
        for inset in (0, .045):
            u = y + (width/2 - inset) * math.copysign(abs(c)**.32, c)
            v = z + (height/2 - inset) * math.copysign(abs(s)**.32, s)
            verts.append((side * (fuselage_surface(u, v) + .035), u, v))
        j = (2*i + 2) % 64
        face = (2*i, j, j+1, 2*i+1)
        faces.append(face if side > 0 else face[::-1])
    mesh_object("AccessSeal", verts, faces, ["SEAM"] * 32, markings, recalc_normals=False)
    badge("Latch", side, y + .21, z + .16, .19, .067, "DARK_SLATE")


for side, label in [(1, "Starboard"), (-1, "Port")]:
    lettering("ANTONOV 225", side, -35.75, 7.03, .87, f"{label}_Antonov225")
    lettering("INTERNATIONAL CARGO", side, -28.2, 9.60, .55, f"{label}_Cargo")
    lettering("TRANSPORTER", side, -28.2, 9.08, .52, f"{label}_Carrier")
    lettering("МРІЯ", side, -28.9, 7.51, 1.16, f"{label}_Mriya")
    lettering("UR-82060", side, 18.8, 8.40, .81, f"{label}_Registration")
    for z, key in [(7.72, "YELLOW"), (8.03, "BLUE")]:
        badge("Flag", side, -26.58, z, 1.04, .31, key)
    hatch(side, -32.22, 6.26, 1.06, 2.38)
    hatch(side, -29.84, 5.12, 1.18, 2.06)
    hatch(side, 14.6, 9.1, .81, 1.18)
    badge("ServiceVent", side, -22.9, 8.85, .49, .39, "DARK_SLATE")
    badge("Warning", side, -22.10, 8.85, .74, .43, "YELLOW")
    for i in range(3):
        badge("Stencil", side, -22.1, 8.74 + i*.10, .55, .029, "SEAM")


def flight_deck():
    # Wrap the panes around the pitched front, sharing edges with the white posts.
    # Each row specifies height, half-width and the leading edge of the roof.
    levels = [(7.45, 2.64, -37.63), (9.35, 2.50, -36.58),
              (10.25, 2.31, -35.56), (10.44, 2.23, -35.30),
              (11.18, 1.99, -34.53), (11.33, 1.94, -34.28),
              (11.71, 1.59, -33.34), (11.96, 1.08, -31.48),
              (12.035, .54, -29.22)]
    arc = [(0, 0), (.022, .004), (.55, .16), (.59, .19), (.86, .72),
           (.89, .79), (.986, 1.56), (.994, 1.66), (1, 2.44),
           (1, 2.58), (.99, 3.29), (.96, 4.2)]
    rows = []
    for z, width, nose in levels:
        half = [(width*x, nose + dy, z) for x, dy in arc]
        half += [(width*.52, -23, z - .75)]
        rows.append(half + [(-x, y, h) for x, y, h in half[:0:-1]])
    def pane(row, sector):
        edge = min(sector, len(rows[0])-1-sector)
        return "GLASS" if row == 3 and edge in (1, 3, 5, 7, 9) else "WHITE"
    deck = section_mesh("FlightDeck", rows, pane, body_group)
    for polygon in deck.data.polygons:
        polygon.use_smooth = False


flight_deck()


# Wings, tail, engines and gear
wings_group = group("Wings")
AIRFOIL = [(0.0, 0.0), (0.025, 0.21), (0.085, 0.39), (0.20, 0.50),
           (0.34, 0.52), (0.52, 0.41), (0.71, 0.27), (0.86, 0.13),
           (0.97, 0.045), (1.0, 0.0), (0.97, -0.032), (0.83, -0.085),
           (0.63, -0.145), (0.42, -0.21), (0.23, -0.24), (0.09, -0.175),
           (0.025, -0.085)]
MAIN_WING = [(0, -19.5, 1.8, 10.86, 3.25),
             (4, -19.5, 1.8, 10.86, 3.20),
             (6.5, -18.5, 1.8, 10.94, 3.08),
             (11, -15.62, 2.22, 10.62, 2.69),
             (19, -10.52, 4.48, 9.76, 2.15),
             (27, -5.42, 6.75, 8.90, 1.56),
             (35, -.32, 9.02, 8.04, 1.05),
             (41.2, 3.64, 10.78, 7.38, .71),
             (43, 4.78, 11.29, 7.19, .57),
             (44, 5.61, 11.45, 7.08, .40),
             (44.2, 6.37, 11.30, 7.06, .25)]
TAIL_WING = [(0, 24.8, 34.4, 10.68, 1.55),
             (3, 25.5, 35.1, 10.78, 1.30),
             (12, 30.3, 38.1, 11.03, .94),
             (15.6, 32.22, 39.3, 11.13, .75),
             (16, 32.44, 39.43, 11.14, .68)]


def wing(name, stations, side, parent, trim=False):
    # Inset hinge lines at the slat and flap boundaries, with transverse breaks.
    profile = AIRFOIL.copy()
    for k in (6, 2):
        f, h = profile[k]
        f1, h1 = profile[k + 1]
        profile.insert(k + 1, (f + .004, h + .004*(h1-h)/(f1-f)))
    ribs = []
    for i, station in enumerate(stations):
        if 1 < i < len(stations)-1:
            prev = stations[i-1]
            ribs.append([v + (w-v)*.045/(station[0]-prev[0]) for v, w in zip(station, prev)])
        ribs.append(station)
    sections = [[(side * span, leading + f * (trailing - leading), z + h * thickness)
                 for f, h in profile] for span, leading, trailing, z, thickness in ribs]

    def material_at(section, sector):
        span = ribs[section][0]
        if trim and span >= 43:
            return "RED"
        if sector >= 11:
            return "LIGHT_GREY"
        if span > 3 and (sector in (2, 7) or
                         (sector >= 8 and ribs[section+1][0]-span < .06)):
            return "SEAM"
        if trim and sector < 2 and 11 <= span < 41.2:
            return "STEEL"
        return "WHITE"

    obj = section_mesh(name, sections, material_at, parent)
    for polygon in obj.data.polygons:
        polygon.use_smooth = False
    return obj


def wing_station(span):
    for start, end in zip(MAIN_WING, MAIN_WING[1:]):
        if start[0] <= span <= end[0]:
            t = (span - start[0]) / (end[0] - start[0])
            return tuple(a + t * (b - a) for a, b in zip(start[1:], end[1:]))
    return MAIN_WING[-1][1:]


def fairing(name, stations, parent, key="LIGHT_GREY"):
    angles = [TAU * sector / 20 for sector in range(20)]
    sections = [[(x + width * math.sin(angle), y, z + height * math.cos(angle))
                 for angle in angles] for y, x, z, width, height in stations]
    return section_mesh(name, sections, lambda section, sector: key, parent)


for side, label in [(1, "Starboard"), (-1, "Port")]:
    wing(f"{label}_SweptWing", MAIN_WING, side, wings_group, trim=True)
    for index, span in enumerate((7.0, 13.0, 19.0, 25.0, 31.0, 37.0), start=1):
        _, trailing, z, _ = wing_station(span)
        scale = 1.0 - (span - 7.0) / 65.0
        x = side * span
        fairing(f"{label}_FlapTrackFairing_{index}", [
            (trailing - 3.3 * scale, x, z - 0.12, 0.055, 0.055),
            (trailing - 2.6 * scale, x, z - 0.22, 0.29 * scale, 0.29 * scale),
            (trailing - 0.8 * scale, x, z - 0.23, 0.35 * scale, 0.34 * scale),
            (trailing + 0.1 * scale, x, z - 0.24, 0.29 * scale, 0.26 * scale),
            (trailing + 1.5 * scale, x, z - 0.14, 0.13 * scale, 0.12 * scale),
            (trailing + 1.9 * scale, x, z - 0.09, 0.04, 0.04),
        ], wings_group)

tail_group = group("TwinTail")


def vertical_fin(side, label):
    # The lower lobe extends below the stabilizer. Two tapered stripes sweep
    # towards the rudder, cut directly into the profile on both sides.
    profile = [(0, .04), (.05, .27), (.19, .46), (.32, .50), (.52, .43),
               (.74, .29), (.746, .29), (.91, .14), (1, .032)]
    outline = profile + [(f, -h) for f, h in reversed(profile)]
    levels = [(7.52, 34.05, 39.34, .42), (7.72, 33.40, 39.56, .78),
              (8.12, 33.00, 39.62, .89), (10.92, 30.53, 39.94, 1.12),
              (11.42, 30.81, 40.0, 1.12), (18.86, 36.66, 40.76, .54),
              (19.26, 37.25, 40.77, .43), (19.39, 37.91, 40.61, .31)]
    def vertex(z, f, h):
        for a, b in zip(levels, levels[1:]):
            if a[0] <= z <= b[0]:
                t = (z-a[0])/(b[0]-a[0])
                lead, trail, width = [u+(v-u)*t for u, v in zip(a[1:], b[1:])]
                return (side*(15.61 + .045*(z-11) + h*width), lead+f*(trail-lead), z)
    rows = [[vertex(z, f, h) for f, h in outline] for z, *_ in levels[:3]]
    for slope in (2.45, 3.35, 5.52):
        rows.append([vertex(9.40 + .7*f + slope*max(.005,(f-.19)/.81), f, h) for f, h in outline])
    rows += [[vertex(z, f, h) for f, h in outline] for z, *_ in levels[-3:]]
    # Keep the leading edge at the stabilizer junction, independent of paint.
    for i in (3, 4, 5):
        for j, (f, h) in enumerate(outline):
            if f <= .05:
                rows[i][j] = vertex(10.92 + (i-4)*.24, f, h)
    def paint(row, sector):
        edge = min(sector, len(outline)-2-sector)
        if row in (3, 4) and edge >= 2:
            return "YELLOW" if row == 3 else "BLUE"
        return "SEAM" if edge == 5 else "WHITE"
    fin = section_mesh(label + "_VerticalFin", rows, paint, tail_group)
    for poly in fin.data.polygons:
        poly.use_smooth = False


for side, label in [(1, "Starboard"), (-1, "Port")]:
    wing(f"{label}_HorizontalStabilizer", TAIL_WING, side, tail_group)
    vertical_fin(side, label)
    for index, (start, end, height, span) in enumerate([
            (-22, -19.5, .49, 1.78), (-18.7, -7.3, 2.19, 1.84),
            (-3.1, -.9, .48, 1.68), (7, 9.3, .36, 1.38), (16, 18.2, .36, 1.07)]):
        base = 11.98 - span**2 * .14
        fairing(f"{label}_DorsalMount_{index}", [
            (start + t*(end-start), side*span, base, w*min(.86, height), height*h)
            for t, w, h in [(0,.14,.05), (.06,.63,.56), (.16,.94,.89),
                             (.31,1,1), (.55,.97,.99), (.72,.81,.77),
                             (.94,.41,.26), (1,.08,.06)]], body_group, "WHITE")

engines_group = group("SixEngines")
# The cross section returns through the exhaust and intake to give both lips thickness.
NACELLE_PROFILE = [
    (-3.86, 1.41, "STEEL"), (-3.81, 1.57, "STEEL"), (-3.63, 1.69, "LIGHT_GREY"),
    (-3.31, 1.77, "WHITE"), (-2.70, 1.84, "WHITE"), (-1.05, 1.89, "WHITE"),
    (0.68, 1.83, "WHITE"), (1.31, 1.72, "DARK_GREY"), (1.39, 1.70, "WHITE"),
    (2.45, 1.47, "LIGHT_GREY"), (3.11, 1.28, "DARK_GREY"), (3.25, 1.20, "STEEL"),
    (3.22, 1.10, "DARK_GREY"), (2.42, 1.11, "DARK_GREY"),
    (0.65, 1.35, "DARK_GREY"), (-2.62, 1.25, "DARK_GREY"),
    (-3.26, 1.27, "STEEL"), (-3.67, 1.31, "STEEL"),
]


def engine(side, slot, span, z, label):
    parent = group(f"{label}_Engine_{slot}", engines_group)
    x = side * span
    leading, trailing, wing_z, _ = wing_station(span)
    y = leading - 1.82
    sectors = 32
    sections = []
    for distance, radius, _ in NACELLE_PROFILE:
        # Both sides of the cowl carry a two-colour tapered flash.
        t = max(0, min(1, (distance + 3.31) / 5.76))
        mid = 86 + 12*t
        half = [i*10 for i in range(7)] + [mid-2-6*t, mid, mid+2+12*math.sin(math.pi*t)]
        half += [125, 136, 146, 156, 165, 173, 180]
        angles = [math.radians(v) for v in half + [-v for v in half[-2:0:-1]]]
        sections.append([(x + radius * math.sin(a), y + distance, z + radius * math.cos(a))
                         for a in angles])

    def nacelle_material(section, sector):
        edge = min(sector, sectors-1-sector)
        if 3 <= section <= 8 and edge in (7, 8):
            return "YELLOW" if edge == 7 else "BLUE"
        if 3 <= section <= 8 and edge >= 10:
            return "LIGHT_GREY"
        return NACELLE_PROFILE[section][2]

    shell = section_mesh("Nacelle", sections, nacelle_material, parent, closed=True)
    fan = add_beveled_cylinder("FanShadow", (x, y - 2.15, z), 1.29, 0.14,
                              "DARK_SLATE", vertices=40, bevel_width=0,
                              rotation=(math.pi / 2, 0, 0), parent=parent)
    blade_sections = [(0.25, -0.12, 0.16, -2.42),
                      (0.73, 0.03, 0.22, -2.56),
                      (1.24, 0.29, 0.13, -2.71)]
    blade_verts = []
    blade_faces = []
    for blade in range(24):
        base_angle = TAU * blade / 24
        first = len(blade_verts)
        for radius, sweep, width, distance in blade_sections:
            for edge in (0, 1):
                angle = base_angle + sweep + edge * width
                blade_verts.append((x + radius * math.sin(angle), y + distance + edge * 0.18,
                                    z + radius * math.cos(angle)))
        blade_faces.extend([(first + 2 * row, first + 2 * row + 1,
                             first + 2 * row + 3, first + 2 * row + 2) for row in range(2)])
    blades = mesh_object("FanBlades", blade_verts, blade_faces, ["STEEL"] * len(blade_faces),
                         parent, smooth=True, recalc_normals=False)
    add_solidify(blades, 0.027)
    spinner = fairing("FanSpinner", [
        (y - 3.04, x, z, 0.035, 0.035),
        (y - 2.85, x, z, 0.14, 0.14),
        (y - 2.63, x, z, 0.26, 0.26),
        (y - 2.28, x, z, 0.36, 0.36),
        (y - 2.07, x, z, 0.37, 0.37),
    ], parent, "LIGHT_GREY")
    core = fairing("ExhaustCore", [
        (y + 0.8, x, z, 1.12, 1.12),
        (y + 2.15, x, z, 0.94, 0.94),
        (y + 3.25, x, z, 0.73, 0.73),
        (y + 3.72, x, z, 0.56, 0.56),
        (y + 4.15, x, z, 0.18, 0.18),
    ], parent, "DARK_GREY")
    if "--flight-variant" in sys.argv:
        join_objects([shell, fan, core],
                     f"{label}_Engine_{slot}_Nacelle", parent, True)
        rotor = join_objects([blades, spinner],
                             f"FanRotor_{label}_{slot}", parent, True)
        # Center rotor origin on the exact turbine shaft so local Z rotation in Godot spins cleanly.
        rotor_center = Vector((x, y - 2.55, z))
        for v in rotor.data.vertices:
            v.co -= rotor_center
        rotor.location = rotor_center
        print(f"ENGINE_EXHAUST {label}_{slot} godot_xyz=({x:.2f}, {z:.2f}, {-(y + 3.9):.2f})")
    else:
        join_objects([shell, fan, blades, spinner, core],
                     f"{label}_Engine_{slot}_NacelleAndFan", parent, True)

    # The top section is inside the wing. The foot follows the shoulder of the nacelle.
    upper_end = min(leading + 4.55, trailing - 0.35)
    sections = [[(x + side * (height * thickness - 0.12),
                  front + fraction * (back - front), height_z)
                 for fraction, height in AIRFOIL]
                for height_z, front, back, thickness in [
                    (z + 1.12, y - 1.40, y + 3.10, 0.73),
                    (z + 1.98, y - 1.22, y + 3.26, 0.76),
                    ((z + 1.98 + wing_z) * 0.5, leading - 0.24, upper_end - 0.46, 0.83),
                    (wing_z + 0.12, leading + 0.20, upper_end, 0.91),
                ]]
    section_mesh(f"{label}_Engine_{slot}_Pylon", sections,
                 lambda section, sector: "LIGHT_GREY" if section == 0 else "WHITE", parent)


for side, label in [(-1, "Port"), (1, "Starboard")]:
    for slot, (span, z) in enumerate([(11, 6.92), (19, 6.32), (27, 5.68)], start=1):
        engine(side, slot, span, z, label)

gear_group = group("LandingGear_Extended")
main_gear = group("MainGear_28Wheels", gear_group)
nose_gear = group("NoseGear_4Wheels", gear_group)
MAIN_TIRE_RADIUS = 0.82
NOSE_TIRE_RADIUS = 0.78
TIRE_DEFLECTION = 0.047
wheel_meshes = {}


def wheel(name, x, y, radius, parent):
    if radius in wheel_meshes:
        obj = bpy.data.objects.new(name, wheel_meshes[radius])
        model_collection.objects.link(obj)
        obj.parent = parent
    else:
        obj = build_wheel(name, radius, parent)
        wheel_meshes[radius] = obj.data
    obj.location = (x, y, 0)


def build_wheel(name, radius, parent):
    # A continuous hub, rim, sidewall and tread cross section. The loaded tread
    # has a flat contact patch at the apron plane, shared by both gear assemblies.
    profile = [
        (-0.355, 0.02, "DARK_GREY"), (-0.355, 0.22, "STEEL"),
        (-0.315, 0.27, "DARK_GREY"), (-0.30, 0.45, "STEEL"),
        (-0.315, 0.60, "STEEL"), (-0.28, 0.66, "BLACK"),
        (-0.30, 0.875, "BLACK"), (-0.16, 1.00, "BLACK"),
        (0.16, 1.00, "BLACK"), (0.30, 0.875, "BLACK"),
        (0.28, 0.66, "STEEL"), (0.315, 0.60, "STEEL"),
        (0.30, 0.45, "DARK_GREY"), (0.315, 0.27, "STEEL"),
        (0.355, 0.22, "DARK_GREY"), (0.355, 0.02, "DARK_GREY"),
    ]
    angles = [TAU * sector / 32 for sector in range(32)]
    height = radius - TIRE_DEFLECTION
    sections = [[(width * radius, size * radius * math.sin(angle),
                  max(0.0, height + size * radius * math.cos(angle)))
                 for angle in angles] for width, size, _ in profile]
    return section_mesh(name, sections, lambda section, sector: profile[section][-1], parent)


def gear_link(name, start, end, radius, key, parent):
    first, last = Vector(start), Vector(end)
    direction = last - first
    rotation = direction.to_track_quat("Z", "Y").to_euler()
    obj = add_beveled_cylinder(name, (first + last) * 0.5, radius, direction.length, key,
                               vertices=12, bevel_width=0.025, rotation=rotation, parent=parent)
    for polygon in obj.data.polygons:
        polygon.use_smooth = len(polygon.vertices) == 4


for side, label in [(-1, "Port"), (1, "Starboard")]:
    fairing(f"{label}_MainGearSponson", [
        (-4.7, side * 2.64, 3.92, 0.05, 0.09),
        (-3.5, side * 2.87, 3.66, 0.49, 0.43),
        (-1.8, side * 3.15, 3.53, 0.90, 0.84),
        (0.4, side * 3.33, 3.46, 1.02, 1.02),
        (8.8, side * 3.33, 3.46, 1.02, 1.02),
        (11.0, side * 3.19, 3.61, 0.81, 0.84),
        (12.6, side * 2.89, 3.82, 0.48, 0.50),
        (14.0, side * 2.69, 3.95, 0.05, 0.08),
    ], main_gear)
    for axle in range(7):
        y = -0.8 + axle * 1.70
        name = f"{label}_Main"
        axle_index = f"{axle + 1:02}"
        height = MAIN_TIRE_RADIUS - TIRE_DEFLECTION
        for pair, x in enumerate((2.73, 3.65), start=1):
            wheel(f"{name}Wheel_{axle_index}_{pair}", side * x, y, MAIN_TIRE_RADIUS, main_gear)
        gear_link(f"{label}_Axle_{axle_index}", (side * 2.51, y, height),
                  (side * 3.86, y, height), 0.16, "DARK_GREY", main_gear)
        gear_link(f"{name}Strut_{axle_index}", (side * 3.19, y, height),
                  (side * 2.80, y + 0.05, 5.48), 0.19, "STEEL", main_gear)
        gear_link(f"{name}Oleo_{axle_index}", (side * 3.06, y + 0.016, 2.25),
                  (side * 2.82, y + 0.047, 5.15), 0.29, "DARK_GREY", main_gear)
        gear_link(f"{name}Brace_{axle_index}", (side * 3.14, y, 1.44),
                  (side * 3.61, y + 0.53, 3.64), 0.095, "STEEL", main_gear)
    add_beveled_box(f"{label}_GearBayDoor", (side * 4.27, 4.29, 2.39),
                    (0.16, 12.05, 1.00), "LIGHT_GREY", bevel_width=0.075,
                    rotation=(0, side * math.radians(13), 0), parent=main_gear)

for strut, x in enumerate((-0.90, 0.90), start=1):
    height = NOSE_TIRE_RADIUS - TIRE_DEFLECTION
    for pair, wheel_x in enumerate((x - 0.36, x + 0.36), start=1):
        wheel(f"NoseWheel_{strut}_{pair}", wheel_x, -29.0, NOSE_TIRE_RADIUS, nose_gear)
    gear_link(f"NoseAxle_{strut}", (x - 0.57, -29.0, height),
              (x + 0.57, -29.0, height), 0.13, "DARK_GREY", nose_gear)
    gear_link(f"NoseStrut_{strut}", (x, -29.0, height), (x, -28.66, 4.64),
              0.15, "STEEL", nose_gear)
    gear_link(f"NoseOleo_{strut}", (x, -28.87, 2.22), (x, -28.66, 4.64),
              0.25, "DARK_GREY", nose_gear)
    gear_link(f"NoseDragBrace_{strut}", (x, -28.90, 1.82), (x, -26.90, 4.25),
              0.10, "STEEL", nose_gear)
    add_beveled_box(f"NoseDoor_{strut}", (x * 1.60, -29.0, 2.53),
                    (0.22, 3.12, 0.94), "LIGHT_GREY", bevel_width=0.09,
                    rotation=(0, math.radians(-12 if x < 0 else 12), 0), parent=nose_gear)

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
floor_bsdf.inputs["Base Color"].default_value = (0.23, 0.246, 0.26, 1)
floor_bsdf.inputs["Roughness"].default_value = 0.82
floor_mat.node_tree.links.new(floor_bsdf.outputs["BSDF"], floor_output.inputs["Surface"])
floor_mesh = bpy.data.meshes.new("PreviewGround")
floor_mesh.from_pydata([(-400, -400, -0.002), (400, -400, -0.002),
                        (400, 400, -0.002), (-400, 400, -0.002)], [], [(0, 1, 2, 3)])
floor = studio_object("PreviewGround", floor_mesh, (0, 0, 0))
floor_mesh.materials.append(floor_mat)

scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 10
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
sun_data.energy = 3.45
sun_data.angle = math.radians(8)
sun = studio_object("PreviewSun", sun_data, (-60, -70, 100))
sun.rotation_euler = Vector((60, 70, -100)).to_track_quat("-Z", "Y").to_euler()
fill_data = bpy.data.lights.new("PreviewFill", "AREA")
fill_data.energy = 135000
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


set_view((105, -144, 68), 97, (0, -3, 7))
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.region_3d.view_distance = 110
            area.spaces.active.region_3d.view_location = Vector((0, 0, 7))
            area.spaces.active.clip_end = 2000
            area.spaces.active.shading.type = "MATERIAL"
def _merge_aircraft_meshes():
    ramp_hinge = bpy.data.objects.get("RearCargoRampHinge")

    def is_under_ramp(obj):
        p = obj.parent
        while p is not None:
            if p == ramp_hinge:
                return True
            p = p.parent
        return False

    flight_variant = "--flight-variant" in sys.argv
    gear_root = bpy.data.objects.get("LandingGear_Extended")

    def is_under_gear(obj):
        p = obj.parent
        while p is not None:
            if p == gear_root:
                return True
            p = p.parent
        return False

    if flight_variant and gear_root is not None:
        for obj in list(model_collection.objects):
            if obj.type == "MESH" and is_under_gear(obj) and "Sponson" not in obj.name:
                bpy.data.objects.remove(obj, do_unlink=True)

    # Bake all modifiers and convert any non-mesh geometry in model_collection
    for obj in list(model_collection.objects):
        if obj.type in ("MESH", "CURVE", "FONT", "SURFACE"):
            bpy.ops.object.select_all(action="DESELECT")
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            if obj.type != "MESH" or len(obj.modifiers) > 0:
                bpy.ops.object.convert(target="MESH")

    bpy.context.view_layer.update()

    fan_rotors = [o for o in model_collection.objects if o.type == "MESH" and o.name.startswith("FanRotor_")]
    fan_set = set(fan_rotors)
    ramp_meshes = [o for o in model_collection.objects if o.type == "MESH" and is_under_ramp(o)]
    airframe_meshes = [o for o in model_collection.objects if o.type == "MESH" and not is_under_ramp(o) and o not in fan_set]

    def _join_into(meshes, name, parent):
        if not meshes:
            return None
        bpy.ops.object.select_all(action="DESELECT")
        for m in meshes:
            m.select_set(True)
        bpy.context.view_layer.objects.active = meshes[0]
        if len(meshes) > 1:
            bpy.ops.object.join()
        joined = bpy.context.view_layer.objects.active
        joined.name = name
        pose = joined.matrix_world.copy()
        joined.parent = parent
        joined.matrix_world = pose
        return joined

    _join_into(ramp_meshes, "RampMesh", ramp_hinge)
    _join_into(airframe_meshes, "AirframeMesh", root)
    for rotor in fan_rotors:
        pose = rotor.matrix_world.copy()
        rotor.parent = root
        rotor.matrix_world = pose

    # Only the hinge is animated by the Godot scene.
    keep = {root, ramp_hinge}
    for obj in list(model_collection.objects):
        if obj.type == "EMPTY" and obj not in keep:
            bpy.data.objects.remove(obj, do_unlink=True)


if "--flight-variant" in sys.argv:
    EXPORT = EXPORT.with_name("an225_mriya_flight.glb")
else:
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE))
_merge_aircraft_meshes()

EXPORT.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action="DESELECT")
for obj in model_collection.objects:
    obj.select_set(True)
bpy.context.view_layer.objects.active = root
staged = SCRIPT_DIR / EXPORT.name
bpy.ops.export_scene.gltf(filepath=str(staged), export_format="GLB",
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

with open(staged, "rb") as handle:
    glb = handle.read()
chunk_length = struct.unpack_from("<I", glb, 12)[0]
document = json.loads(glb[20:20 + chunk_length])
nodes = document["nodes"]
by_name = {node["name"]: i for i, node in enumerate(nodes)}
assert by_name["RearCargoRampHinge"] in nodes[by_name["AN225_Mriya"]]["children"]
assert by_name["RampMesh"] in nodes[by_name["RearCargoRampHinge"]]["children"]
assert by_name["AirframeMesh"] in nodes[by_name["AN225_Mriya"]]["children"]
staged.replace(EXPORT)
print("GLB_MATERIALS:", [material.get("name") for material in document.get("materials", [])])
print("GLB_NODES:")
for node_index, node in enumerate(document.get("nodes", [])):
    name = node.get("name", "")
    if "AN225" in name or "Ramp" in name or "Cargo" in name or name in (
            "Fuselage", "Wings", "TwinTail", "SixEngines", "LandingGear_Extended"):
        print(f"  [{node_index}] {name} children={node.get('children', [])}")

if "--render-previews" in sys.argv:
    PREVIEW.mkdir(parents=True, exist_ok=True)
    for name, location, scale, target in [
        ("hero", (105, -144, 68), 97, (0, -3, 7)),
        ("side", (145, 0, 10), 94, (0, 0, 9)),
        ("front", (0, -155, 9), 94, (0, 0, 7)),
        ("nose", (34, -62, 16), 26, (0, -32, 7)),
        ("closed", (36, 78, 10), 43, (0, 30, 9)),
        ("three_quarter", (152, -115, 60), 89, (0, 1, 7)),
        ("rear", (4, 62, 9), 20, (0, 30, 5)),
    ]:
        hinge = bpy.data.objects["RearCargoRampHinge"]
        hinge.rotation_euler.x = RAMP_OPEN if name == "rear" else RAMP_CLOSED
        set_view(location, scale, target)
        scene.render.filepath = str(PREVIEW / f"mriya_{name}.png")
        bpy.ops.render.render(write_still=True)
    hinge.rotation_euler.x = RAMP_CLOSED
    print(f"PREVIEWS: {PREVIEW}")

print(f"AN225_COMPLETE: {triangle_count} triangles, {EXPORT.stat().st_size} GLB bytes")
print(f"SOURCE: {SOURCE}")
print(f"EXPORT: {EXPORT}")
