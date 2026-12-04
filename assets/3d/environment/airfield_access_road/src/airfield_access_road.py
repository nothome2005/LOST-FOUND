"""Build the access road curves, shoulders and markings around Terminal 04."""
from pathlib import Path
from math import hypot
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, material, mesh


def bezier(points, steps):
    for index in range(steps + 1):
        t = index / steps
        remaining = 1 - t
        weights = (remaining ** 3, 3 * remaining ** 2 * t, 3 * remaining * t ** 2, t ** 3)
        yield tuple(sum(weight * point[axis] for weight, point in zip(weights, points))
                    for axis in (0, 1))


def ribbon(name, points, width, lift, mat, root, offset=0):
    vertices = []
    for i, point in enumerate(points):
        previous = points[max(i - 1, 0)]
        following = points[min(i + 1, len(points) - 1)]
        dx, dz = following[0] - previous[0], following[1] - previous[1]
        length = hypot(dx, dz)
        nx, nz = -dz / length, dx / length
        for side in (-1, 1):
            distance = offset + side * width / 2
            vertices.append((point[0] + nx * distance, -(point[1] + nz * distance), lift))
    faces = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(len(points) - 1)]
    return mesh(name, vertices, faces, mat, (0, 0, 0), root)


def build_access_road(root):
    asphalt = material("Cool patched tarmac", "4A4B48", 0.94)
    shoulder = material("Compacted aggregate", "877B62", 0.96)
    paint = material("Weathered edge paint", "D3CCAF", 0.80)
    patch = material("Repaired tarmac", "50514D", 0.94)

    routes = (
        ("North bend", list(bezier(((22.75, -7.45), (22.75, -20), (25, -27), (37.3, -32.3)), 24))),
        ("South bend", list(bezier(((22.75, 30.45), (22.75, 39), (25.1, 45), (37.3, 48.1)), 24))),
    )
    for label, route in routes:
        ribbon(label + " shoulder", route, 9.1, -0.017, shoulder, root)
        ribbon(label + " asphalt", route, 7.48, 0.012, asphalt, root)
        for side in (-1, 1):
            ribbon(label + " edge " + str(side), route[:-4], 0.12, 0.023, paint, root, 3.40 * side)
        for start in range(1, len(route) - 6, 5):
            ribbon(label + " centre dash " + str(start), route[start:start + 3], 0.15, 0.024, paint, root)

    spine = [(37.0, -36.2), (37.0, -33.0), (37.0, 49.0), (37.0, 56.6)]
    ribbon("Perimeter service road", spine, 7.86, 0.014, asphalt, root)
    ribbon("Apron side edge", spine, 0.13, 0.023, paint, root, -3.51)
    for start, end in ((-36, -32.5), (-26, 4.8), (16, 42.5), (49, 56.4)):
        ribbon("Outer edge " + str(start), [(37, start), (37, end)], 0.13, 0.023, paint, root, 3.51)
    for index, center_z in enumerate((-27.4, -6.25, 23.1, 47.7)):
        ribbon("Resurfaced strip " + str(index), [(35.0, center_z - 1.07), (35.3, center_z + 1.15)],
               1.27, 0.017, patch, root)


build_asset(source, build_access_road)
