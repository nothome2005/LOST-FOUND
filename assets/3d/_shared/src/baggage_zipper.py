"""Build the two zipper rows and export the matching Godot slider route."""

from bisect import bisect_right
from itertools import accumulate
from pathlib import Path

import bpy
from mathutils import Vector

from modeling import empty, mesh, outline, tube


UP = Vector((0, 0, 1))


def _save_curve(kind, route, origin):
    project = Path(__file__).resolve().parents[4]
    resource = project / "resources" / "baggage" / f"{kind}_zipper.tres"
    # The mesh and the slider use the same polyline, converted from Z-up to Y-up.
    points = []
    for point in route:
        x, y, z = point - origin
        points.append(f"0, 0, 0, 0, 0, 0, {round(x, 6) + 0:g}, {round(z, 6) + 0:g}, {round(-y, 6) + 0:g}")
    point_data = ", ".join(points)
    tilts = ", ".join("0" for _ in route)
    # Keep the Godot-assigned resource UID when regenerating an existing path.
    header = '[gd_resource type="Curve3D" format=3]'
    if resource.exists():
        header = resource.read_text(encoding="utf-8").splitlines()[0]
    resource.write_text(
        f'{header}\n\n[resource]\n'
        'bake_interval = 0.002\n_data = {\n'
        f'"points": PackedVector3Array({point_data}),\n'
        f'"tilts": PackedFloat32Array({tilts})\n'
        f'}}\npoint_count = {len(route)}\n',
        encoding="utf-8",
    )


def _sample(route, distances, distance):
    index = min(len(route) - 2, max(0, bisect_right(distances, distance) - 1))
    span = distances[index + 1] - distances[index]
    return route[index].lerp(route[index + 1], (distance - distances[index]) / span)


def _frame(route, distances, distance, kind, side):
    start = _sample(route, distances, max(0, distance - .005))
    end = _sample(route, distances, min(distances[-1], distance + .005))
    tangent = (end - start).normalized()
    across = UP.cross(tangent)
    if kind == "travel_duffel":
        return tangent, across * side, UP
    outward = -across if kind == "duck_bag" else across
    return tangent, UP * side, outward


def _extrusion_faces(first, ring_size, ring_count):
    """Build sides between polygon rings and cap the two ends."""
    faces = [tuple(first + i for i in reversed(range(ring_size)))]
    for ring in range(ring_count - 1):
        start = first + ring * ring_size
        for i in range(ring_size):
            j = (i + 1) % ring_size
            faces.append((start + i, start + j, start + ring_size + j, start + ring_size + i))
    last = first + (ring_count - 1) * ring_size
    faces.append(tuple(last + i for i in range(ring_size)))
    return faces


def _row(kind, name, parent, side, route, distances, trim, metal):
    length = distances[-1]
    tooth_count = round(length / .0075)
    pitch = length / tooth_count
    vertices, faces, coordinates = [], [], []

    # The inner lip follows the teeth. The far edge stays sewn to its shell or flap.
    anchor = .027 if kind == "travel_duffel" else .017
    tape_profile = ((.0032, -.0010, 1), (anchor, -.0105, 0), (anchor, -.0085, 0),
                    (.012, -.0018, .26), (.0076, .0028, .8), (.0032, .0023, 1))
    # Keep the path's corners and sample independently of the number of teeth.
    # Two segments span the shader's 4% separation zone behind the slider.
    tape_segments = 50
    samples = sorted(set(distances + [length * i / tape_segments
                                     for i in range(1, tape_segments)]))
    for distance in samples:
        center = _sample(route, distances, distance)
        tangent, edge, facing = _frame(route, distances, distance, kind, side)
        profile = tape_profile if edge.cross(facing).dot(tangent) > 0 else tape_profile[::-1]
        for width, depth, weight in profile:
            vertices.append(center + edge * width + facing * depth)
            coordinates.append((distance / length, weight * .5))
    faces.extend(_extrusion_faces(0, len(tape_profile), len(samples)))
    tape_faces = len(faces)

    # Stagger the two rows by half a pitch. Taper each tooth from its wider base to its top.
    tooth_profile = ((-.21, -.0026), (.21, -.0026), (.30, .0074), (-.30, .0074))
    tooth_rings = ((.0007, 1), (.0062, .87))
    for index in range(tooth_count):
        distance = pitch * (index + (.25 if side > 0 else .75))
        center = _sample(route, distances, distance)
        tangent, edge, facing = _frame(route, distances, distance, kind, side)
        profile = tooth_profile if tangent.cross(edge).dot(facing) > 0 else tooth_profile[::-1]
        first = len(vertices)
        for depth, scale in tooth_rings:
            for along, across in profile:
                vertices.append(center + tangent * (along * pitch * scale)
                                + edge * (.002 + (across - .002) * scale) + facing * depth)
                coordinates.append((distance / length, .75))
        faces.extend(_extrusion_faces(first, len(profile), len(tooth_rings)))

    local = parent.matrix_world.inverted()
    row = mesh(name, [local @ vertex for vertex in vertices], faces, trim, (0, 0, 0), parent)
    row.data.materials.append(metal)
    # All vertices of a tooth share one distance so it moves as a rigid piece.
    uv = row.data.uv_layers.new(name="Zipper")
    for polygon in row.data.polygons:
        polygon.material_index = int(polygon.index >= tape_faces)
        for loop in polygon.loop_indices:
            distance, profile = coordinates[row.data.loops[loop].vertex_index]
            uv.data[loop].uv = (distance, 1.0 - profile)  # glTF reverses V on export.
    row["preserve_uvs"] = True


def build_zipper(kind, root, lid, front, w, d, seam, h, r, trim, metal):
    """Place the zipper on the free edges of its moving parts in the closed pose."""
    if kind == "travel_duffel":
        # Both flaps meet on the top centerline. Stop before the rounded ends.
        reach = w / 2 - r * .58
        route = [Vector((x, 0, seam + h + .003)) for x in (reach, -reach)]
        mount_parent, lower_part = lid, front
    else:
        # Derive the path from the same corner facets as the shell.
        gap = .0065
        rim = [Vector((x, y, seam + .0015))
               for x, y in outline(w + 2 * gap, d + 2 * gap, r + gap)]
        shell_rim = [(x, y, seam + .0015) for x, y in outline(w, d, r)]
        if kind == "duck_bag":
            route = rim[-1:] + rim[:9]
            hinge_binding = shell_rim[8:]
        else:
            route = rim[:6][::-1] + rim[10:][::-1]
            hinge_binding = shell_rim[5:11]
        tube("HingeBinding", hinge_binding, .0045, trim, root)
        mount_parent, lower_part = root, root

    bpy.context.view_layer.update()
    origin = route[0]
    empty("LockMount", mount_parent.matrix_world.inverted() @ origin, mount_parent)
    _save_curve(kind, route, origin)
    distances = [0.0, *accumulate((end - start).length for start, end in zip(route, route[1:]))]
    _row(kind, "ZipperUpperRow", lid, 1, route, distances, trim, metal)
    _row(kind, "ZipperLowerRow", lower_part, -1, route, distances, trim, metal)
