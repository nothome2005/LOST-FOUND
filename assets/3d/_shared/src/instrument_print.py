"""Small packed RGB prints for luggage finds. Coordinates start at the upper left."""

import math

import bpy
import numpy as np

from modeling import material, mesh


# Five columns per glyph, least significant bit at the top.
FONT = dict(zip("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ-./ ", (
    "3E5149453E", "00427F4000", "4261514946", "2141454B31", "1814127F10",
    "2745454539", "3C4A494930", "0171090503", "3649494936", "064949291E",
    "7E1111117E", "7F49494936", "3E41414122", "7F4141221C", "7F49494941",
    "7F09090901", "3E41495132", "7F0808087F", "00417F4100", "2040413F01",
    "7F08142241", "7F40404040", "7F020C027F", "7F0408107F", "3E4141413E",
    "7F09090906", "3E4151215E", "7F09192946", "4649494931", "01017F0101",
    "3F4040403F", "1F2040201F", "3F4038403F", "6314081463", "0708700807",
    "6151494543", "0808080808", "0060600000", "2010080402", "0000000000",
)))


def rgb(color):
    return tuple(bytes.fromhex(color))


class Print:
    def __init__(self, width, height, background):
        self.pixels = np.full((height, width, 4), 255, dtype=np.uint8)
        self.pixels[:, :, :3] = rgb(background)

    def rect(self, x, y, w, h, color):
        self.pixels[max(y, 0):y+h, max(x, 0):x+w, :3] = rgb(color)

    def text(self, x, y, text, size, color, *, centered=False):
        if centered:
            x -= (len(text) * 6 - 1) * size // 2
        for char in text:
            for col, mask in enumerate(bytes.fromhex(FONT[char])):
                for row in range(7):
                    if mask & (1 << row):
                        self.rect(x + col*size, y + row*size, size, size, color)
            x += size * 6

    def ink(self, name, *, emission=0, metallic=0):
        h, w = self.pixels.shape[:2]
        image = bpy.data.images.new(name, w, h, alpha=False)
        image.pixels.foreach_set((self.pixels[::-1].astype(np.float32) / 255).ravel())
        image.pack()
        mat = material(name, "FFFFFF", 0.19 if emission else 0.42, metallic, emission)
        nodes = mat.node_tree.nodes
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = image
        shader = nodes.get("Principled BSDF")
        tex.location = (shader.location.x - 320, shader.location.y)
        for socket in (["Base Color", "Emission Color"] if emission else ["Base Color"]):
            mat.node_tree.links.new(tex.outputs["Color"], shader.inputs[socket])
        return mat


def decal(root, name, mat, pos, width, height, *, rotation=(0, 0, 0),
          uv=(0, 0, 1, 1), dome=0):
    """Apply a flat print or a curved, rounded CRT face, bypassing automatic UV packing."""
    steps = 14 if dome else 1
    verts, coords, faces = [], [], []
    u, v, du, dv = uv
    for j in range(steps+1):
        for i in range(steps+1):
            x, y = i*2/steps-1, j*2/steps-1
            if dome:
                x, y = x*(1-0.13*y**6), y*(1-0.13*x**6)
            verts.append((x*width/2, y*height/2, dome*(1-(x*x+y*y)/2)))
            coords.append((u+du*(1+x)/2, v+dv*(1+y)/2))
            if i and j:
                n = len(verts)-1
                faces.append((n-steps-2, n-steps-1, n, n-1))
    obj = mesh(name, verts, faces, mat, pos, root)
    obj.rotation_euler = rotation
    obj["preserve_uvs"] = True
    layer = obj.data.uv_layers.new()
    for loop in obj.data.loops:
        layer.data[loop.index].uv = coords[loop.vertex_index]
    for poly in obj.data.polygons:
        poly.use_smooth = bool(dome)
    return obj
