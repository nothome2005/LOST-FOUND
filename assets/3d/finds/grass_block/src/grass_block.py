"""Generate the Minecraft-style grass block model with exact 2x2 UV atlas in Blender."""

from pathlib import Path
import sys

import bmesh
import bpy

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset


def _build_grass_block(root):
    size = 0.096
    h = size / 2.0

    # Create textured material using the extracted 512x512 atlas
    mat = bpy.data.materials.new("GrassBlockMat")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 0.88
    bsdf.inputs["Metallic"].default_value = 0.0

    tex = nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(str(source.parent / "grass_block_albedo.png"))
    tex.interpolation = "Closest"
    tex.extension = "EXTEND"
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    # Build cube with bottom at z = 0.0 and explicit per-face UVs
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Helper to add a quad with exact UV coordinates [(u, v), ...] matching verts order
    def add_quad(coords, uvs):
        verts = [bm.verts.new(c) for c in coords]
        face = bm.faces.new(verts)
        for loop, uv in zip(face.loops, uvs):
            loop[uv_layer].uv = uv

    # Quadrant UV bounds (with 0.5px inset to prevent any mip bleed across quadrants)
    eps = 0.5 / 512.0
    uv_top = [(0.0 + eps, 0.5 + eps), (0.5 - eps, 0.5 + eps), (0.5 - eps, 1.0 - eps), (0.0 + eps, 1.0 - eps)]
    uv_side_a = [(0.5 + eps, 0.5 + eps), (1.0 - eps, 0.5 + eps), (1.0 - eps, 1.0 - eps), (0.5 + eps, 1.0 - eps)]
    uv_side_b = [(0.0 + eps, 0.0 + eps), (0.5 - eps, 0.0 + eps), (0.5 - eps, 0.5 - eps), (0.0 + eps, 0.5 - eps)]
    uv_bot = [(0.5 + eps, 0.0 + eps), (1.0 - eps, 0.0 + eps), (1.0 - eps, 0.5 - eps), (0.5 + eps, 0.5 - eps)]

    # Top face (+Z)
    add_quad([(-h, -h, size), (h, -h, size), (h, h, size), (-h, h, size)], uv_top)
    # Bottom face (-Z)
    add_quad([(-h, h, 0.0), (h, h, 0.0), (h, -h, 0.0), (-h, -h, 0.0)], uv_bot)
    # Front (-Y) -> Side A
    add_quad([(-h, -h, 0.0), (h, -h, 0.0), (h, -h, size), (-h, -h, size)], uv_side_a)
    # Right (+X) -> Side B
    add_quad([(h, -h, 0.0), (h, h, 0.0), (h, h, size), (h, -h, size)], uv_side_b)
    # Back (+Y) -> Side A
    add_quad([(h, h, 0.0), (-h, h, 0.0), (-h, h, size), (h, h, size)], uv_side_a)
    # Left (-X) -> Side B
    add_quad([(-h, h, 0.0), (-h, -h, 0.0), (-h, -h, size), (-h, h, size)], uv_side_b)

    # Weld the geometry while keeping the atlas seams on the face corners.
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-6)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.0018, segments=2, profile=0.5)

    mesh_data = bpy.data.meshes.new("GrassBlockMesh")
    bm.to_mesh(mesh_data)
    bm.free()
    mesh_data.materials.append(mat)

    obj = bpy.data.objects.new("GrassBlockMesh", mesh_data)
    bpy.context.collection.objects.link(obj)
    obj.parent = root
    obj["preserve_uvs"] = True


build_asset(source, _build_grass_block)
