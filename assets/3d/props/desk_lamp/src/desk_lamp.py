"""Generate articulated warm industrial desk lamp in Blender."""

import math
from pathlib import Path
import sys

import bpy
import bmesh

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, box, cylinder, material, sphere, tube


def _lathe_shade(name, profile, segments, mat, parent, pos, rot_x):
    """Build a revolved hollow shade profile around local Z and tilt by rot_x."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r <= 1e-5:
            rings.append([bm.verts.new((0.0, 0.0, z))])
        else:
            rings.append([
                bm.verts.new((r * math.cos(i * math.tau / segments), r * math.sin(i * math.tau / segments), z))
                for i in range(segments)
            ])
    for idx in range(len(rings) - 1):
        r0, r1 = rings[idx], rings[idx + 1]
        if len(r0) == 1 and len(r1) > 1:
            for i in range(segments):
                bm.faces.new((r0[0], r1[(i + 1) % segments], r1[i]))
        elif len(r1) == 1 and len(r0) > 1:
            for i in range(segments):
                bm.faces.new((r0[i], r0[(i + 1) % segments], r1[0]))
        elif len(r0) > 1 and len(r1) > 1:
            for i in range(segments):
                j = (i + 1) % segments
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh_data = bpy.data.meshes.new(name)
    bm.to_mesh(mesh_data)
    bm.free()
    mesh_data.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = pos
    obj.rotation_euler.x = rot_x
    return obj


def build_desk_lamp(root):
    bronze = material("LampBronze", "3A3B34", 0.55, 0.35)
    brass = material("LampBrass", "B58E44", 0.38, 0.65)
    liner = material("ShadeLiner", "EFE4C8", 0.65)
    bulb = material("WarmBulb", "FFE29A", 0.30, 0.0, emission=2.6)

    # Heavy circular base + toggle switch
    cylinder("Base", (0, 0, 0.012), 0.092, 0.024, bronze, root, sides=20, upper=0.086)
    cylinder("BaseNeck", (0, -0.03, 0.036), 0.024, 0.026, brass, root, sides=14)
    box("Switch", (0, 0.045, 0.028), (0.016, 0.024, 0.012), brass, root, bevel=0.003)

    # Dual-segment articulated arm leaning forward toward +Y
    p0 = (0.0, -0.03, 0.045)
    p1 = (0.0, -0.08, 0.25)
    p2 = (0.0, 0.08, 0.42)
    tube("LowerArm", [p0, p1], 0.009, bronze, root, sides=8)
    cylinder("MidJoint", p1, 0.016, 0.024, brass, root, sides=12, axis="X")
    tube("UpperArm", [p1, p2], 0.008, bronze, root, sides=8)
    cylinder("HeadJoint", p2, 0.015, 0.022, brass, root, sides=12, axis="X")

    # Angled hollow cone shade: narrow cap at joint, wide open mouth pointing forward-down (+Y, -Z)
    tilt = math.radians(-140.0)  # +Z local points forward (+Y) and down (-Z)
    fwd_y = math.sin(-tilt)
    fwd_z = math.cos(tilt)

    def along(dist):
        return (0.0, p2[1] + fwd_y * dist, p2[2] + fwd_z * dist)

    # Narrow brass socket cap at the joint
    cap = cylinder("ShadeCap", along(0.022), 0.022, 0.042, brass, root, sides=16, upper=0.028)
    cap.rotation_euler.x = tilt

    # Outer bronze cone flaring outward toward +Z local (forward & down)
    outer_profile = [
        (0.0, 0.040),
        (0.028, 0.040),
        (0.052, 0.068),
        (0.088, 0.128),
        (0.092, 0.134),
        (0.086, 0.135),
    ]
    _lathe_shade("ShadeCone", outer_profile, 22, bronze, root, p2, tilt)

    # Inner cream reflector liner visible inside the open cone
    inner_profile = [
        (0.086, 0.135),
        (0.082, 0.128),
        (0.048, 0.072),
        (0.025, 0.045),
        (0.0, 0.045),
    ]
    _lathe_shade("ShadeInner", inner_profile, 22, liner, root, p2, tilt)

    # Glowing warm bulb nestled inside the shade
    glow = sphere("Bulb", along(0.088), (0.044, 0.044, 0.052), bulb, root, segments=14, belts=8)
    glow.rotation_euler.x = tilt


build_asset(source, build_desk_lamp)
