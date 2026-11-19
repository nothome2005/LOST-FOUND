"""Generate stylized window light shafts for the hangar interior."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

import bpy
from mathutils import Vector

from modeling import build_asset, material

# Must match the Sun DirectionalLight3D in res://scenes/world/hangar.tscn
# (Godot axes: +Y up, +X towards the window wall, sun travels down-left-front).
SUN_DIR = Vector((-0.77407, -0.22829, 0.59051)).normalized()

WINDOW_PLANE_X = 3.85
MODULE_CENTERS_Z = (-4.0, 0.0)
COLUMN_CENTERS = tuple(-1.943 + 0.4858 * (index + 0.5) for index in range(8))
ROW_CENTERS_Y = (2.624, 3.596)
PANE_WIDTH = 0.42
PANE_HEIGHT = 0.8

# Interior bounds the shafts must stop at so they never poke through walls.
FLOOR_Y = 0.0
LEFT_WALL_X = -3.93
FRONT_WALL_Z = 5.83


def _beam_length(start):
    """Shortest travel to the room floor, left wall or front wall."""
    distances = [(start.y - FLOOR_Y) / -SUN_DIR.y]
    if SUN_DIR.x < 0.0:
        distances.append((LEFT_WALL_X - start.x) / SUN_DIR.x)
    if SUN_DIR.z > 0.0:
        distances.append((FRONT_WALL_Z - start.z) / SUN_DIR.z)
    return max(min(distances) - 0.08, 1.5)


def _godot_to_blender(point):
    return (point.x, -point.z, point.y)


def _beam_quad(center, width_axis, height_axis, length):
    near = []
    far = []
    for along_width, along_height in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        corner = (center + width_axis * (PANE_WIDTH / 2 * along_width)
                  + height_axis * (PANE_HEIGHT / 2 * along_height))
        near.append(corner)
        far.append(corner + SUN_DIR * length)
    vertices = near + far
    uvs = [(0, 0), (1, 0), (1, 0), (0, 0), (0, 1), (1, 1), (1, 1), (0, 1)]
    faces = [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4),
             (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return vertices, uvs, faces


def build_sunshaft(root):
    width_axis = Vector((-SUN_DIR.z, 0.0, SUN_DIR.x)).normalized()
    height_axis = width_axis.cross(SUN_DIR).normalized()
    vertices, uvs, faces = [], [], []
    for module_z in MODULE_CENTERS_Z:
        for row_y in ROW_CENTERS_Y:
            for column_x in COLUMN_CENTERS:
                center = Vector((WINDOW_PLANE_X, row_y, module_z - column_x))
                length = _beam_length(center)
                beam_vertices, beam_uvs, beam_faces = _beam_quad(
                    center, width_axis, height_axis, length)
                offset = len(vertices)
                vertices.extend(_godot_to_blender(vertex) for vertex in beam_vertices)
                uvs.extend(beam_uvs)
                faces.extend(tuple(offset + index for index in face) for face in beam_faces)

    shaft_material = material("Sunshaft", "FFD9A0", 1.0)
    data = bpy.data.meshes.new("SunshaftMesh")
    data.from_pydata(vertices, [], faces)
    data.update()
    uv_layer = data.uv_layers.new(name="UVMap")
    for polygon in data.polygons:
        for loop_index in polygon.loop_indices:
            uv_layer.data[loop_index].uv = uvs[data.loops[loop_index].vertex_index]
    data.materials.append(shaft_material)
    obj = bpy.data.objects.new("SunshaftMesh", data)
    bpy.context.collection.objects.link(obj)
    obj.parent = root
    obj["preserve_uvs"] = True


build_asset(source, build_sunshaft)
