"""Generate the 3D menu spiral notebook model in Blender, oriented vertically for Godot."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

import bpy
from modeling import build_asset, material, box, tube, empty


def build_menu_notebook(root):
    # Materials
    m_cover = material("KraftCover", "362A1F", roughness=0.88)
    m_stack = material("PaperStack", "DFCEAC", roughness=0.92)
    m_page = material("NotebookPageSurface", "EFE4C8", roughness=0.82)
    m_ring = material("SpiralWire", "525A60", roughness=0.35, metallic=0.75)

    # Dimensions: X = width, Z = height (Up in Godot), Y = thickness (Normal is -Y in Blender -> +Z in Godot)
    nw = 0.62   # Notebook width
    nh = 0.84   # Notebook height
    pw = 0.58   # Page surface width
    ph = 0.80   # Page surface height

    # 1. Back cover (cardboard backing)
    box("BackCover", (0.01, 0.012, 0.0), (nw, 0.008, nh), m_cover, root, bevel=0.006)

    # 2. Paper Stack block
    box("PaperBlock", (0.015, 0.002, 0.0), (nw - 0.01, 0.014, nh - 0.01), m_stack, root, bevel=0.004)

    # 3. Dedicated Front Page Mesh with explicit UV (0..1)
    py_front = -0.0065
    page_data = bpy.data.meshes.new("PageSurfaceMesh")
    # Vertices: 0: top-left, 1: top-right, 2: bottom-right, 3: bottom-left
    v = [
        (-pw / 2, py_front, ph / 2),   # Top-Left
        (pw / 2, py_front, ph / 2),    # Top-Right
        (pw / 2, py_front, -ph / 2),   # Bottom-Right
        (-pw / 2, py_front, -ph / 2),  # Bottom-Left
    ]
    f = [(0, 3, 2, 1)]
    page_data.from_pydata(v, [], f)
    page_data.update()
    page_data.materials.append(m_page)

    # Godot ViewportTexture inverted UV mapping
    uv_layer = page_data.uv_layers.new(name="UVMap")
    uv_map = {
        0: (0.0, 1.0),  # Top-Left
        1: (1.0, 1.0),  # Top-Right
        2: (1.0, 0.0),  # Bottom-Right
        3: (0.0, 0.0),  # Bottom-Left
    }
    for poly in page_data.polygons:
        for loop_idx in poly.loop_indices:
            vertex_index = page_data.loops[loop_idx].vertex_index
            uv_layer.data[loop_idx].uv = uv_map[vertex_index]

    page_obj = bpy.data.objects.new("PageSurface", page_data)
    page_obj["preserve_uvs"] = True
    bpy.context.collection.objects.link(page_obj)
    page_obj.parent = root
    page_obj.location = (0.015, 0, 0)

    # 4. Spiral wire rings along the left edge
    ring_count = 20
    z_start = -0.37
    z_end = 0.37
    ring_radius = 0.020
    wire_thick = 0.003
    ring_x = -0.28

    for i in range(ring_count):
        z = z_start + i * (z_end - z_start) / (ring_count - 1)
        # Circular loop in XY plane around left margin
        pts = []
        steps = 12
        for s in range(steps + 1):
            ang = s * math.tau / steps
            px = ring_x + ring_radius * math.cos(ang)
            py = 0.004 + ring_radius * 1.3 * math.sin(ang)
            pts.append((px, py, z))
        tube(f"SpiralRing_{i:02}", pts, wire_thick, m_ring, root, sides=6, closed=False)


if __name__ == "__main__":
    build_asset(source, build_menu_notebook)
