"""Build the shaft receiver and its approach conveyors, at the archive lift origin."""

import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector
from mathutils.geometry import convex_hull_2d

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "_source"))

from equipment_models import box, drum, finish, label, materials, pivot


def floor_plan(points):
    return [Vector((x, -z)) for x, z in points]


def left_normal(delta):
    return Vector((-delta.y, delta.x)).normalized()


def sheet(name, vertices, faces, material):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    uv_map = mesh.uv_layers.new(name="UVMap")
    for polygon in mesh.polygons:
        projection = max(range(3), key=lambda axis: abs(polygon.normal[axis]))
        axes = [axis for axis in range(3) if axis != projection]
        for loop_index in polygon.loop_indices:
            point = vertices[mesh.loops[loop_index].vertex_index]
            uv_map.data[loop_index].uv = (point[axes[0]], point[axes[1]])
    part = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(part)
    finish(part, name, material, .004)


def swept_strip(name, points, inner, outer, bottom, top, material):
    """Close all rails and tray corners with mitered seams."""
    vertices = []
    for index, point in enumerate(points):
        before = left_normal(point - points[index - 1]) if index else left_normal(points[1] - point)
        after = left_normal(points[index + 1] - point) if index < len(points) - 1 else before
        bisector = (before + after).normalized()
        miter = bisector / bisector.dot(after)
        for offset, height in ((inner, bottom), (outer, bottom), (outer, top), (inner, top)):
            position = point + miter * offset
            vertices.append((*position, height))
    faces = [(0, 3, 2, 1)]
    for start in range(0, len(vertices) - 4, 4):
        for side in range(4):
            next_side = (side + 1) % 4
            faces.append((start + side, start + next_side, start + next_side + 4, start + side + 4))
    faces.append(tuple(range(len(vertices) - 4, len(vertices))))
    sheet(name, vertices, faces, material)


def rollers(start, end, trim, height=.77, width=.86, support=False):
    direction = (end - start).normalized()
    angle = math.atan2(direction.y, direction.x)
    length = (end - start).length
    count = max(1, math.floor((length - trim * 2) / .112))
    for index in range(count):
        along = trim + (index + .5) / count * (length - 2 * trim)
        center = start + direction * along
        roller = drum("Transfer roller", (*center, height - .042),
                      .038, width - .076, "steel", "Y", 18)
        roller.rotation_euler.z = angle
    if support:
        midpoint = (start + end) * .5
        for side in (-1, 1):
            foot = midpoint + left_normal(direction) * width * .46 * side
            box("Pedestal post", (*foot, height * .42), (.10, .11, height * .84), "enamel", .01)
            box("Bolted floor foot", (*foot, .019), (.21, .19, .038), "steel", .008)


def merge_plate(main, workshop):
    corners = []
    for point, run in ((main[1], main[1] - main[0]), (workshop[-2], workshop[-2] - workshop[-3]),
                       (main[2], main[3] - main[2])):
        offset = left_normal(run) * .405
        corners.extend((point + offset, point - offset))
    outline = [corners[index] for index in convex_hull_2d(corners)]
    count = len(outline)
    vertices = [(*point, z) for z in (.731, .765) for point in outline]
    faces = [tuple(reversed(range(count))), tuple(range(count, 2 * count))]
    for index in range(count):
        next_index = (index + 1) % count
        faces.append((index, next_index, next_index + count, index + count))
    sheet("Merge transfer plate", vertices, faces, "steel")


def transfer_assembly():
    main = floor_plan(((-2.42, -2.57), (-2.42, -2.20), (-2.01, -1.89), (-.30, -1.45), (0, -1.15), (0, .38)))
    workshop = floor_plan(((-5.09, -3.52), (-4.20, -3.52), (-3.68, -2.86), (-2.85, -2.50), (-2.01, -1.89)))
    swept_strip("Line support tray", main, -.43, .43, .633, .702, "enamel")
    swept_strip("Workshop support tray", workshop, -.428, .428, .612, .689, "enamel")
    for path, merge_segment in ((main, 1), (workshop, 3)):
        for index, (start, end) in enumerate(zip(path, path[1:])):
            if index != merge_segment:
                rollers(start, end, .13 if index else .03, support=(end - start).length > .67)

    for path, side in ((main, -1), (workshop[:-1], -1), (workshop[:-1] + main[2:], 1)):
        inner, outer = sorted((side * .411, side * .469))
        swept_strip("Folded safety rail", path, inner, outer, .657, .829, "enamel")
        swept_strip("Painted rail cap", path, inner, outer, .829, .847, "ochre")
    merge_plate(main, workshop)


def create_receiver():
    for x in (-.69, .69):
        box("Shaft sill", (x, .18, .084), (.32, 2.24, .168), "steel", .026)
        box("Enclosed side panel", (x, .06, .91), (.18, 2.06, 1.67), "enamel", .035)
        box("Lift access seam", (x * 1.14, -.12, .92), (.025, 1.14, .99), "ochre", .014)
        box("Quarter-turn panel latch", (x * 1.16, .16, .93), (.038, .18, .034), "steel", .009)
        box("Face upright", (x, .99, .94), (.17, .10, 1.70), "ochre", .021)
        for z in (.55, .65, .75, .85, .95):
            box("Stamped louver", (x * 1.16, -.45, z), (.030, .26, .024), "rubber", .004)

    box("Covered shaft back", (0, -.97, .94), (1.43, .13, 1.7), "enamel", .021)
    box("Sloped service bonnet", (0, .04, 1.75), (1.53, 2.13, .16), "enamel", .043)
    box("Input header", (0, .995, 1.55), (1.40, .14, .31), "ochre", .027)
    box("Rubber blackout baffle", (0, -.78, 1.05), (1.22, .031, 1.18), "rubber", .016)
    box("Bay number plate", (0, 1.072, 1.57), (.70, .021, .122), "enamel", .009)
    stencil = label("ARCHIVE  /  A01", (0, 1.086, 1.547), .082, True)
    stencil.rotation_euler.z = math.pi
    drum("Feed status bezel", (-.49, 1.081, 1.57), .048, .031, "steel", "Y", 22)
    drum("Feed status lamp", (-.49, 1.104, 1.57), .034, .024, "green", "Y", 20)

    transfer_assembly()

    drive = drum("Shaft feed drum", (0, 1.06, .721), .051, 1.10, "rubber", "X", 28)
    stripe = box("Drum grip", (0, 1.06, .771), (1.02, .016, .013), "steel", .003)
    pivot("DriveRoller", (0, 1.06, .721), [drive, stripe])

    # Inner rollers end over a dark, guarded drop into the shaft.
    for x in (-.52, .52):
        box("Drop throat liner", (x, -.58, .31), (.06, .46, .72), "steel", .009)
    box("Discharge shadow panel", (0, -.58, -.04), (1.10, .53, .10), "rubber", .012)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials()
    create_receiver()
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.preferences.filepaths.save_version = 0
    for image in bpy.data.images:
        if image.filepath:
            image.filepath = bpy.path.relpath(image.filepath, start=str(HERE))
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "archive_receiver.blend"))
    bpy.ops.export_scene.gltf(filepath=str(HERE.parent / "archive_receiver.glb"), export_format="GLB",
                              export_apply=True, export_yup=True, export_image_format="NONE")
