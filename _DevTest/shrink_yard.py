"""One-shot: halve the yard compound (40x45 -> 30x30), close the gate until landing,
and regrow pavement grass through asphalt crack decals."""
import math
import random
import re
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
TSCN = ROOT / "scenes/world/hangar_yard.tscn"
MAIN = ROOT / "scenes/world/main.tscn"

X0, X1 = -12.0, 18.0
Z0, Z1 = -12.0, 18.0
GATE_Z0, GATE_Z1 = 9.07, 11.93


def affine(x, z):
    return (x + 12.0) * 0.75 - 12.0, 6.0 + (z - 6.0) * (12.0 / 27.0)


TUG_OLD = (13.5, 11.5)
TUG_NEW = affine(*TUG_OLD)
DELTA = (TUG_NEW[0] - TUG_OLD[0], TUG_NEW[1] - TUG_OLD[1])
RIGID = {"Tug", "Cart01", "Cart02", "Cart03", "ChocksFront", "ChocksRear", "OilStainA", "OilStainD"}
OVERRIDE = {
    "FloodlightYardB": (16.0, -8.0),
    "TyreStackC": (-10.6, 12.5),
    "BarrierA": (19.2, 15.5),
    "BarrierB": (19.2, 17.6),
    "BarrierC": (15.8, 14.2),
    "FenceSignA": (17.86, 6.0),
    "FenceSignB": (17.86, 16.5),
    "GateGuard": (20.9, 13.2),
    "DirtC": (20.5, 10.5),
    "ApronFront": (3.0, 12.05),
    "ApronSide": (11.075, -2.95),
    "GateLane": (26.0, 10.5),
    "GravelBandEast": (19.1, 3.0),
    "GravelBandWest": (-13.1, 3.0),
    "GravelBandSouth": (3.0, -13.1),
    "GravelBandNorth": (3.0, 19.1),
    "East": (18.0, -1.465),
    "EastNorth": (18.0, 14.965),
    "West": (-12.0, 3.0),
    "North": (3.0, 18.0),
    "South": (3.0, -12.0),
    "GatePivot": (18.0, 9.07),
    "Flagpole": (9.0, 16.5),
}
SCALES = {
    "GravelBandEast": (2.2, 30.0),
    "GravelBandWest": (2.0, 30.0),
    "GravelBandSouth": (30.0, 2.0),
    "GravelBandNorth": (30.0, 2.0),
}
SIZES = {
    "PlaneMesh_apron_front": (30.0, 11.9),
    "PlaneMesh_apron_side": (13.85, 18.1),
    "PlaneMesh_gate_lane": (16.0, 9.0),
    "Box_fence_east_north": (0.15, 2.2, 6.07),
    "Box_fence_long": (0.15, 2.2, 30.0),
    "Box_fence_short": (30.0, 2.2, 0.15),
}
ROT_Y_MINUS_90 = (0, 0, -1, 0, 1, 0, 1, 0, 0)


def fmt(v):
    return ("%g" % round(v, 6))


def transform(basis, origin):
    return "Transform3D(" + ", ".join(fmt(x) for x in list(basis) + list(origin)) + ")"


def fence_buffer():
    sw, ne = [], []
    ident = (1, 0, 0, 0, 1, 0, 0, 0, 1)
    side = ROT_Y_MINUS_90
    centers = [-10.5 + 3.0 * i for i in range(10)]
    for c in centers:
        sw.append((ident, (c, -0.03, Z0)))
    for c in centers:
        sw.append((side, (X0, -0.03, c)))
    for c in centers:
        ne.append((ident, (c, -0.03, Z1)))
    for c in centers:
        if c + 1.5 <= GATE_Z0 or c - 1.5 >= GATE_Z1:
            ne.append((side, (X1, -0.03, c)))
    return sw, ne


def buf_floats(items):
    vals = []
    for basis, org in items:
        rows = [basis[0:3], basis[3:6], basis[6:9]]
        for r in range(3):
            vals += [rows[r][0], rows[r][1], rows[r][2], org[r]]
    return vals


PAVEMENT = [
    (-12.0, 18.0, 6.1, 18.0),
    (4.15, 18.0, -12.0, 6.1),
    (-12.0, 4.15, -12.0, 6.1),
    (19.0, 26.5, -8.0, 31.0),
    (18.0, 34.0, 6.0, 15.0),
    (33.0, 41.0, -35.0, 55.0),
    (30.5, 122.5, -41.0, 71.0),
    (92.0, 108.0, -200.0, 200.0),
    (108.0, 130.0, 0.0, 16.0),
    (130.0, 160.0, -360.0, 360.0),
]


def on_pavement(x, z, margin):
    return any(a - margin <= x <= b + margin and c - margin <= z <= d + margin
               for a, b, c, d in PAVEMENT)


def scatter():
    rng = random.Random(7)
    cracks, tufts = [], []
    spots = []
    while len(spots) < 30:
        if rng.random() < 0.6:
            x = rng.uniform(X0 + 1.2, X1 - 1.2)
            z = rng.uniform(7.3, Z1 - 1.2)
        else:
            x = rng.uniform(10.8, X1 - 1.2)
            z = rng.uniform(Z0 + 1.2, 4.9)
        if any(math.hypot(x - a, z - b) < 2.4 for a, b in spots):
            continue
        spots.append((x, z))
    for x, z in spots:
        yaw = rng.uniform(0, math.tau)
        size = rng.uniform(1.7, 2.7)
        c, s = math.cos(yaw), math.sin(yaw)
        cracks.append(((c * size, 0, -s * size, 0, 1, 0, s * size, 0, c * size), (x, 0.006, z)))
        for k in range(2):
            off = rng.uniform(-0.45, 0.45)
            tx = x + c * off + rng.uniform(-0.12, 0.12)
            tz = z - s * off + rng.uniform(-0.12, 0.12)
            tufts.append(tuft(rng, tx, 0.0, tz, rng.uniform(0.65, 1.0)))
    placed = 0
    while placed < 130:
        x = rng.uniform(-16.0, 22.0)
        z = rng.uniform(-16.0, 22.0)
        if on_pavement(x, z, 0.3):
            continue
        placed += 1
        tufts.append(tuft(rng, x, -0.03, z, rng.uniform(0.7, 1.35)))
    return cracks, tufts


def tuft(rng, x, y, z, scale):
    yaw = rng.uniform(0, math.tau)
    tilt = rng.uniform(-0.08, 0.08)
    c, s, sn = math.cos(yaw), math.sin(yaw), math.sin(tilt)
    ct = math.cos(tilt)
    basis = (c * ct * scale, -c * sn * scale, s * scale,
             s * scale, ct * scale, 0.0,
             -s * ct * scale, s * sn * scale, c * scale)
    return (basis, (x, y, z))


def crack_texture():
    rng = random.Random(11)
    size = 512
    mask = Image.new("L", (size, size), 0)
    draw = ImageDraw.Draw(mask)

    def walk(pts, w0, w1):
        for i in range(len(pts) - 1):
            w = w0 + (w1 - w0) * i / max(1, len(pts) - 2)
            draw.line([pts[i], pts[i + 1]], fill=255, width=max(1, int(w)))

    main = []
    x, y = -20.0, size * 0.5
    while x < size + 20:
        main.append((x, y))
        x += rng.uniform(24, 46)
        y += rng.uniform(-38, 38)
        y = min(size * 0.82, max(size * 0.18, y))
    walk(main, 11, 4)
    for _ in range(6):
        bx, by = main[rng.randint(1, len(main) - 2)]
        ang = rng.uniform(0, math.tau)
        pts = [(bx, by)]
        ln = rng.uniform(60, 150)
        steps = 5
        for i in range(1, steps + 1):
            ang += rng.uniform(-0.5, 0.5)
            pts.append((pts[-1][0] + math.cos(ang) * ln / steps,
                        pts[-1][1] + math.sin(ang) * ln / steps))
        walk(pts, 6, 2)
    core = mask.filter(ImageFilter.GaussianBlur(0.7))
    halo = mask.filter(ImageFilter.GaussianBlur(7))
    ca = np.asarray(core).astype(float) / 255.0
    ha = np.asarray(halo).astype(float) / 255.0
    alpha = np.clip(ca + ha * 0.45, 0, 1)
    noise = np.random.default_rng(3).normal(0, 6, (size, size))
    rgb = np.zeros((size, size, 3))
    rgb[..., 0] = 20 + noise
    rgb[..., 1] = 18 + noise
    rgb[..., 2] = 16 + noise
    rgb = rgb * ca[..., None] + np.array([64, 58, 50]) * (ha * 0.45)[..., None] * (1 - ca[..., None])
    rgba = np.dstack([np.clip(rgb, 0, 255), alpha * 255]).astype(np.uint8)
    out = ROOT / "assets/textures/world/yard_crack_albedo.png"
    Image.fromarray(rgba, "RGBA").save(out)
    print("TEXTURE:", out)


CRACK_MAT = """[gd_resource type="StandardMaterial3D" format=3]

[ext_resource type="Texture2D" path="res://assets/textures/world/yard_crack_albedo.png" id="1_albedo"]

[resource]
resource_name = "Yard asphalt crack"
render_priority = 1
transparency = 1
albedo_texture = ExtResource("1_albedo")
metallic = 0.0
roughness = 0.95
"""


def convert_fence(text):
    """Replace the 58 .glb panel instances with two MultiMeshInstance3D batches
    and reparent GatePivot out of the deleted Fence/East container."""
    old = re.search(r'\[ext_resource[^\]]*id="10_fence"\]', text)
    assert old, "HEAD fence ext_resource not found"
    text = text[:old.start()] + '[ext_resource type="ArrayMesh" path="res://assets/3d/environment/chainlink_fence/chainlink_fence_mesh.res" id="10_fencemesh"]' + text[old.end():]
    out, pivot, gate = [], None, None
    for blk in text.split("\n\n"):
        m = re.match(r'\[node name="([^"]+)"[^\n]*parent="([^"]+)"', blk)
        if m:
            name, parent = m.groups()
            if parent == "Fence/East/GatePivot":
                gate = blk.replace('parent="Fence/East/GatePivot"', 'parent="Fence/GatePivot"')
                continue
            if parent in ("Fence/East", "Fence/North", "Fence/West", "Fence/South"):
                if name == "GatePivot":
                    pivot = blk.replace('parent="Fence/East"', 'parent="Fence"')
                continue
            if parent == "Fence" and name in ("East", "North", "West", "South"):
                continue
        out.append(blk)
    assert pivot is not None and gate is not None, "GatePivot/Gate blocks not found"
    idx = next(i for i, b in enumerate(out) if re.match(r'\[node name="Fence"[^\]]*parent="\."', b))
    batches = (
        '[node name="FenceSouthWest" type="MultiMeshInstance3D" parent="Fence"]\n'
        'multimesh = SubResource("MultiMesh_fence_sw")\n\n'
        '[node name="FenceNorthEast" type="MultiMeshInstance3D" parent="Fence"]\n'
        'multimesh = SubResource("MultiMesh_fence_ne")\n\n'
        + pivot.rstrip("\n") + "\n\n" + gate.rstrip("\n")
    )
    out.insert(idx + 1, batches)
    text = "\n\n".join(out)
    subs = ""
    for mm in ("MultiMesh_fence_sw", "MultiMesh_fence_ne"):
        subs += ('[sub_resource type="MultiMesh" id="%s"]\ntransform_format = 1\ninstance_count = 0\n'
                 'mesh = ExtResource("10_fencemesh")\nbuffer = PackedFloat32Array()\n\n' % mm)
    anchor = '[sub_resource type="BoxShape3D" id="BoxShape_ground"]'
    assert anchor in text
    return text.replace(anchor, subs + anchor, 1)


def main():
    crack_texture()
    (ROOT / "resources/materials/world/yard_crack.tres").write_text(CRACK_MAT, encoding="utf-8")
    raw = TSCN.read_text(encoding="utf-8")
    raw = re.sub(r"\n+(?=\[)", "\n\n", raw)
    text = convert_fence(raw)
    blocks = text.split("\n\n")
    out = []
    for blk in blocks:
        m = re.match(r'\[node name="([^"]+)"', blk)
        if m:
            name = m.group(1)
            tm = re.search(r"transform = Transform3D\(([^)]*)\)", blk)
            if tm:
                v = [float(x) for x in tm.group(1).split(",")]
                basis, org = v[0:9], v[9:12]
                new = None
                if name in SCALES:
                    sx, sz = SCALES[name]
                    basis = (sx, 0, 0, 0, 1, 0, 0, 0, sz)
                if name in OVERRIDE:
                    new = (OVERRIDE[name][0], org[1], OVERRIDE[name][1])
                elif name in RIGID:
                    new = (org[0] + DELTA[0], org[1], org[2] + DELTA[1])
                elif re.search(r'parent="(Props|Decals|PropCollision)"', blk):
                    if org[2] > 6.0 and name not in ("TaxiGuard",):
                        nx, nz = affine(org[0], org[2])
                        new = (nx, org[1], nz)
                if name == "GatePivot" or name in ("TaxiwaySignA", "TaxiwaySignB"):
                    basis = ROT_Y_MINUS_90
                if new is not None or name == "GatePivot" or name in SCALES \
                        or name in ("TaxiwaySignA", "TaxiwaySignB"):
                    org = new if new is not None else org
                    blk = blk[:tm.start()] + "transform = " + transform(basis, org) + blk[tm.end():]
        sm = re.match(r'\[sub_resource type="(\w+)" id="([^"]+)"\]', blk)
        if sm and sm.group(2) in SIZES:
            vals = SIZES[sm.group(2)]
            vec = "Vector2(%s)" % ", ".join(fmt(x) for x in vals) if sm.group(1) == "PlaneMesh" \
                else "Vector3(%s)" % ", ".join(fmt(x) for x in vals)
            blk = re.sub(r"size = Vector[23]\([^)]*\)", "size = " + vec, blk)
        if sm and sm.group(2) in ("MultiMesh_fence_sw", "MultiMesh_fence_ne", "MultiMesh_grass"):
            sw, ne = fence_buffer()
            cracks, tufts = scatter()
            data = {"MultiMesh_fence_sw": sw, "MultiMesh_fence_ne": ne, "MultiMesh_grass": tufts}[sm.group(2)]
            blk = re.sub(r"instance_count = \d+", "instance_count = %d" % len(data), blk)
            blk = re.sub(r"buffer = PackedFloat32Array\([^)]*\)",
                         "buffer = PackedFloat32Array(" + ", ".join(fmt(x) for x in buf_floats(data)) + ")", blk)
            if sm.group(2) == "MultiMesh_grass":
                globals()["CRACK_ITEMS"] = cracks
        out.append(blk)
    text = "\n\n".join(out)

    cracks = globals()["CRACK_ITEMS"]
    ext = '[ext_resource type="Material" path="res://resources/materials/world/yard_crack.tres" id="54_crack"]'
    text = text.replace('[ext_resource type="Material" path="res://resources/materials/world/yard_gravel.tres" id="53_gravel"]',
                        '[ext_resource type="Material" path="res://resources/materials/world/yard_gravel.tres" id="53_gravel"]\n' + ext)
    subs = """[sub_resource type="PlaneMesh" id="PlaneMesh_crack"]
size = Vector2(1, 1)

[sub_resource type="MultiMesh" id="MultiMesh_cracks"]
transform_format = 1
instance_count = %d
mesh = SubResource("PlaneMesh_crack")
buffer = PackedFloat32Array(%s)

[sub_resource type="BoxShape3D" id="BoxShape_gate"]
size = Vector3(2.9, 2, 0.12)

[sub_resource type="Animation" id="Anim_gate_open"]
resource_name = "gate_open"
length = 5.0
tracks/0/type = "value"
tracks/0/imported = false
tracks/0/enabled = true
tracks/0/path = NodePath("GatePivot:rotation")
tracks/0/interp = 2
tracks/0/loop_wrap = true
tracks/0/keys = {
"times": PackedFloat32Array(0, 5),
"transitions": PackedFloat32Array(1, 1),
"update": 0,
"values": [Vector3(0, -1.5708, 0), Vector3(0, 0, 0)]
}

[sub_resource type="AnimationLibrary" id="AnimLib_gate"]
_data = {
"gate_open": SubResource("Anim_gate_open")
}

""" % (len(cracks), ", ".join(fmt(x) for x in buf_floats(cracks)))
    text = text.replace('[node name="HangarYard"', subs + '[node name="HangarYard"', 1)
    gate_nodes = """[node name="GateAnim" type="AnimationPlayer" parent="Fence"]
libraries = {
"": SubResource("AnimLib_gate")
}

[node name="GateBody" type="StaticBody3D" parent="Fence/GatePivot"]
collision_mask = 0

[node name="GateLeaf" type="CollisionShape3D" parent="Fence/GatePivot/GateBody"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 1.43, 1, 0)
shape = SubResource("BoxShape_gate")

"""
    text = re.sub(r'(\[node name="Gate" parent="Fence/GatePivot"[^\n]*\ntransform = [^\n]*\n)',
                  r"\1\n" + gate_nodes, text, count=1)
    crack_node = """[node name="CrackDecals" type="MultiMeshInstance3D" parent="."]
cast_shadow = 0
material_override = ExtResource("54_crack")
multimesh = SubResource("MultiMesh_cracks")

"""
    text = text.replace('[node name="Decals"', crack_node + '[node name="Decals"', 1)
    TSCN.write_text(text, encoding="utf-8")
    print("TSCN updated: fence/grass/cracks buffers, gate closed, props remapped")

    mt = MAIN.read_text(encoding="utf-8")
    conn = '[connection signal="sequence_finished" from="LandingSequence" to="Yard/Fence/GateAnim" method="play" binds=["gate_open"]]'
    if conn not in mt:
        mt = mt.rstrip("\n") + "\n\n" + conn + "\n"
        MAIN.write_text(mt, encoding="utf-8")
    print("MAIN connected: sequence_finished -> GateAnim.play(gate_open)")


if __name__ == "__main__":
    main()