"""Generate the modular recessed pneumatic iris sorting tube module."""

import math
from pathlib import Path
import sys

import bpy

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, empty, material, mesh

BORE_CENTER_X = 0.0
BORE_CENTER_Y = -0.024  # Closer to player (+Z in Godot); leaves room for ACCEPT/REJECT nameplate at -Z.
R_BORE = 0.068
R_PIVOT = 0.0915
R_HOUSING_LIMIT = 0.115
NUM_BLADES = 8
OPEN_DEG = 40.5
OVERLAP_DEG = 5.0


def _hollow_ring(name, cx, cy, z0, z1, r_in0, r_out0, r_in1, r_out1, mat, parent, sides=32, merge_name=None):
    """Build a hollow ring centered at (cx, cy) between two Z heights."""
    vertices = []
    for z, r_in, r_out in ((z0, r_in0, r_out0), (z1, r_in1, r_out1)):
        for i in range(sides):
            ang = i * math.tau / sides
            c, s = math.cos(ang), math.sin(ang)
            vertices.append((cx + r_out * c, cy + r_out * s, z))
        for i in range(sides):
            ang = i * math.tau / sides
            c, s = math.cos(ang), math.sin(ang)
            vertices.append((cx + r_in * c, cy + r_in * s, z))

    faces = []
    lvl = sides * 2
    for i in range(sides):
        j = (i + 1) % sides
        faces.append((i, j, j + lvl, i + lvl))
        faces.append((sides + j, sides + i, sides + i + lvl, sides + j + lvl))
        faces.append((i + lvl, j + lvl, sides + j + lvl, sides + i + lvl))
        faces.append((j, i, sides + i, sides + j))
    obj = mesh(name, vertices, faces, mat, (0, 0, 0), parent)
    if merge_name:
        obj["merge_name"] = merge_name
    return obj


def _arc_segment(name, cx, cy, z0, z1, r_in, r_out, ang0, ang1, mat, parent, steps=6, merge_name=None):
    """Build a closed solid curved LED segment between ang0 and ang1."""
    vertices = []
    for z in (z0, z1):
        for k in range(steps + 1):
            ang = ang0 + (ang1 - ang0) * (k / steps)
            vertices.append((cx + r_out * math.cos(ang), cy + r_out * math.sin(ang), z))
        for k in range(steps + 1):
            ang = ang0 + (ang1 - ang0) * (k / steps)
            vertices.append((cx + r_in * math.cos(ang), cy + r_in * math.sin(ang), z))

    n = steps + 1
    lvl = n * 2
    faces = []
    for k in range(steps):
        faces.append((k, k + 1, k + 1 + lvl, k + lvl))
        faces.append((n + k + 1, n + k, n + k + lvl, n + k + 1 + lvl))
        faces.append((k + lvl, k + 1 + lvl, n + k + 1 + lvl, n + k + lvl))
        faces.append((k + 1, k, n + k, n + k + 1))
    faces.append((0, lvl, n + lvl, n))
    faces.append((n - 1, 2 * n - 1, 2 * n - 1 + lvl, n - 1 + lvl))
    obj = mesh(name, vertices, faces, mat, (0, 0, 0), parent)
    if merge_name:
        obj["merge_name"] = merge_name
    return obj


def _perforated_deck(name, width, depth, cx, cy, r_hole, z0, z1, mat, parent, sides=32, merge_name=None):
    """Build a rectangular housing deck with a clean circular aperture hole at (cx, cy)."""
    hw, hd = width * 0.5, depth * 0.5
    vertices = []
    for z in (z0, z1):
        for i in range(sides):
            ang = i * math.tau / sides
            dx, dy = math.cos(ang), math.sin(ang)
            # Project ray from (cx, cy) in direction (dx, dy) onto outer rectangle [-hw, hw] x [-hd, hd]
            tx = ((hw - cx) / dx) if dx > 1e-6 else ((-hw - cx) / dx if dx < -1e-6 else 1e9)
            ty = ((hd - cy) / dy) if dy > 1e-6 else ((-hd - cy) / dy if dy < -1e-6 else 1e9)
            t = min(tx, ty)
            vertices.append((cx + t * dx, cy + t * dy, z))
        for i in range(sides):
            ang = i * math.tau / sides
            vertices.append((cx + r_hole * math.cos(ang), cy + r_hole * math.sin(ang), z))

    lvl = sides * 2
    faces = []
    for i in range(sides):
        j = (i + 1) % sides
        faces.append((i, j, j + lvl, i + lvl))
        faces.append((sides + j, sides + i, sides + i + lvl, sides + j + lvl))
        faces.append((i + lvl, j + lvl, sides + j + lvl, sides + i + lvl))
        faces.append((j, i, sides + i, sides + j))
    obj = mesh(name, vertices, faces, mat, (0, 0, 0), parent)
    if merge_name:
        obj["merge_name"] = merge_name
    return obj


def _nameplate_quad(name, cx, cy, z, width, height, mat, parent):
    """Create a recessed nameplate mesh with explicit 0..1 upright UVs."""
    hw, hh = width * 0.5, height * 0.5
    z0, z1 = z - 0.001, z + 0.001
    vertices = [
        (cx - hw, cy - hh, z0), (cx + hw, cy - hh, z0), (cx + hw, cy + hh, z0), (cx - hw, cy + hh, z0),
        (cx - hw, cy - hh, z1), (cx + hw, cy - hh, z1), (cx + hw, cy + hh, z1), (cx - hw, cy + hh, z1),
    ]
    faces = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    obj = mesh(name, vertices, faces, mat, (0, 0, 0), parent)
    uv_layer = obj.data.uv_layers.new(name="UVMap")
    top_uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for poly in obj.data.polygons:
        if poly.normal.z > 0.5:
            for idx, loop_idx in enumerate(poly.loop_indices):
                uv_layer.data[loop_idx].uv = top_uvs[idx]
        else:
            for loop_idx in poly.loop_indices:
                uv_layer.data[loop_idx].uv = (0.02, 0.02)
    obj["preserve_uvs"] = True
    return obj


def _compute_blade_strip():
    """Solve a clean 8-blade spiral shutter strip in pivot-local coords (pivot at origin, bore center at (-R_PIVOT, 0)).

    Leading edge is a pure circular arc of radius R_bore+0.0022 centered at the mapped open bore center,
    and trailing edge is tucked 5 deg under the neighboring blade so no outer/trailing edges are ever visible inside the bore.
    """
    a = math.radians(OPEN_DEG)
    cx = R_PIVOT * (1.0 - math.cos(a))
    cy = -R_PIVOT * math.sin(a)
    r_lead = R_BORE + 0.0022
    ang_c = math.atan2(-cy, -cx)

    pts_lead = []
    for step in range(50):
        ang = ang_c - math.radians(step * 2.2)
        x = cx + r_lead * math.cos(ang)
        y = cy + r_lead * math.sin(ang)
        if math.hypot(x, y) > R_BORE + 0.006:
            break
        pts_lead.append((x, y))

    rot_trail = math.radians(360.0 / NUM_BLADES + OVERLAP_DEG)
    ct, st = math.cos(rot_trail), math.sin(rot_trail)
    pts_trail = [(x * ct - y * st, x * st + y * ct) for x, y in pts_lead]

    # Convert both strips from bore-centered closed coords to pivot-local coords (pivot at (R_PIVOT, 0))
    lead_local = [(x - R_PIVOT, y) for x, y in pts_lead]
    trail_local = [(x - R_PIVOT, y) for x, y in pts_trail]
    return lead_local, trail_local


def _build_blade_mesh(name, lead_pts, trail_pts, mat, parent):
    """Build a smoothly ramped solid iris blade between leading and trailing arcs so all 8 blades weave symmetrically."""
    m = len(lead_pts)
    # Leading edge sits higher (z in [+0.0010, +0.0024]), trailing edge tucks cleanly underneath (z in [-0.0014, 0.0000]).
    z_lead_bot, z_lead_top = 0.0010, 0.0024
    z_trail_bot, z_trail_top = -0.0014, 0.0000

    # 4 vertex rings of length m: lead_bot, trail_bot, trail_top, lead_top
    vertices = (
        [(x, y, z_lead_bot) for x, y in lead_pts]
        + [(x, y, z_trail_bot) for x, y in trail_pts]
        + [(x, y, z_trail_top) for x, y in trail_pts]
        + [(x, y, z_lead_top) for x, y in lead_pts]
    )
    faces = []
    lb, tb, tt, lt = 0, m, 2 * m, 3 * m
    for k in range(m - 1):
        faces.append((lt + k, lt + k + 1, tt + k + 1, tt + k))      # top face
        faces.append((lb + k, tb + k, tb + k + 1, lb + k + 1))      # bottom face
        faces.append((lb + k, lb + k + 1, lt + k + 1, lt + k))      # leading visible edge
        faces.append((tb + k, tt + k, tt + k + 1, tb + k + 1))      # trailing hidden edge
    # Inner pinhole tip cap & outer collar rim cap
    faces.append((lb + 0, lt + 0, tt + 0, tb + 0))
    faces.append((lt + m - 1, lb + m - 1, tb + m - 1, tt + m - 1))

    obj = mesh(name, vertices, faces, mat, (0, 0, 0), parent)
    obj["merge_name"] = name
    return obj


def build(root):
    housing_mat = material("Sorting tube housing", "2F3438", 0.56, 0.35)
    collar_mat = material("Sorting tube collar", "1B1E21", 0.64, 0.25)
    blade_mat = material("Sorting tube blades", "585E63", 0.38, 0.85)
    throat_dark = material("Sorting tube throat", "070809", 0.96, 0.0)
    rim_accent = material("Sorting tube rim", "2ECC71", 0.25, 0.10, emission=1.75)
    pipe_accent = material("Sorting tube pipe accent", "228044", 0.45, 0.15)
    label_mat = material("Sorting tube label", "181B1D", 0.55, 0.15)

    # --- 1. Hollow Floor-to-Tabletop Pneumatic Pipe (z = -0.742 hangar floor .. +0.171 iris pocket) ---
    # Open cradle mounting collar around the pipe at z = 0.000..0.020 (hollow center so the shaft is completely open!)
    _hollow_ring("CradleCollar", BORE_CENTER_X, BORE_CENTER_Y, -0.002, 0.022, R_BORE + 0.004, 0.094, R_BORE + 0.004, 0.092, housing_mat, root, sides=28, merge_name="Housing")
    _hollow_ring("CradleGasket", BORE_CENTER_X, BORE_CENTER_Y, 0.022, 0.028, R_BORE + 0.004, 0.090, R_BORE + 0.004, 0.090, collar_mat, root, sides=28, merge_name="Collar")

    # Continuous hollow inner pipe wall from iris pocket down to the concrete hangar floor (z = -0.740 .. +0.171)
    _hollow_ring("HollowPipeLiner", BORE_CENTER_X, BORE_CENTER_Y, -0.740, 0.171, R_BORE - 0.002, R_BORE + 0.006, R_BORE - 0.002, R_BORE + 0.006, collar_mat, root, sides=32, merge_name="Collar")
    # Internal pneumatic baffle ribs spaced down the hollow shaft
    for bz in (0.125, 0.035, -0.10, -0.26, -0.44, -0.60):
        _hollow_ring(f"ThroatBaffle_{bz:.2f}", BORE_CENTER_X, BORE_CENTER_Y, bz, bz + 0.007, R_BORE - 0.005, R_BORE - 0.001, R_BORE - 0.005, R_BORE - 0.001, collar_mat, root, sides=28, merge_name="Collar")
    # Pitch-black abyss cap at the very bottom (floor level z = -0.738)
    throat_core = cylinder("ThroatCore", (BORE_CENTER_X, BORE_CENTER_Y, -0.738), R_BORE - 0.001, 0.008, throat_dark, root, sides=28)
    throat_core["merge_name"] = "Throat"

    # Outer steel structural pipe sleeve visible beneath the workbench (z = -0.722 .. +0.164)
    _hollow_ring("OuterPipeSleeve", BORE_CENTER_X, BORE_CENTER_Y, -0.722, 0.164, R_BORE + 0.006, R_BORE + 0.010, R_BORE + 0.006, R_BORE + 0.010, housing_mat, root, sides=32, merge_name="Housing")
    # Coupling rings along the vertical drop pipe
    for cz in (-0.26, -0.52):
        _hollow_ring(f"PipeCoupling_{cz:.2f}", BORE_CENTER_X, BORE_CENTER_Y, cz - 0.014, cz + 0.014, R_BORE + 0.009, R_BORE + 0.015, R_BORE + 0.009, R_BORE + 0.015, collar_mat, root, sides=28, merge_name="Collar")

    # Color-coded safety enamel identification sleeve right beneath the workbench cradle
    pipe_band = _hollow_ring(
        "PipeAccent", BORE_CENTER_X, BORE_CENTER_Y,
        -0.130, -0.055, R_BORE + 0.009, R_BORE + 0.014, R_BORE + 0.009, R_BORE + 0.014,
        pipe_accent, root, sides=28, merge_name="PipeAccent",
    )
    pipe_band["merge_name"] = "PipeAccent"

    # Heavy bolted floor flange anchored flush on the concrete floor (z = -0.742)
    _hollow_ring("FloorGasket", BORE_CENTER_X, BORE_CENTER_Y, -0.742, -0.735, R_BORE + 0.006, 0.112, R_BORE + 0.006, 0.112, collar_mat, root, sides=28, merge_name="Collar")
    _hollow_ring("FloorFlange", BORE_CENTER_X, BORE_CENTER_Y, -0.735, -0.716, R_BORE + 0.006, 0.106, R_BORE + 0.006, 0.092, housing_mat, root, sides=28, merge_name="Housing")
    for ang_deg in (45.0, 135.0, 225.0, 315.0):
        ang = math.radians(ang_deg)
        fx = BORE_CENTER_X + 0.095 * math.cos(ang)
        fy = BORE_CENTER_Y + 0.095 * math.sin(ang)
        f_bolt = cylinder(f"FloorBolt_{ang_deg:.0f}", (fx, fy, -0.715), 0.0055, 0.007, collar_mat, root, sides=6)
        f_bolt["merge_name"] = "Collar"

    # --- 2. Recessed Tabletop Console Housing (z = 0.148 .. 0.180) ---
    _perforated_deck("DeckSkirt", 0.244, 0.344, BORE_CENTER_X, BORE_CENTER_Y, R_BORE, 0.148, 0.166, collar_mat, root, sides=32, merge_name="Collar")
    # Flush outer bezel lip overlapping the countertop cutout bevel so no gaps appear around the bay
    _perforated_deck("TopBezelLip", 0.264, 0.366, BORE_CENTER_X, BORE_CENTER_Y, R_BORE, 0.166, 0.172, housing_mat, root, sides=32, merge_name="Housing")
    _perforated_deck("TopDeckPlate", 0.249, 0.348, BORE_CENTER_X, BORE_CENTER_Y, R_BORE, 0.168, 0.180, housing_mat, root, sides=32, merge_name="Housing")

    # Corner deck mounting screws
    for bx in (-0.110, 0.110):
        for by in (-0.160, 0.160):
            s = cylinder(f"DeckBolt_{bx:.2f}_{by:.2f}", (bx, by, 0.181), 0.0045, 0.004, collar_mat, root, sides=6)
            s["merge_name"] = "Collar"

    # --- 3. Header Nameplate Assembly (top / -Z edge toward organizer tray) ---
    plaque_frame = box("NameplateFrame", (0.0, 0.134, 0.182), (0.214, 0.052, 0.006), collar_mat, root, bevel=0.002)
    plaque_frame["merge_name"] = "Collar"
    for rx in (-0.098, 0.098):
        for ry in (0.114, 0.154):
            riv = cylinder(f"PlaqueRivet_{rx:.2f}_{ry:.2f}", (rx, ry, 0.1855), 0.0028, 0.002, housing_mat, root, sides=6)
            riv["merge_name"] = "Housing"
    _nameplate_quad("Nameplate", 0.0, 0.134, 0.1856, 0.194, 0.044, label_mat, root)

    # --- 4. Circular Bore Collar, Blade Pocket & Deep Throat ---
    # Lower shelf beneath iris blades (z = 0.166 .. 0.1715)
    _hollow_ring("BladePocketFloor", BORE_CENTER_X, BORE_CENTER_Y, 0.166, 0.1715, R_BORE, 0.118, R_BORE, 0.118, collar_mat, root, sides=32, merge_name="Collar")
    # Outer wall enclosing the 8-blade pocket (z = 0.171 .. 0.188)
    _hollow_ring("BladePocketWall", BORE_CENTER_X, BORE_CENTER_Y, 0.171, 0.188, 0.1155, 0.119, 0.1155, 0.119, housing_mat, root, sides=32, merge_name="Housing")
    # Overhanging machined top bezel lip above the blades (z = 0.181 .. 0.190)
    _hollow_ring("CollarTopBezel", BORE_CENTER_X, BORE_CENTER_Y, 0.181, 0.190, R_BORE, 0.119, R_BORE + 0.003, 0.114, housing_mat, root, sides=32, merge_name="Housing")

    # 4 Diagonal bolted clamping lugs (45, 135, 225, 315 deg)
    for k, deg in enumerate((45.0, 135.0, 225.0, 315.0)):
        ang = math.radians(deg)
        lx = BORE_CENTER_X + 0.113 * math.cos(ang)
        ly = BORE_CENTER_Y + 0.113 * math.sin(ang)
        lug = box(f"ClampLug_{k}", (lx, ly, 0.184), (0.028, 0.020, 0.010), housing_mat, root, bevel=0.002, rotation=(0, 0, ang))
        lug["merge_name"] = "Housing"
        bx_p = BORE_CENTER_X + 0.119 * math.cos(ang)
        by_p = BORE_CENTER_Y + 0.119 * math.sin(ang)
        bolt = cylinder(f"ClampBolt_{k}", (bx_p, by_p, 0.1895), 0.0048, 0.004, collar_mat, root, sides=6)
        bolt["merge_name"] = "Collar"

    # Top alignment bracket + LED pip (90 deg, pointing at nameplate)
    top_tab = box("TopAlignmentTab", (BORE_CENTER_X, BORE_CENTER_Y + 0.112, 0.186), (0.018, 0.022, 0.010), housing_mat, root, bevel=0.002)
    top_tab["merge_name"] = "Housing"
    top_pip = box("TopLedPip", (BORE_CENTER_X, BORE_CENTER_Y + 0.112, 0.192), (0.008, 0.012, 0.003), rim_accent, root, bevel=0.001)
    top_pip["merge_name"] = "RimOutline"

    # 8 Segmented Glowing LED Arc Bars around the collar bevel
    for s in range(8):
        center_deg = s * 45.0 + 22.5
        a0 = math.radians(center_deg - 15.0)
        a1 = math.radians(center_deg + 15.0)
        _arc_segment(
            f"LedSegment_{s}", BORE_CENTER_X, BORE_CENTER_Y,
            0.1885, 0.1922, 0.074, 0.082, a0, a1,
            rim_accent, root, steps=5, merge_name="RimOutline",
        )

    # --- 5. Front Ventilation Louvers & Diagnostic LEDs (player-facing edge) ---
    for side, sx in (("Left", -0.072), ("Right", 0.072)):
        recess = box(f"VentRecess_{side}", (sx, -0.154, 0.178), (0.064, 0.022, 0.005), collar_mat, root, bevel=0.001)
        recess["merge_name"] = "Collar"
        for l_idx, ly_off in enumerate((-0.006, 0.0, 0.006)):
            slat = box(f"VentSlat_{side}_{l_idx}", (sx, -0.154 + ly_off, 0.181), (0.056, 0.0025, 0.002), housing_mat, root, bevel=0.0005)
            slat["merge_name"] = "Housing"

    diag_pad = box("DiagPad", (0.0, -0.154, 0.179), (0.044, 0.020, 0.004), collar_mat, root, bevel=0.001)
    diag_pad["merge_name"] = "Collar"
    for d_idx, dx in enumerate((-0.011, 0.011)):
        d_led = box(f"DiagLed_{d_idx}", (dx, -0.154, 0.1815), (0.009, 0.005, 0.002), rim_accent, root, bevel=0.0005)
        d_led["merge_name"] = "RimOutline"

    # --- 6. Mechanical 8-Blade Woven Spiral Iris Diaphragm + NLA "IrisOpen" Animation ---
    lead_pts, trail_pts = _compute_blade_strip()
    open_rad = math.radians(-OPEN_DEG)
    for i in range(NUM_BLADES):
        theta = i * math.tau / NUM_BLADES
        px = BORE_CENTER_X + R_PIVOT * math.cos(theta)
        py = BORE_CENTER_Y + R_PIVOT * math.sin(theta)
        pivot = empty(f"IrisPivot_{i}", (px, py, 0.1755), root)
        _build_blade_mesh(f"IrisBlade_{i}", lead_pts, trail_pts, blade_mat, pivot)

        # Frame 1: Closed 8-blade spiral shutter; Frame 10 (0.30s @ 30fps): Fully Open behind collar
        pivot.rotation_euler.z = theta
        pivot.keyframe_insert(data_path="rotation_euler", frame=1)
        pivot.rotation_euler.z = theta + open_rad
        pivot.keyframe_insert(data_path="rotation_euler", frame=10)

        anim = pivot.animation_data
        act = anim.action
        track = anim.nla_tracks.new()
        track.name = "IrisOpen"
        track.strips.new(act.name, 1, act)
        anim.action = None

    bpy.context.scene.frame_end = 10


build_asset(source, build, animation_mode="NLA_TRACKS")
