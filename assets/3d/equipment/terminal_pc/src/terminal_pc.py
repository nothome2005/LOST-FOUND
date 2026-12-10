"""Generate the detailed retro-industrial shift terminal PC workstation in Blender."""

import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, empty, material, mesh, tube


def _curved_crt_screen(name, pos, width, height, bulge, mat, parent, cols=10, rows=8):
    """Build a gently convex CRT glass surface with exact [0, 1] UVs facing +Y."""
    vertices = []
    uvs = []
    for r in range(rows + 1):
        v = r / rows
        nz = (v - 0.5) * 2.0
        z = (v - 0.5) * height
        for c in range(cols + 1):
            u = c / cols
            nx = (u - 0.5) * 2.0
            # Note: +X in Blender maps to left side when viewed from +Y, so u=0 at +width/2.
            x = (0.5 - u) * width
            curve = max(0.0, 1.0 - 0.42 * (nx * nx) - 0.42 * (nz * nz))
            y = bulge * curve
            vertices.append((x, y, z))
            uvs.append((u, v))

    faces = []
    stride = cols + 1
    for r in range(rows):
        for c in range(cols):
            a = r * stride + c
            b = a + 1
            d = a + stride
            e = d + 1
            faces.append((a, b, e, d))

    obj = mesh(name, vertices, faces, mat, pos, parent)
    uv_layer = obj.data.uv_layers.new(name="UVMap")
    for poly in obj.data.polygons:
        poly.use_smooth = True
        for loop_idx in poly.loop_indices:
            vert_idx = obj.data.loops[loop_idx].vertex_index
            uv_layer.data[loop_idx].uv = uvs[vert_idx]
    obj["preserve_uvs"] = True
    return obj


def _keycap_strip(name, pos, width, depth, height, count, mat, parent, gap=0.0025):
    """Create a row of individual sculpted keycaps cleanly."""
    key_w = (width - gap * (count - 1)) / count
    start_x = width * 0.5 - key_w * 0.5
    for i in range(count):
        kx = pos[0] + start_x - i * (key_w + gap)
        box(f"{name}_{i}", (kx, pos[1], pos[2]), (key_w, depth, height), mat, parent, bevel=0.0018)


def _build_terminal_pc(root):
    # Materials named to bind cleanly to shared PBR materials in terminal_pc.glb.import
    laminate = material("Workbench laminate", "856442", 0.62, 0.05)
    steel_dark = material("Workbench coated steel", "364042", 0.58, 0.25)
    steel = material("equipment_steel", "9C9A90", 0.42, 0.48)
    ceramic = material("equipment_ceramic", "C9C1AE", 0.52, 0.06)
    bakelite = material("equipment_bakelite", "2A2A27", 0.56, 0.08)
    rubber = material("equipment_rubber", "222423", 0.85, 0.02)
    ochre = material("equipment_ochre", "D89432", 0.48, 0.08)
    power_led = material("TerminalPowerLED", "36E67A", 0.25, 0.0, emission=1.8)
    activity_led = material("TerminalActivityLED", "FF9C2E", 0.25, 0.0, emission=1.5)
    sticky_note = material("TerminalStickyNote", "F2D268", 0.85, 0.0)
    screen_mat = material("TerminalScreen", "060708", 0.05, 0.12, emission=0.0, coat=1.0)

    desk_w = 1.36
    desk_d = 0.70
    desk_top_z = 0.765

    # 1. Industrial steel-framed workstation desk
    for sx in (-1, 1):
        lx = sx * (desk_w * 0.5 - 0.085)
        for sy in (-1, 1):
            ly = sy * (desk_d * 0.5 - 0.075)
            box("DeskLeg", (lx, ly, 0.372), (0.056, 0.056, 0.716), steel_dark, root, bevel=0.005)
            box("DeskFoot", (lx, ly, 0.015), (0.096, 0.096, 0.030), rubber, root, bevel=0.005)
        box("DeskSideBrace", (lx, 0.0, 0.19), (0.042, desk_d - 0.15, 0.048), steel_dark, root, bevel=0.004)
        box("DeskTopRail", (lx, 0.0, 0.702), (0.044, desk_d - 0.15, 0.052), steel_dark, root, bevel=0.004)

    box("DeskRearCross", (0.0, -desk_d * 0.5 + 0.075, 0.19), (desk_w - 0.17, 0.044, 0.048), steel_dark, root, bevel=0.004)
    box("DeskRearApron", (0.0, -desk_d * 0.5 + 0.075, 0.702), (desk_w - 0.17, 0.044, 0.052), steel_dark, root, bevel=0.004)
    box("DeskModesty", (0.0, -desk_d * 0.5 + 0.095, 0.505), (desk_w - 0.22, 0.020, 0.35), steel_dark, root, bevel=0.004)
    for rz in (0.40, 0.505, 0.61):
        box("ModestyRib", (0.0, -desk_d * 0.5 + 0.106, rz), (desk_w - 0.28, 0.010, 0.018), steel_dark, root, bevel=0.002)

    # Laminated desktop (top surface precisely at Z = 0.765)
    box("DeskTop", (0.0, 0.0, desk_top_z - 0.021), (desk_w, desk_d, 0.042), laminate, root, bevel=0.008)
    box("DeskEdgeLip", (0.0, desk_d * 0.5 - 0.004, desk_top_z - 0.021), (desk_w - 0.012, 0.010, 0.036), rubber, root, bevel=0.003)

    # Desk cable grommet behind monitor
    cylinder("CableGrommetRim", (-0.06, -0.265, desk_top_z + 0.002), 0.032, 0.006, rubber, root, sides=16)
    cylinder("CableGrommetHole", (-0.06, -0.265, desk_top_z + 0.001), 0.020, 0.007, bakelite, root, sides=14)

    # Stitched rubber desk pad under keyboard & mouse
    box("DeskMat", (-0.06, 0.155, desk_top_z + 0.002), (0.68, 0.30, 0.004), rubber, root, bevel=0.002)

    # Under-desk steel document drawer on the right side (X < 0)
    drawer = empty("DeskDrawer", (-0.37, 0.04, 0.642), root)
    box("DrawerHousing", (0.0, -0.02, 0.01), (0.39, 0.50, 0.145), steel_dark, drawer, bevel=0.005)
    box("DrawerFront", (0.0, 0.236, 0.01), (0.37, 0.022, 0.125), steel_dark, drawer, bevel=0.004)
    tube("DrawerPull", [(-0.065, 0.246, 0.020), (-0.055, 0.272, 0.020), (0.055, 0.272, 0.020), (0.065, 0.246, 0.020)], 0.008, steel, drawer, sides=8)
    box("DrawerTag", (0.0, 0.248, -0.022), (0.085, 0.005, 0.026), ochre, drawer, bevel=0.001)

    # 2. Under-desk Retro Mini-Tower PC on raised steel sled (Left side, X > 0)
    tower = empty("PCTower", (0.41, -0.02, 0.0), root)
    box("TowerSledBase", (0.0, 0.0, 0.036), (0.24, 0.46, 0.022), steel_dark, tower, bevel=0.004)
    for sx in (-0.095, 0.095):
        for sy in (-0.19, 0.19):
            box("TowerSledFoot", (sx, sy, 0.014), (0.042, 0.052, 0.028), rubber, tower, bevel=0.004)
    box("TowerCase", (0.0, 0.0, 0.262), (0.205, 0.44, 0.43), ceramic, tower, bevel=0.012)
    box("TowerFrontBezel", (0.0, 0.222, 0.262), (0.192, 0.016, 0.412), ceramic, tower, bevel=0.006)

    # Lower intake louvers
    for i in range(6):
        lz = 0.086 + i * 0.018
        box("TowerVent", (0.0, 0.230, lz), (0.156, 0.008, 0.008), bakelite, tower, bevel=0.001)

    # 5.25" Drive bay
    box("Drive525Bezel", (0.0, 0.231, 0.415), (0.152, 0.012, 0.044), bakelite, tower, bevel=0.003)
    box("Drive525Slot", (0.0, 0.237, 0.415), (0.128, 0.006, 0.008), rubber, tower, bevel=0.001)
    box("Drive525Latch", (0.015, 0.239, 0.415), (0.022, 0.008, 0.018), ochre, tower, bevel=0.002)

    # 3.5" Floppy drive bay
    box("Drive35Bezel", (0.0, 0.231, 0.358), (0.118, 0.012, 0.028), bakelite, tower, bevel=0.003)
    box("Drive35Slot", (0.0, 0.237, 0.360), (0.094, 0.006, 0.006), rubber, tower, bevel=0.001)
    box("Drive35Eject", (-0.036, 0.238, 0.351), (0.016, 0.008, 0.008), steel, tower, bevel=0.001)
    box("Drive35LED", (0.042, 0.238, 0.351), (0.008, 0.006, 0.005), activity_led, tower, bevel=0.001)

    # Front control strip (Power, Reset, Turbo LED, Keylock, MHz window)
    box("ControlStrip", (0.0, 0.230, 0.272), (0.156, 0.010, 0.072), bakelite, tower, bevel=0.003)
    box("PowerButton", (0.050, 0.236, 0.282), (0.024, 0.012, 0.022), ochre, tower, bevel=0.002)
    box("ResetButton", (0.014, 0.236, 0.282), (0.014, 0.010, 0.014), steel, tower, bevel=0.002)
    cylinder("Keylock", (-0.056, 0.236, 0.282), 0.008, 0.010, steel, tower, axis="Y", sides=10)
    box("MHzWindow", (-0.020, 0.236, 0.252), (0.038, 0.006, 0.020), rubber, tower, bevel=0.001)
    box("PowerLED", (0.052, 0.236, 0.252), (0.010, 0.006, 0.007), power_led, tower, bevel=0.001)
    box("HDDLED", (0.030, 0.236, 0.252), (0.010, 0.006, 0.007), activity_led, tower, bevel=0.001)
    box("TowerBadge", (-0.048, 0.231, 0.214), (0.056, 0.005, 0.018), steel, tower, bevel=0.001)

    # Rear fan grille & I/O plate
    cylinder("RearFanGrille", (0.0, -0.221, 0.36), 0.046, 0.008, bakelite, tower, axis="Y", sides=16)
    box("RearIOPlate", (0.02, -0.221, 0.19), (0.14, 0.008, 0.18), steel_dark, tower, bevel=0.002)

    # 3. CRT Monitor (centered at X=0.0, Y=-0.135, Z=0.765)
    mon_base = empty("Monitor", (0.0, -0.135, desk_top_z), root)
    box("StandBase", (0.0, 0.0, 0.012), (0.28, 0.26, 0.022), ceramic, mon_base, bevel=0.006)
    box("StandFootPad", (0.0, 0.0, 0.002), (0.27, 0.25, 0.004), rubber, mon_base, bevel=0.002)
    cylinder("TiltNeck", (0.0, -0.01, 0.042), 0.085, 0.046, bakelite, mon_base, sides=18, upper=0.072)

    crt = empty("CRTBody", (0.0, 0.0, 0.062), mon_base)
    crt.rotation_euler.x = math.radians(-3.5)  # Gentle upward tilt toward standing operator

    # Stepped CRT housing
    box("MonitorFrontHood", (0.0, 0.082, 0.188), (0.43, 0.20, 0.375), ceramic, crt, bevel=0.016)
    box("MonitorMidBody", (0.0, -0.065, 0.190), (0.35, 0.16, 0.305), ceramic, crt, bevel=0.014)
    box("MonitorRearCap", (0.0, -0.165, 0.190), (0.22, 0.075, 0.21), ceramic, crt, bevel=0.012)

    # Top cooling vents
    for i in range(7):
        vy = -0.01 + i * 0.022
        box("TopVent", (0.0, vy, 0.374), (0.28, 0.009, 0.008), bakelite, crt, bevel=0.001)

    # Recessed dark bakelite screen surround (4-frame border creating genuine screen depth)
    bezel_y = 0.184
    screen_w = 0.334
    screen_h = 0.256
    screen_z = 0.205
    box("BezelBacking", (0.0, bezel_y - 0.012, screen_z), (0.39, 0.014, 0.31), bakelite, crt, bevel=0.004)
    # Top/bottom/left/right inner bezel lips
    box("BezelTop", (0.0, bezel_y, screen_z + screen_h * 0.5 + 0.016), (0.396, 0.024, 0.032), bakelite, crt, bevel=0.005)
    box("BezelBottom", (0.0, bezel_y, screen_z - screen_h * 0.5 - 0.016), (0.396, 0.024, 0.032), bakelite, crt, bevel=0.005)
    box("BezelLeft", (screen_w * 0.5 + 0.016, bezel_y, screen_z), (0.032, 0.024, screen_h + 0.010), bakelite, crt, bevel=0.005)
    box("BezelRight", (-screen_w * 0.5 - 0.016, bezel_y, screen_z), (0.032, 0.024, screen_h + 0.010), bakelite, crt, bevel=0.005)

    # Dedicated UV-preserved curved CRT glass screen
    _curved_crt_screen(
        "MonitorMesh",
        (0.0, bezel_y - 0.002, screen_z),
        screen_w,
        screen_h,
        0.011,
        screen_mat,
        crt,
    )

    # Chin panel controls (Nameplate, Brightness/Contrast dials, Power switch & LED)
    box("MonitorNameplate", (0.115, 0.186, 0.034), (0.105, 0.006, 0.022), steel, crt, bevel=0.001)
    cylinder("ContrastKnob", (-0.068, 0.188, 0.034), 0.011, 0.012, bakelite, crt, axis="Y", sides=12)
    cylinder("BrightnessKnob", (-0.098, 0.188, 0.034), 0.011, 0.012, bakelite, crt, axis="Y", sides=12)
    box("MonitorPowerBtn", (-0.145, 0.188, 0.034), (0.022, 0.012, 0.018), ochre, crt, bevel=0.002)
    box("MonitorPowerLED", (-0.172, 0.187, 0.034), (0.009, 0.006, 0.007), power_led, crt, bevel=0.001)

    # Sticky note on right cheek of monitor bezel
    box("MonitorStickyNote", (-0.194, 0.188, 0.165), (0.056, 0.003, 0.056), sticky_note, crt, bevel=0.0005, rotation=(0.0, 0.08, 0.0))

    # 4. Mechanical Retro Keyboard (centered slightly left of mouse on DeskMat)
    kb = empty("Keyboard", (0.04, 0.160, desk_top_z + 0.014), root)
    kb.rotation_euler.x = math.radians(6.5)  # Tilted toward operator (+Y front lower, -Y rear higher)
    box("KeyboardChassis", (0.0, 0.0, 0.0), (0.415, 0.168, 0.020), ceramic, kb, bevel=0.005)
    box("KeyboardRearFoot", (0.0, -0.062, -0.011), (0.37, 0.026, 0.010), bakelite, kb, bevel=0.002)
    box("KeyboardWell", (0.0, 0.002, 0.010), (0.392, 0.142, 0.005), bakelite, kb, bevel=0.002)

    # Sculpted keycaps (F-row, Main block, Spacebar, Numpad, Esc & Enter accents)
    box("KeyEsc", (0.176, -0.050, 0.015), (0.019, 0.015, 0.010), ochre, kb, bevel=0.0018)
    _keycap_strip("FKeysA", (0.112, -0.050, 0.015), 0.084, 0.015, 0.010, 4, ceramic, kb)
    _keycap_strip("FKeysB", (0.016, -0.050, 0.015), 0.084, 0.015, 0.010, 4, ceramic, kb)
    _keycap_strip("FKeysC", (-0.080, -0.050, 0.015), 0.084, 0.015, 0.010, 4, ceramic, kb)

    # Alphanumeric rows
    _keycap_strip("NumRow", (0.052, -0.024, 0.015), 0.264, 0.016, 0.010, 13, ceramic, kb)
    _keycap_strip("TopRow", (0.052, -0.004, 0.015), 0.264, 0.016, 0.010, 13, ceramic, kb)
    _keycap_strip("HomeRow", (0.062, 0.016, 0.015), 0.242, 0.016, 0.010, 12, ceramic, kb)
    box("KeyEnter", (-0.072, 0.016, 0.015), (0.028, 0.016, 0.010), ochre, kb, bevel=0.0018)
    _keycap_strip("BotRow", (0.052, 0.036, 0.015), 0.264, 0.016, 0.010, 12, ceramic, kb)

    # Spacebar & bottom modifiers
    _keycap_strip("ModLeft", (0.156, 0.056, 0.015), 0.056, 0.016, 0.010, 3, bakelite, kb)
    box("Spacebar", (0.054, 0.056, 0.015), (0.128, 0.016, 0.010), ceramic, kb, bevel=0.002)
    _keycap_strip("ModRight", (-0.044, 0.056, 0.015), 0.056, 0.016, 0.010, 3, bakelite, kb)

    # Numpad cluster & LEDs on right side of keyboard
    box("KbLedPlate", (-0.152, -0.050, 0.013), (0.068, 0.014, 0.004), bakelite, kb, bevel=0.001)
    for lx in (-0.172, -0.152, -0.132):
        box("KbLed", (lx, -0.050, 0.016), (0.007, 0.005, 0.004), power_led, kb, bevel=0.0005)
    for r_idx, ry in enumerate((-0.024, -0.004, 0.016, 0.036, 0.056)):
        _keycap_strip(f"Numpad_{r_idx}", (-0.152, ry, 0.015), 0.072, 0.016, 0.010, 4, ceramic if r_idx < 4 else bakelite, kb)

    # 5. Retro 3-Button Mouse (Right side of DeskMat, X < 0; buttons face -Y toward cable)
    mouse = empty("Mouse", (-0.26, 0.165, desk_top_z + 0.014), root)
    box("MouseShell", (0.0, 0.0, 0.0), (0.064, 0.106, 0.024), ceramic, mouse, bevel=0.009)
    box("MouseBackHump", (0.0, 0.016, 0.005), (0.060, 0.062, 0.018), ceramic, mouse, bevel=0.008)
    for bx in (0.018, 0.0, -0.018):
        box("MouseButton", (bx, -0.028, 0.012), (0.015, 0.034, 0.005), bakelite if bx == 0.0 else ceramic, mouse, bevel=0.0015)

    # 6. Cables routing cleanly into grommet and down to PC tower
    tube("KeyboardCable", [(0.04, 0.072, desk_top_z + 0.010), (0.02, -0.04, desk_top_z + 0.006), (-0.04, -0.22, desk_top_z + 0.006), (-0.06, -0.265, desk_top_z - 0.01)], 0.0045, rubber, root, sides=6)
    tube("MouseCable", [(-0.26, 0.112, desk_top_z + 0.008), (-0.23, -0.06, desk_top_z + 0.005), (-0.12, -0.22, desk_top_z + 0.005), (-0.06, -0.265, desk_top_z - 0.01)], 0.0038, rubber, root, sides=6)
    tube("MonitorCable", [(-0.04, -0.32, desk_top_z + 0.14), (-0.06, -0.34, desk_top_z + 0.05), (-0.06, -0.265, desk_top_z - 0.02)], 0.007, rubber, root, sides=6)
    tube("TowerTrunkCable", [(-0.06, -0.265, desk_top_z - 0.02), (0.12, -0.275, 0.56), (0.34, -0.27, 0.36), (0.41, -0.24, 0.24)], 0.009, rubber, root, sides=6)

    empty("TerminalView", (0.0, 0.55, 1.05), root)


build_asset(source, _build_terminal_pc)
