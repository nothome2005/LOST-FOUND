"""Generate detailed gas_cylinder.glb and gas_cylinder_red.glb props in Blender."""

import math
from pathlib import Path
import sys

import bpy

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, empty, material, mesh, tube


def _smooth(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def _revolve_profile(name, profile, sides, mat, parent, pos=(0, 0, 0)):
    """Build a closed revolved shell from [(radius, z), ...] rings, bottom-to-top."""
    vertices = [(0.0, 0.0, profile[0][1])]
    for r, z in profile:
        for i in range(sides):
            ang = i * math.tau / sides
            vertices.append((r * math.cos(ang), r * math.sin(ang), z))
    vertices.append((0.0, 0.0, profile[-1][1]))

    faces = []
    # Bottom cap
    for i in range(sides):
        j = (i + 1) % sides
        faces.append((0, 1 + j, 1 + i))
    # Ring quads
    for ring_idx in range(len(profile) - 1):
        row0 = 1 + ring_idx * sides
        row1 = 1 + (ring_idx + 1) * sides
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((row0 + i, row0 + j, row1 + j, row1 + i))
    # Top cap
    top_row = 1 + (len(profile) - 1) * sides
    top_center = len(vertices) - 1
    for i in range(sides):
        j = (i + 1) % sides
        faces.append((top_row + i, top_row + j, top_center))

    obj = mesh(name, vertices, faces, mat, pos, parent)
    # Keep flat end caps unsmoothed while smoothing the spun tank walls and dome.
    for idx, poly in enumerate(obj.data.polygons):
        poly.use_smooth = idx >= sides and idx < len(obj.data.polygons) - sides
    return obj


def _curved_decal(name, radius, z0, z1, angle_center, angle_span, mat, parent, cols=16, rows=6):
    """Build a curved decal grid clinging flush to a vertical cylinder with clean 0..1 UVs."""
    vertices = []
    uvs = []
    for r_i in range(rows + 1):
        v = r_i / rows
        z = z0 + (z1 - z0) * v
        for c_i in range(cols + 1):
            u = c_i / cols
            ang = angle_center + (u - 0.5) * angle_span
            vertices.append((radius * math.cos(ang), radius * math.sin(ang), z))
            uvs.append((u, v))

    faces = []
    stride = cols + 1
    for r_i in range(rows):
        for c_i in range(cols):
            bl = r_i * stride + c_i
            br = bl + 1
            tl = (r_i + 1) * stride + c_i
            tr = tl + 1
            faces.append((bl, br, tr, tl))

    obj = mesh(name, vertices, faces, mat, (0, 0, 0), parent)
    uv_layer = obj.data.uv_layers.new(name="UVMap")
    for poly in obj.data.polygons:
        poly.use_smooth = True
        for loop_idx, vert_idx in zip(poly.loop_indices, poly.vertices):
            uv_layer.data[loop_idx].uv = uvs[vert_idx]
    obj["preserve_uvs"] = True
    return obj


def _uv_disc_neg_y(name, center, radius, mat, parent, segments=28):
    """Build a circular dial disc facing -Y with radial UVs (U right, V up)."""
    vertices = [(0.0, 0.0, 0.0)]
    uvs = [(0.5, 0.5)]
    for i in range(segments):
        ang = i * math.tau / segments
        ca, sa = math.cos(ang), math.sin(ang)
        vertices.append((radius * ca, 0.0, radius * sa))
        uvs.append((0.5 + 0.5 * ca, 0.5 + 0.5 * sa))

    faces = [(0, 1 + i, 1 + (i + 1) % segments) for i in range(segments)]
    obj = mesh(name, vertices, faces, mat, center, parent)
    uv_layer = obj.data.uv_layers.new(name="UVMap")
    for poly in obj.data.polygons:
        for loop_idx, vert_idx in zip(poly.loop_indices, poly.vertices):
            uv_layer.data[loop_idx].uv = uvs[vert_idx]
    obj["preserve_uvs"] = True
    return obj


def _add_pressure_gauge(parent, name, stem_start, gauge_pos, tilt_euler, brass_mat, dark_mat, dial_mat):
    _smooth(tube(f"{name}Stem", [stem_start, gauge_pos], .009, brass_mat, parent, sides=12))
    g = empty(name, gauge_pos, parent)
    g.rotation_euler = tilt_euler
    _smooth(cylinder(f"{name}Case", (0, .004, 0), .042, .028, brass_mat, g, axis="Y", sides=28))
    _smooth(cylinder(f"{name}Bezel", (0, -.011, 0), .044, .011, dark_mat, g, axis="Y", sides=28))
    _uv_disc_neg_y(f"{name}Dial", (0, -.0175, 0), .038, dial_mat, g, segments=28)


def _build_gas_cylinder(root, *, is_red):
    steel_dark = material("Powder-coated steel", "4B5153", .52, .62)
    steel = material("Galvanized steel", "8E9492", .44, .68)
    brass = material("Brass aged", "B59142", .32, .85)
    body = material("Gas paint red" if is_red else "Gas paint grey",
                    "B03828" if is_red else "8C908E", .48, .58)
    decal_mat = material("Gas decal red" if is_red else "Gas decal grey", "EAE6DC", .58, .02)
    dial_mat = material("Gas gauge dial", "EAE5D8", .12, .05)
    hose_red = material("Safety red hose", "8F221C", .62, .05)

    # Heavy beveled steel square base with recessed collar and 4 corner anchor bolts.
    box("BasePlate", (0, 0, .031), (.44, .44, .062), steel_dark, root, .012)
    _smooth(cylinder("BaseCollar", (0, 0, .072), .218, .032, steel_dark, root, upper=.210, sides=48))
    for bx in (-.165, .165):
        for by in (-.165, .165):
            _smooth(cylinder("Washer", (bx, by, .064), .020, .005, steel, root, sides=14))
            cylinder("BaseBolt", (bx, by, .072), .012, .014, steel, root, sides=6)

    # Seamless 48-sided spun steel tank + domed elliptical shoulder profile.
    profile = [
        (.210, .084),
        (.206, .105),
        (.205, .860),
    ]
    shoulder_steps = 12
    for step in range(1, shoulder_steps + 1):
        t = step / shoulder_steps
        ang = t * (math.pi * 0.5)
        r = .056 + (.205 - .056) * math.cos(ang)
        z = .860 + .245 * math.sin(ang)
        profile.append((r, z))
    profile.append((.056, 1.125))
    _revolve_profile("TankBody", profile, 48, body, root)

    # Raised painted circumferential rolled weld bands.
    for z in (.255, .855):
        _smooth(cylinder("WeldBand", (0, 0, z), .211, .025, body, root, upper=.211, sides=48))
        _smooth(cylinder("WeldBead", (0, 0, z), .212, .010, body, root, upper=.212, sides=48))

    # Turned steel neck boss & brass hex packing nut.
    _smooth(cylinder("NeckCollar", (0, 0, 1.135), .064, .048, steel, root, upper=.058, sides=32))
    cylinder("BrassNut", (0, 0, 1.174), .042, .034, brass, root, sides=6)

    # Aged brass regulator/valve manifold block.
    box("ValveBlock", (0, 0, 1.242), (.092, .088, .092), brass, root, .007)
    cylinder("ValveNutFront", (0, -.048, 1.242), .024, .014, brass, root, axis="Y", sides=6)
    cylinder("ValveNutBack", (0, .048, 1.242), .022, .014, brass, root, axis="Y", sides=6)
    _smooth(cylinder("Bonnet", (0, 0, 1.302), .033, .034, brass, root, upper=.029, sides=24))
    _smooth(cylinder("KnurledKnob", (0, 0, 1.335), .023, .036, brass, root, sides=20))
    _smooth(cylinder("ValveStemTop", (0, 0, 1.362), .010, .024, brass, root, sides=12))

    # Side handwheel / shutoff tee.
    _smooth(tube("SideStem", [(.045, 0, 1.242), (.092, 0, 1.242)], .012, brass, root, sides=12))
    _smooth(tube("HandwheelRim", [(.092, math.cos(a * math.tau / 20) * .042, 1.242 + math.sin(a * math.tau / 20) * .042)
                                  for a in range(20)], .0065, steel_dark, root, sides=8, closed=True))

    if is_red:
        # Twin angled brass dial pressure gauges + curved red delivery hose.
        _add_pressure_gauge(
            root, "GaugeInner",
            (-.042, -.020, 1.246),
            (-.084, -.072, 1.275),
            (math.radians(-10), 0, math.radians(10)),
            brass, steel_dark, dial_mat,
        )
        _add_pressure_gauge(
            root, "GaugeOuter",
            (-.042, 0.0, 1.246),
            (-.145, -.042, 1.300),
            (math.radians(-8), 0, math.radians(18)),
            brass, steel_dark, dial_mat,
        )
        _smooth(cylinder("HoseBarb", (-.022, -.044, 1.198), .014, .028, brass, root,
                         axis="Y", sides=14))
        _smooth(tube("GasHose", [
            (-.022, -.058, 1.196),
            (-.045, -.110, 1.145),
            (-.068, -.178, 1.045),
            (-.052, -.212, .925),
            (-.020, -.216, .795),
        ], .0105, hose_red, root, sides=12))
        decal_angle = -math.pi * 0.5
    else:
        # Clean industrial outlet cap & angled decal peeking naturally past red tank.
        cylinder("OutletCap", (-.048, 0, 1.242), .020, .022, brass, root, axis="X", sides=6)
        decal_angle = -math.pi * 0.5 + math.radians(38)

    # Flush curved UV-mapped safety placard on cylinder barrel.
    _curved_decal("SafetyDecal", .2072, .46, .78, decal_angle, math.radians(56), decal_mat, root)


build_asset(source, lambda root: _build_gas_cylinder(root, is_red=False))
build_asset(source.with_name("gas_cylinder_red.py"), lambda root: _build_gas_cylinder(root, is_red=True))
