"""Generate detailed workshop wall pegboard with mounted tools and hooks in Blender."""

import math
from pathlib import Path
import sys

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, material


def _new_mesh_obj(name, bm, mat, parent, pos=(0, 0, 0), rot=(0, 0, 0), smooth=True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh_data = bpy.data.meshes.new(name)
    bm.to_mesh(mesh_data)
    bm.free()
    if smooth:
        for poly in mesh_data.polygons:
            poly.use_smooth = True
    mesh_data.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = pos
    obj.rotation_euler = rot
    return obj


def _add_box(name, pos, size, mat, parent, bevel=0.003, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    obj = _new_mesh_obj(name, bm, mat, parent, pos=pos, rot=rot, smooth=False)
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 1
    return obj


def _add_cyl(name, pos, r_bot, r_top, height, mat, parent, segs=16, rot=(0, 0, 0), smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=r_bot,
        radius2=r_top,
        depth=height,
    )
    return _new_mesh_obj(name, bm, mat, parent, pos=pos, rot=rot, smooth=smooth)


def _add_ring(name, pos, r_outer, r_inner, depth, mat, parent, segs=20, axis="Y"):
    """Create a hollow ring / washer / tape roll."""
    bm = bmesh.new()
    hz = depth * 0.5
    o_bot, o_top, i_bot, i_top = [], [], [], []
    for k in range(segs):
        a = k * math.tau / segs
        ca, sa = math.cos(a), math.sin(a)
        o_bot.append(bm.verts.new((r_outer * ca, r_outer * sa, -hz)))
        o_top.append(bm.verts.new((r_outer * ca, r_outer * sa, hz)))
        i_bot.append(bm.verts.new((r_inner * ca, r_inner * sa, -hz)))
        i_top.append(bm.verts.new((r_inner * ca, r_inner * sa, hz)))
    for k in range(segs):
        n = (k + 1) % segs
        bm.faces.new((o_bot[k], o_bot[n], o_top[n], o_top[k]))
        bm.faces.new((i_top[k], i_top[n], i_bot[n], i_bot[k]))
        bm.faces.new((o_top[k], o_top[n], i_top[n], i_top[k]))
        bm.faces.new((i_bot[k], i_bot[n], o_bot[n], o_bot[k]))
    rot = (math.pi * 0.5, 0, 0) if axis == "Y" else (0, math.pi * 0.5, 0) if axis == "X" else (0, 0, 0)
    return _new_mesh_obj(name, bm, mat, parent, pos=pos, rot=rot, smooth=True)


def _add_tube(name, points, radius, mat, parent, sides=8):
    bm = bmesh.new()
    pts = [Vector(p) for p in points]
    rings = []
    for i, c in enumerate(pts):
        before = pts[max(i - 1, 0)]
        after = pts[min(i + 1, len(pts) - 1)]
        t = (after - before).normalized()
        up = Vector((0, 0, 1)) if abs(t.z) < 0.92 else Vector((1, 0, 0))
        u = t.cross(up).normalized()
        v = t.cross(u).normalized()
        rings.append([
            bm.verts.new(c + radius * (u * math.cos(j * math.tau / sides) + v * math.sin(j * math.tau / sides)))
            for j in range(sides)
        ])
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for j in range(sides):
            k = (j + 1) % sides
            bm.faces.new((r0[j], r0[k], r1[k], r1[j]))
    bm.faces.new(tuple(reversed(rings[0])))
    bm.faces.new(tuple(rings[-1]))
    return _new_mesh_obj(name, bm, mat, parent, smooth=True)


def _add_hook(name, x, z, length, mat, parent, double=False, spacing=0.032):
    """Metal pegboard J-hook anchored into the board at y=0.014."""
    xs = (x - spacing * 0.5, x + spacing * 0.5) if double else (x,)
    for idx, hx in enumerate(xs):
        pts = [
            (hx, 0.013, z),
            (hx, 0.013 + length, z),
            (hx, 0.016 + length, z + 0.014),
        ]
        _add_tube(f"{name}_{idx}", pts, 0.0028, mat, parent, sides=6)


def _build_wrench(idx, x, z, length, steel, steel_dark, hook_mat, root):
    _add_hook(f"WrenchHook{idx}", x, z + length * 0.5 + 0.004, 0.036, hook_mat, root)
    y = 0.038
    # Tapered flat shaft
    _add_box(f"WrenchShaft{idx}", (x, y, z), (0.016, 0.007, length), steel, root, bevel=0.002)
    # Hollow ring end at top (hanging on hook!)
    r_out = 0.018 + length * 0.025
    r_in = r_out * 0.54
    _add_ring(f"WrenchRing{idx}", (x, y, z + length * 0.5 + r_out * 0.65), r_out, r_in, 0.008, steel, root, segs=18)
    # Open-end U-jaw at bottom
    jaw_z = z - length * 0.5 - 0.012
    _add_box(f"WrenchNeck{idx}", (x, y, jaw_z + 0.014), (0.036, 0.008, 0.016), steel, root, bevel=0.002)
    for side in (-1, 1):
        _add_box(f"WrenchJaw{idx}_{side}", (x + side * 0.014, y, jaw_z - 0.005), (0.010, 0.008, 0.028), steel, root, bevel=0.002)


def _build_screwdriver(idx, x, z, blade_len, handle_mat, grip_mat, steel, root):
    y = 0.056
    # Contoured handle + rubber collar
    _add_cyl(f"SDHandle{idx}", (x, y, z + 0.068), 0.015, 0.017, 0.078, handle_mat, root, segs=14)
    _add_cyl(f"SDCap{idx}", (x, y, z + 0.111), 0.017, 0.011, 0.012, grip_mat, root, segs=14)
    _add_cyl(f"SDBolster{idx}", (x, y, z + 0.024), 0.011, 0.015, 0.014, grip_mat, root, segs=14)
    # Chrome shaft + tip
    _add_cyl(f"SDShaft{idx}", (x, y, z + 0.018 - blade_len * 0.5), 0.004, 0.004, blade_len, steel, root, segs=10)
    _add_box(f"SDTip{idx}", (x, y, z + 0.012 - blade_len), (0.011, 0.004, 0.014), steel, root, bevel=0.001)


def _build_hammer(x, z, wood, steel, steel_dark, grip_mat, hook_mat, root):
    _add_hook("HammerHook", x, z + 0.105, 0.046, hook_mat, root, double=True, spacing=0.034)
    y = 0.042
    # Hickory handle + lower rubber grip
    _add_cyl("HammerShaft", (x, y, z - 0.01), 0.013, 0.011, 0.25, wood, root, segs=12)
    _add_cyl("HammerGrip", (x, y, z - 0.095), 0.015, 0.014, 0.11, grip_mat, root, segs=12)
    # Steel collar + forged head + striking face + curved claw
    _add_box("HammerCollar", (x, y, z + 0.118), (0.032, 0.028, 0.022), steel_dark, root, bevel=0.003)
    _add_box("HammerHead", (x - 0.012, y, z + 0.132), (0.068, 0.030, 0.034), steel, root, bevel=0.004)
    _add_cyl("HammerPoll", (x - 0.056, y, z + 0.132), 0.016, 0.013, 0.028, steel, root, segs=14, rot=(0, math.pi * 0.5, 0))
    for side in (-1, 1):
        _add_box(f"HammerClaw{side}", (x + 0.042, y + side * 0.007, z + 0.125),
                 (0.046, 0.010, 0.014), steel, root, bevel=0.002, rot=(0, 0.35, 0))


def _build_pliers(idx, x, z, grip_mat, steel, steel_dark, hook_mat, root, needle=False):
    _add_hook(f"PliersHook{idx}", x, z + 0.008, 0.036, hook_mat, root, double=True, spacing=0.024)
    y = 0.042
    # Pivot joint disc
    _add_cyl(f"PlierPivot{idx}", (x, y, z + 0.004), 0.014, 0.014, 0.012, steel_dark, root, segs=14, rot=(math.pi * 0.5, 0, 0))
    jaw_len = 0.072 if needle else 0.054
    jaw_w = 0.005 if needle else 0.008
    for side in (-1, 1):
        _add_tube(f"PlierJaw{idx}_{side}", [
            (x + side * 0.008, y, z + 0.008),
            (x + side * 0.004, y, z + 0.008 + jaw_len),
        ], jaw_w, steel, root, sides=6)
        _add_tube(f"PlierGrip{idx}_{side}", [
            (x + side * 0.008, y, z - 0.004),
            (x + side * 0.024, y, z - 0.055),
            (x + side * 0.028, y, z - 0.115),
        ], 0.009, grip_mat, root, sides=8)


def _build_hacksaw(x, z, red_mat, steel, steel_dark, hook_mat, root):
    _add_hook("SawHookL", x - 0.16, z + 0.052, 0.038, hook_mat, root)
    _add_hook("SawHookR", x + 0.16, z + 0.052, 0.038, hook_mat, root)
    y = 0.042
    # Tubular bow frame
    _add_tube("SawFrame", [
        (x - 0.21, y, z - 0.04),
        (x - 0.21, y, z + 0.065),
        (x + 0.20, y, z + 0.065),
        (x + 0.20, y, z - 0.04),
    ], 0.008, steel_dark, root, sides=8)
    # Blade + tension nut
    _add_box("SawBlade", (x - 0.005, y, z - 0.04), (0.40, 0.002, 0.014), steel, root, bevel=0.0)
    # Ergonomic pistol grip handle on right
    _add_box("SawHandle", (x + 0.215, y, z - 0.015), (0.032, 0.022, 0.105), red_mat, root, bevel=0.005, rot=(0, -0.18, 0))


def _build_square(x, z, wood_dark, brass, steel, hook_mat, root):
    _add_hook("SquareHook", x + 0.04, z + 0.18, 0.036, hook_mat, root)
    y = 0.036
    # Steel blade
    _add_box("SquareBlade", (x + 0.09, y, z + 0.175), (0.24, 0.004, 0.036), steel, root, bevel=0.001)
    # Hardwood handle stock + brass edge + 3 brass rivets
    _add_box("SquareStock", (x - 0.015, y, z + 0.095), (0.042, 0.016, 0.195), wood_dark, root, bevel=0.003)
    _add_box("SquareBrassEdge", (x + 0.007, y, z + 0.095), (0.005, 0.017, 0.195), brass, root, bevel=0.001)
    for rz in (0.03, 0.095, 0.165):
        _add_cyl(f"SquareRivet{rz}", (x - 0.015, y, z + rz), 0.004, 0.004, 0.018, brass, root, segs=10, rot=(math.pi * 0.5, 0, 0))


def _build_level(x, z, yellow_mat, dark_mat, vial_mat, hook_mat, root):
    _add_hook("LevelHookL", x - 0.16, z - 0.020, 0.042, hook_mat, root)
    _add_hook("LevelHookR", x + 0.16, z - 0.020, 0.042, hook_mat, root)
    y = 0.040
    _add_box("LevelBody", (x, y, z), (0.48, 0.024, 0.046), yellow_mat, root, bevel=0.003)
    for side in (-1, 1):
        _add_box(f"LevelCap{side}", (x + side * 0.245, y, z), (0.022, 0.027, 0.050), dark_mat, root, bevel=0.003)
    # Center & end spirit vials
    _add_box("LevelVialFrameC", (x, y + 0.012, z), (0.046, 0.005, 0.020), dark_mat, root, bevel=0.001)
    _add_box("LevelVialC", (x, y + 0.014, z), (0.034, 0.004, 0.012), vial_mat, root, bevel=0.001)
    _add_box("LevelVialFrameR", (x + 0.17, y + 0.012, z), (0.020, 0.005, 0.034), dark_mat, root, bevel=0.001)
    _add_box("LevelVialR", (x + 0.17, y + 0.014, z), (0.012, 0.004, 0.024), vial_mat, root, bevel=0.001)


def _finalize_merged(root):
    scene = bpy.context.scene
    depsgraph = bpy.context.evaluated_depsgraph_get()
    pieces = [obj for obj in scene.objects if obj.type == "MESH"]
    bm_all = bmesh.new()
    materials = []

    for piece in pieces:
        evaluated = piece.evaluated_get(depsgraph)
        baked = evaluated.to_mesh()
        mat_map = []
        for mat in piece.data.materials:
            if mat not in materials:
                materials.append(mat)
            mat_map.append(materials.index(mat))
        vert_map = {}
        xform = piece.matrix_basis
        for v in baked.vertices:
            vert_map[v.index] = bm_all.verts.new(xform @ v.co)
        for poly in baked.polygons:
            verts = [vert_map[vi] for vi in poly.vertices]
            try:
                f = bm_all.faces.new(verts)
                f.smooth = poly.use_smooth
                f.material_index = mat_map[poly.material_index] if mat_map else 0
            except ValueError:
                pass
        evaluated.to_mesh_clear()

    for piece in pieces:
        bpy.data.objects.remove(piece, do_unlink=True)

    merged_data = bpy.data.meshes.new("PegboardMesh")
    bm_all.to_mesh(merged_data)
    bm_all.free()
    for mat in materials:
        merged_data.materials.append(mat)

    merged = bpy.data.objects.new("PegboardMesh", merged_data)
    bpy.context.collection.objects.link(merged)
    merged.parent = root
    merged["preserve_uvs"] = True

    bpy.context.view_layer.objects.active = merged
    merged.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    merged.select_set(False)


def build_pegboard(root):
    board_mat = material("PegboardWood", "9E764E", 0.80)
    frame_mat = material("FrameWood", "6B4A2E", 0.76)
    hickory_mat = material("HammerHickory", "C49A6C", 0.72)
    stock_mat = material("ToolRosewood", "542F1E", 0.62)
    hole_mat = material("PegHole", "25201B", 0.92)
    hook_mat = material("PegHookSteel", "45494E", 0.52, 0.35)
    steel = material("ToolSteel", "8F9499", 0.42, 0.45)
    steel_dark = material("ToolSteelDark", "45494E", 0.52, 0.35)
    brass = material("ToolBrass", "C4963E", 0.38, 0.55)
    red_mat = material("ToolRed", "B83328", 0.58)
    yellow_mat = material("ToolYellow", "D99E26", 0.55)
    blue_mat = material("ToolBlue", "2F6694", 0.58)
    grip_dark = material("GripDark", "2A2D32", 0.78)
    tape_cream = material("MaskingTape", "E8DFC5", 0.75)
    tape_core = material("CardboardCore", "8C6843", 0.86)
    vial_mat = material("LevelVial", "9BF06A", 0.25, 0.0, emission=0.8)

    # 1. Pegboard backing (1.70m x 1.00m) + 4-sided perimeter frame + bottom tool tray ledge
    _add_box("Board", (0, 0, 0.50), (1.66, 0.022, 0.96), board_mat, root, bevel=0.002)
    _add_box("FrameTop", (0, 0.006, 0.985), (1.70, 0.036, 0.032), frame_mat, root, bevel=0.003)
    _add_box("FrameBot", (0, 0.006, 0.015), (1.70, 0.036, 0.032), frame_mat, root, bevel=0.003)
    _add_box("FrameLeft", (-0.835, 0.006, 0.50), (0.032, 0.036, 0.94), frame_mat, root, bevel=0.003)
    _add_box("FrameRight", (0.835, 0.006, 0.50), (0.032, 0.036, 0.94), frame_mat, root, bevel=0.003)

    # Small bottom utility shelf ledge on the right half
    _add_box("TrayShelf", (0.50, 0.055, 0.045), (0.56, 0.088, 0.016), frame_mat, root, bevel=0.002)
    _add_box("TrayLip", (0.50, 0.095, 0.058), (0.56, 0.010, 0.024), frame_mat, root, bevel=0.002)

    # 2. Dense circular pegboard hole grid (23 x 12)
    for ix in range(23):
        hx = -0.77 + ix * 0.070
        for iz in range(12):
            hz = 0.095 + iz * 0.075
            _add_cyl(f"Hole_{ix}_{iz}", (hx, 0.0115, hz), 0.0045, 0.0045, 0.003, hole_mat, root, segs=8, rot=(math.pi * 0.5, 0, 0), smooth=False)

    # 3. Combination wrenches (3 sizes on upper-left)
    _build_wrench(0, -0.70, 0.68, 0.23, steel, steel_dark, hook_mat, root)
    _build_wrench(1, -0.58, 0.70, 0.19, steel, steel_dark, hook_mat, root)
    _build_wrench(2, -0.47, 0.72, 0.15, steel, steel_dark, hook_mat, root)

    # 4. Screwdriver rack bar + 3 screwdrivers (upper-center-left)
    _add_box("SDRackBar", (-0.25, 0.044, 0.74), (0.28, 0.036, 0.012), hook_mat, root, bevel=0.002)
    _add_box("SDRackBack", (-0.25, 0.018, 0.74), (0.28, 0.010, 0.036), hook_mat, root, bevel=0.002)
    _build_screwdriver(0, -0.34, 0.72, 0.125, red_mat, grip_dark, steel, root)
    _build_screwdriver(1, -0.25, 0.72, 0.115, yellow_mat, grip_dark, steel, root)
    _build_screwdriver(2, -0.16, 0.72, 0.105, blue_mat, grip_dark, steel, root)

    # 5. Claw hammer (center)
    _build_hammer(0.02, 0.69, hickory_mat, steel, steel_dark, grip_dark, hook_mat, root)

    # 6. Hacksaw across upper-right
    _build_hacksaw(0.45, 0.77, red_mat, steel, steel_dark, hook_mat, root)

    # 7. Two pairs of pliers (mid-right)
    _build_pliers(0, 0.25, 0.52, red_mat, steel, steel_dark, hook_mat, root, needle=False)
    _build_pliers(1, 0.39, 0.52, blue_mat, steel, steel_dark, hook_mat, root, needle=True)

    # 8. Hollow tape rolls on long peg (far right)
    _add_hook("TapePeg", 0.64, 0.51, 0.075, hook_mat, root)
    _add_ring("TapeRoll1", (0.64, 0.038, 0.49), 0.048, 0.026, 0.030, tape_cream, root, segs=22)
    _add_ring("TapeCore1", (0.64, 0.038, 0.49), 0.026, 0.022, 0.031, tape_core, root, segs=20)
    _add_ring("TapeRoll2", (0.64, 0.072, 0.49), 0.044, 0.025, 0.026, steel_dark, root, segs=22)
    _add_ring("TapeCore2", (0.64, 0.072, 0.49), 0.025, 0.021, 0.027, tape_core, root, segs=20)

    # 9. Carpenter's try-square (lower-left)
    _build_square(-0.66, 0.21, stock_mat, brass, steel, hook_mat, root)

    # 10. Spirit level (lower-center)
    _build_level(-0.08, 0.23, yellow_mat, grip_dark, vial_mat, hook_mat, root)

    # 11. Small oil can & hex key holder on bottom-right tray shelf
    _add_cyl("OilCanBody", (0.34, 0.055, 0.090), 0.028, 0.022, 0.072, red_mat, root, segs=16)
    _add_tube("OilCanSpout", [(0.34, 0.055, 0.125), (0.36, 0.055, 0.165), (0.39, 0.055, 0.185)], 0.004, brass, root, sides=8)
    _add_box("PartsBinA", (0.52, 0.055, 0.078), (0.11, 0.062, 0.050), blue_mat, root, bevel=0.003)
    _add_box("PartsBinB", (0.65, 0.055, 0.078), (0.11, 0.062, 0.050), yellow_mat, root, bevel=0.003)

    _finalize_merged(root)


build_asset(source, build_pegboard)
