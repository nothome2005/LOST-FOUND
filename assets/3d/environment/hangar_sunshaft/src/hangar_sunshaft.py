"""Build a closed light shaft behind each window pane, shared by sun and moon."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

import bpy
from mathutils import Vector

from modeling import build_asset, material

# Directional lights' local -Z in Godot. Keep the pane bounds and slope in
# sync with sunshaft.gdshader, which intersects these volumes in mesh space.
LIGHT_SLOPE = Vector((-1.0, -0.555130, -0.288417))
WINDOW_PLANE_X = 3.84
MODULE_CENTERS_Z = (-4.0, 0.0)
COLUMN_CENTERS = tuple(-1.943 + 0.4858 * (index + 0.5) for index in range(8))
ROW_CENTERS_Y = (2.624, 3.596)
PANE_HALF_WIDTH = 0.214
PANE_HALF_HEIGHT = 0.443

# Interior bounds the shafts must stop at so they never poke through walls.
FLOOR_Y = 0.17
REAR_WALL_Z = -5.94
FACES = ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4),
         (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7))


def _godot_to_blender(point):
    return (point.x, -point.z, point.y)


def build_sunshaft(root):
    vertices, faces, pane_data = [], [], []
    for module_z in MODULE_CENTERS_Z:
        for row_y in ROW_CENTERS_Y:
            for column_z in COLUMN_CENTERS:
                pane_z = module_z + column_z
                floor_run = (row_y - PANE_HALF_HEIGHT - FLOOR_Y) / -LIGHT_SLOPE.y
                wall_run = (pane_z - PANE_HALF_WIDTH - REAR_WALL_Z) / -LIGHT_SLOPE.z
                run = min(floor_run, wall_run)
                corners = [Vector((WINDOW_PLANE_X, row_y + dy, pane_z + dz))
                           for dy, dz in ((-PANE_HALF_HEIGHT, -PANE_HALF_WIDTH),
                                          (-PANE_HALF_HEIGHT, PANE_HALF_WIDTH),
                                          (PANE_HALF_HEIGHT, PANE_HALF_WIDTH),
                                          (PANE_HALF_HEIGHT, -PANE_HALF_WIDTH))]
                offset = len(vertices)
                vertices.extend(_godot_to_blender(corner) for corner in corners)
                vertices.extend(_godot_to_blender(corner + LIGHT_SLOPE * run) for corner in corners)
                faces.extend(tuple(offset + index for index in face) for face in FACES)
                pane_data.extend([(row_y, pane_z, run)] * 8)

    shaft_material = material("Sunshaft", "FFD9A0", 1.0)
    data = bpy.data.meshes.new("SunshaftMesh")
    data.from_pydata(vertices, [], faces)
    data.update()
    pane_center = data.uv_layers.new(name="PaneCenter")
    pane_depth = data.uv_layers.new(name="PaneDepth")
    for loop in data.loops:
        pane_y, pane_z, run = pane_data[loop.vertex_index]
        # glTF flips V. Store the two pane coordinates and its run as vertex data.
        pane_center.data[loop.index].uv = (pane_y, 1.0 - pane_z)
        pane_depth.data[loop.index].uv = (run, 0.0)
    data.materials.append(shaft_material)
    obj = bpy.data.objects.new("SunshaftMesh", data)
    bpy.context.collection.objects.link(obj)
    obj.parent = root
    obj["preserve_uvs"] = True


build_asset(source, build_sunshaft)
