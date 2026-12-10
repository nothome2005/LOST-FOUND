"""Generate ceramic airport coffee mug in Blender."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, cylinder, material, mesh, tube


def _hollow_mug_body(name, mat, parent, sides=24):
    """Build a hollow ceramic mug body by revolving a closed wall profile."""
    # Profile (radius, z) from outer bottom center up the wall, over the rim, and down the inner cavity.
    profile = [
        (0.038, 0.000),
        (0.040, 0.003),
        (0.042, 0.093),
        (0.0418, 0.0955),
        (0.0402, 0.0968),
        (0.0382, 0.0968),
        (0.0368, 0.0955),
        (0.0365, 0.093),
        (0.0348, 0.013),
        (0.0325, 0.010),
    ]
    vertices = [(0.0, 0.0, 0.0)]  # index 0: outer bottom center
    for radius, z in profile:
        for i in range(sides):
            angle = i * math.tau / sides
            vertices.append((radius * math.cos(angle), radius * math.sin(angle), z))
    inner_center_idx = len(vertices)
    vertices.append((0.0, 0.0, 0.010))  # inner bottom center

    faces = []
    # Outer bottom cap fan
    for i in range(sides):
        j = (i + 1) % sides
        faces.append((0, 1 + j, 1 + i))

    # Ring quads along the profile
    ring_count = len(profile)
    for r in range(ring_count - 1):
        base = 1 + r * sides
        nxt = base + sides
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((base + i, base + j, nxt + j, nxt + i))

    # Inner bottom cap fan
    last_ring = 1 + (ring_count - 1) * sides
    for i in range(sides):
        j = (i + 1) % sides
        faces.append((inner_center_idx, last_ring + i, last_ring + j))

    obj = mesh(name, vertices, faces, mat, (0, 0, 0), parent)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def _outer_stripe_band(name, z_bottom, z_top, radius, mat, parent, sides=24):
    """Build an open-ended outer decorative band that does not block the hollow interior."""
    vertices = []
    for z in (z_bottom, z_top):
        for i in range(sides):
            angle = i * math.tau / sides
            vertices.append((radius * math.cos(angle), radius * math.sin(angle), z))
    faces = []
    for i in range(sides):
        j = (i + 1) % sides
        faces.append((i, j, j + sides, i + sides))
    obj = mesh(name, vertices, faces, mat, (0, 0, 0), parent)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def build_coffee_mug(root):
    ceramic = material("MugCeramic", "EAE0CA", 0.35)
    stripe = material("MugStripe", "D89D36", 0.45)
    coffee = material("CoffeeLiquid", "2B1B12", 0.10)

    _hollow_mug_body("MugBody", ceramic, root, sides=24)
    _outer_stripe_band("MugStripe", 0.066, 0.078, 0.0421, stripe, root, sides=24)
    # Recessed coffee level well below the rim so the hollow interior wall is clearly visible
    cylinder("CoffeeTop", (0, 0, 0.052), 0.0355, 0.004, coffee, root, sides=20)
    handle = tube("MugHandle", [
        (0.039, 0.0, 0.076),
        (0.054, 0.0, 0.075),
        (0.065, 0.0, 0.066),
        (0.068, 0.0, 0.049),
        (0.065, 0.0, 0.032),
        (0.054, 0.0, 0.023),
        (0.039, 0.0, 0.022),
    ], 0.0055, ceramic, root, sides=10)
    for poly in handle.data.polygons:
        poly.use_smooth = True


build_asset(source, build_coffee_mug)
