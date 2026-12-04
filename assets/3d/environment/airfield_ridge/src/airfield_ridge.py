"""Build a long layered ridgeline for the airfield horizon."""
from pathlib import Path
from math import cos, exp, pi, sin
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, material, mesh


def linear(channel):
    return ((channel + 0.055) / 1.055) ** 2.4


def build_ridge(root):
    grass = material("Ridge meadow", "858657", 0.94)
    nodes = grass.node_tree.nodes
    colors = nodes.new("ShaderNodeVertexColor")
    colors.layer_name = "Terrain color"
    grass.node_tree.links.new(colors.outputs["Color"], nodes.get("Principled BSDF").inputs["Base Color"])

    span, resolution, rows = 860.0, 143, 20
    layers = ((0.0, 35.0, 130.0, 0.1), (111.0, 45.0, 121.0, 1.7),
              (205.0, 49.0, 103.0, 3.6))
    for layer, (depth, elevation, width, phase) in enumerate(layers):
        vertices, vertex_colors, faces = [], [], []
        for row in range(rows + 1):
            across = (row / rows) * 2 - 1
            for col in range(resolution + 1):
                offset = col / resolution * 2 - 1
                x = offset * span * 0.5
                envelope = min(1.0, (1.0 - abs(offset)) * 4.0)
                shoulder = max(cos(across * pi * 0.5), 0.0) ** 1.7
                ridge = sin(x * 0.016 + phase) * 0.23 + sin(x * 0.039 - phase) * 0.09
                ridge += cos(x * 0.072 + phase) * 0.038
                z = elevation * envelope * shoulder * (0.60 + ridge) - 0.18
                z += 4.8 * envelope * shoulder * sin(x * 0.041 + across * 4.9 + phase)
                y = depth + width * across + 13 * sin(x * 0.018 + phase)
                vertices.append((x, y, z))
                meadow = 0.47 + 0.062 * sin(x * 0.024 + across * 4.8 + phase)
                meadow += 0.046 * exp(-2.8 * across * across) + layer * 0.025
                vertex_colors.append((linear(meadow + .046), linear(meadow + .056), linear(meadow - .102), 1.0))
        stride = resolution + 1
        for row in range(rows):
            for col in range(resolution):
                i = row * stride + col
                faces.append((i, i + 1, i + stride + 1, i + stride))
        ridge = mesh("Meadow ridge " + str(layer + 1), vertices, faces, grass, (0, 0, 0), root)
        ridge["preserve_uvs"] = True
        attribute = ridge.data.color_attributes.new(name="Terrain color", type="FLOAT_COLOR", domain="POINT")
        for vertex, color in zip(attribute.data, vertex_colors):
            vertex.color = color
        for polygon in ridge.data.polygons:
            polygon.use_smooth = True


build_asset(source, build_ridge)
