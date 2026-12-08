"""Build crossed low-poly moon shafts for the two window banks in the hangar."""

from pathlib import Path
import sys

import bpy
from mathutils import Vector

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, material


# Godot coordinates. Moonlight's local -Z in cyanotype_airfield_lighting.tscn.
LIGHT_TRAVEL = Vector((-0.84777635, -0.4706259, -0.24451289)).normalized()
WINDOW_X = 3.86
WINDOW_BANKS_Z = (-4.0, 0.0)
PANE_CENTERS_Z = tuple(-1.943 + 0.4858 * (column + 0.5) for column in range(8))
PANE_CENTERS_Y = (2.624, 3.596)
PANE_HALF_HEIGHT = 0.44
PANE_HALF_WIDTH = 0.205
FLOOR_Y = 0.17
REAR_WALL_Z = -5.94


def end_of_shaft(start):
    floor_distance = (FLOOR_Y - start.y) / LIGHT_TRAVEL.y
    wall_distance = (REAR_WALL_Z - start.z) / LIGHT_TRAVEL.z
    return start + LIGHT_TRAVEL * min(floor_distance, wall_distance)


def to_blender(point):
    return point.x, -point.z, point.y


def build_moonshafts(root):
    vertices, faces = [], []
    for bank_z in WINDOW_BANKS_Z:
        for pane_y in PANE_CENTERS_Y:
            for pane_z in PANE_CENTERS_Z:
                center = Vector((WINDOW_X, pane_y, bank_z + pane_z))
                # Two diagonal sheets show the pane's shaft from either side.
                for handedness in (-1.0, 1.0):
                    offset = Vector((0.0, PANE_HALF_HEIGHT, handedness * PANE_HALF_WIDTH))
                    near_left = center - offset
                    near_right = center + offset
                    corners = (near_left, near_right, end_of_shaft(near_right), end_of_shaft(near_left))
                    start = len(vertices)
                    vertices.extend(to_blender(corner) for corner in corners)
                    faces.append((start, start + 1, start + 2, start + 3))

    data = bpy.data.meshes.new("MoonshaftMesh")
    data.from_pydata(vertices, [], faces)
    data.update()
    uv_layer = data.uv_layers.new(name="UVMap")
    # glTF flips Blender's V coordinate so Godot sees V=0 at the window.
    ribbon_uvs = ((0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0))
    for polygon in data.polygons:
        for loop_index, uv in zip(polygon.loop_indices, ribbon_uvs):
            uv_layer.data[loop_index].uv = uv
    data.materials.append(material("Moonshaft", "95BEFF", 1.0))
    obj = bpy.data.objects.new("MoonshaftMesh", data)
    bpy.context.collection.objects.link(obj)
    obj.parent = root
    obj["preserve_uvs"] = True


build_asset(source, build_moonshafts)
