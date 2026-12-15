"""Generate industrial combo klaxon horn + caged red Fresnel strobe siren in Blender."""

import math
from pathlib import Path
import sys

import bpy
import bmesh

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, box, cylinder, material, outline, sphere, tube


def _smooth_faces(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True


def _horn_bell(name, mat, parent, pos):
    """Build a hollow flared square-round horn bell extending along +Y from y=0 to y=0.138."""
    bm = bmesh.new()
    # (y_offset, width, height, corner_radius) from outer mounting throat -> lip -> hollow inner throat
    sections = [
        (0.000, 0.088, 0.088, 0.042),
        (0.022, 0.094, 0.094, 0.042),
        (0.055, 0.112, 0.112, 0.036),
        (0.095, 0.140, 0.136, 0.030),
        (0.128, 0.160, 0.154, 0.026),
        (0.138, 0.164, 0.158, 0.025),
        # Thick rounded rim lip curving inside
        (0.138, 0.152, 0.146, 0.022),
        (0.126, 0.144, 0.138, 0.021),
        (0.090, 0.120, 0.116, 0.024),
        (0.050, 0.092, 0.090, 0.030),
        (0.018, 0.070, 0.070, 0.032),
    ]
    rings_verts = []
    for y_off, w, h, rad in sections:
        pts_xy = outline(w, h, rad, steps=4)
        ring = [bm.verts.new((px, y_off, pz)) for (px, pz) in pts_xy]
        rings_verts.append(ring)

    n = len(rings_verts[0])
    # Cap back throat closed and inner acoustic throat closed
    bm.faces.new(list(reversed(rings_verts[0])))
    for s in range(len(rings_verts) - 1):
        r0, r1 = rings_verts[s], rings_verts[s + 1]
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    bm.faces.new(rings_verts[-1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh_data = bpy.data.meshes.new(name)
    bm.to_mesh(mesh_data)
    bm.free()
    mesh_data.materials.append(mat)
    for poly in mesh_data.polygons:
        poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = pos
    return obj


def _fresnel_dome(name, mat, parent, pos):
    """Build a ribbed polycarbonate Fresnel strobe dome along +Z."""
    bm = bmesh.new()
    segments = 32
    # Vertical profile (z, radius) with horizontal Fresnel stepped bands and rounded top cap
    profile = [
        (0.000, 0.062),
        (0.012, 0.0625),
        (0.014, 0.0608),
        (0.030, 0.0615),
        (0.032, 0.0598),
        (0.048, 0.0605),
        (0.050, 0.0588),
        (0.066, 0.0595),
        (0.068, 0.0578),
        (0.084, 0.0585),
        (0.086, 0.0568),
        (0.102, 0.0572),
        (0.108, 0.0555),
        (0.120, 0.0510),
        (0.132, 0.0430),
        (0.142, 0.0315),
        (0.148, 0.0170),
        (0.151, 0.0000),
    ]
    rings_verts = []
    for z_val, radius in profile:
        if radius <= 1e-5:
            rings_verts.append([bm.verts.new((0.0, 0.0, z_val))])
            continue
        ring = []
        is_ribbed_band = 0.010 <= z_val <= 0.108
        for i in range(segments):
            ang = i * math.tau / segments
            flute = 0.0010 * math.cos(i * math.tau / segments * 16.0) if is_ribbed_band else 0.0
            r = radius + flute
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z_val)))
        rings_verts.append(ring)

    # Bottom cap
    bm.faces.new(list(reversed(rings_verts[0])))
    for idx in range(len(rings_verts) - 1):
        r0, r1 = rings_verts[idx], rings_verts[idx + 1]
        if len(r1) == 1:
            for i in range(segments):
                bm.faces.new((r0[i], r0[(i + 1) % segments], r1[0]))
        else:
            for i in range(segments):
                j = (i + 1) % segments
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh_data = bpy.data.meshes.new(name)
    bm.to_mesh(mesh_data)
    bm.free()
    mesh_data.materials.append(mat)
    for poly in mesh_data.polygons:
        poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = pos
    obj["merge_name"] = "BeaconDome"
    return obj


def _cage_hoop(name, mat, parent, base_z, radius, top_z, angle_z_deg, wire_r=0.0032):
    """Build one continuous protective stainless wire arch crossing over the dome."""
    ang = math.radians(angle_z_deg)
    ca, sa = math.cos(ang), math.sin(ang)
    # Points arc from -radius leg up straight along cylinder side then dome top to +radius leg
    local_pts = [
        (-radius, base_z),
        (-radius - 0.001, base_z + 0.055),
        (-radius, base_z + 0.112),
        (-radius * 0.86, base_z + 0.136),
        (-radius * 0.56, top_z - 0.009),
        (-radius * 0.22, top_z),
        (0.0, top_z + 0.002),
        (radius * 0.22, top_z),
        (radius * 0.56, top_z - 0.009),
        (radius * 0.86, base_z + 0.136),
        (radius, base_z + 0.112),
        (radius + 0.001, base_z + 0.055),
        (radius, base_z),
    ]
    pts = [(px * ca, px * sa, pz) for (px, pz) in local_pts]
    bar = tube(name, pts, wire_r, mat, parent, sides=8, closed=False)
    _smooth_faces(bar)
    return bar


def build_warning_siren(root):
    housing_grey = material("SirenHousing", "8C978B", 0.48, 0.28)
    chrome = material("SirenChrome", "CFD4D0", 0.22, 0.88)
    gasket = material("SirenGasket", "232628", 0.72, 0.05)
    horn_red = material("SirenHornRed", "D8221A", 0.24, 0.06, coat=0.65)
    throat_dark = material("SirenHornThroat", "6B0F0C", 0.36, 0.05)
    dome_red = material("SirenDome", "E61912", 0.14, 0.0, emission=0.25, coat=0.95)

    # Back Y aligns near y = -0.072 (wall plane), center sits slightly forward around y = 0.0
    box_w, box_d, box_h = 0.168, 0.146, 0.164
    center_z = 0.0

    # Die-cast junction enclosure
    box("JunctionBox", (0.0, 0.0, center_z), (box_w, box_d, box_h), housing_grey, root, bevel=0.011)

    # Mounting flanges / feet with fasteners at bottom & rear edges
    for sx in (-0.094, 0.094):
        box(f"MountLug_{sx:+.2f}", (sx, -0.012, -box_h * 0.5 + 0.009),
            (0.026, 0.105, 0.018), housing_grey, root, bevel=0.003)
        cylinder(f"MountBolt_{sx:+.2f}", (sx, -0.012, -box_h * 0.5 + 0.020),
                 0.006, 0.008, chrome, root, sides=6)

    # Rear wall bracket ears behind housing (flush against y = -box_d * 0.5)
    box("WallPlate", (0.0, -box_d * 0.5 + 0.006, center_z),
        (box_w + 0.040, 0.012, box_h - 0.016), housing_grey, root, bevel=0.003)
    for sx in (-0.094, 0.094):
        for sz in (-0.048, 0.048):
            cylinder(f"WallScrew_{sx:+.2f}_{sz:+.2f}", (sx, -box_d * 0.5 + 0.014, sz),
                     0.0055, 0.008, chrome, root, sides=6, axis="Y")

    # Front bezel plate & 4 stainless corner screws facing +Y (forward)
    front_y = box_d * 0.5
    box("FrontCover", (0.0, front_y + 0.004, center_z),
        (box_w - 0.014, 0.012, box_h - 0.014), housing_grey, root, bevel=0.005)
    for sx in (-0.062, 0.062):
        for sz in (-0.060, 0.060):
            cylinder(f"CoverScrew_{sx:+.2f}_{sz:+.2f}", (sx, front_y + 0.012, sz),
                     0.0065, 0.008, chrome, root, sides=8, axis="Y")

    # Side stainless cable conduit gland sticking out +X
    gland_x = box_w * 0.5
    cylinder("GlandGasket", (gland_x + 0.003, 0.0, 0.0), 0.022, 0.008, gasket, root, sides=16, axis="X")
    cylinder("GlandHex", (gland_x + 0.012, 0.0, 0.0), 0.024, 0.014, chrome, root, sides=6, axis="X")
    cylinder("GlandSleeve", (gland_x + 0.026, 0.0, 0.0), 0.017, 0.016, chrome, root, sides=14, axis="X")
    cylinder("GlandCap", (gland_x + 0.036, 0.0, 0.0), 0.021, 0.014, chrome, root, sides=6, axis="X")
    cylinder("GlandBore", (gland_x + 0.044, 0.0, 0.0), 0.012, 0.006, gasket, root, sides=12, axis="X")

    # Square-round glossy red horn protruding forward along +Y
    horn_y = front_y + 0.009
    _horn_bell("HornBell", horn_red, root, (0.0, horn_y, center_z))
    cylinder("HornInnerCore", (0.0, horn_y + 0.024, center_z), 0.028, 0.018, throat_dark, root, sides=18, axis="Y")
    plug = sphere("HornPhasePlug", (0.0, horn_y + 0.030, center_z), (0.046, 0.032, 0.046),
                  horn_red, root, segments=18, belts=10)
    _smooth_faces(plug)

    # Top machined stainless strobe collar + perimeter fasteners
    collar_z = box_h * 0.5 + 0.006
    collar = cylinder("StrobeCollar", (0.0, 0.0, collar_z), 0.068, 0.016, chrome, root, sides=28, upper=0.066)
    _smooth_faces(collar)
    for k in range(6):
        a = k * math.tau / 6.0
        cylinder(f"CollarScrew_{k}", (0.061 * math.cos(a), 0.061 * math.sin(a), collar_z + 0.009),
                 0.0038, 0.005, chrome, root, sides=6)

    # Separate BeaconDome mesh so Godot animates emissive Fresnel glow independently
    dome_base_z = collar_z + 0.007
    _fresnel_dome("BeaconDomeMesh", dome_red, root, (0.0, 0.0, dome_base_z))

    # Protective stainless wire cage over the Fresnel dome
    dome_top_z = dome_base_z + 0.160
    for r_idx, (rz, rr) in enumerate([(dome_base_z + 0.042, 0.068), (dome_base_z + 0.094, 0.066)]):
        ring_pts = [(rr * math.cos(i * math.tau / 24), rr * math.sin(i * math.tau / 24), rz) for i in range(24)]
        ring = tube(f"CageRing_{r_idx}", ring_pts, 0.0030, chrome, root, sides=8, closed=True)
        _smooth_faces(ring)

    for a_idx, deg in enumerate((0.0, 90.0)):
        _cage_hoop(f"CageArch_{a_idx}", chrome, root, dome_base_z - 0.003, 0.068, dome_top_z + a_idx * 0.004, deg)


build_asset(source, build_warning_siren)
