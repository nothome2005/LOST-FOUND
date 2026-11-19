"""One-shot scene edit: extend runway/taxiway markings to the new pavement lengths.

Replaces the hand-placed centreline dashes with MultiMesh buffers, stretches the
taxiway edge lines, moves the threshold stripes to the new runway ends and
re-spaces the edge lights. Run once; not part of the game.
"""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]
SCENE = ROOT / "scenes" / "world" / "hangar_yard.tscn"


def dash_buffer(x, y, sx, sz, z_values):
    floats = []
    for z in z_values:
        floats += [sx, 0, 0, x, 0, 1, 0, y, 0, 0, sz, z]
    return "PackedFloat32Array(" + ", ".join(f"{v:g}" for v in floats) + ")"


def frange(start, stop, step):
    out = []
    v = start
    while v <= stop + 1e-6:
        out.append(round(v, 3))
        v += step
    return out


text = SCENE.read_text(encoding="utf-8")

runway_z = frange(-320, 320, 20)
taxi_z = frange(-186, 186, 12)

sub_resources = (
    '\n[sub_resource type="MultiMesh" id="MultiMesh_runway_center"]\n'
    "transform_format = 1\n"
    f"instance_count = {len(runway_z)}\n"
    'mesh = SubResource("BoxMesh_dash")\n'
    f"buffer = {dash_buffer(145, 0.02, 0.35, 5, runway_z)}\n"
    '\n[sub_resource type="MultiMesh" id="MultiMesh_taxi_center"]\n'
    "transform_format = 1\n"
    f"instance_count = {len(taxi_z)}\n"
    'mesh = SubResource("BoxMesh_dash")\n'
    f"buffer = {dash_buffer(100, 0.02, 0.25, 6, taxi_z)}\n"
)
anchor = '[sub_resource type="BoxMesh" id="BoxMesh_dash"]\nsize = Vector3(1, 0.015, 1)\n'
assert anchor in text
text = text.replace(anchor, anchor + sub_resources, 1)

taxi_node = (
    '[node name="TaxiCenterline" type="MultiMeshInstance3D" parent="Markings"]\n'
    "cast_shadow = 0\n"
    'multimesh = SubResource("MultiMesh_taxi_center")\n'
    'material_override = ExtResource("5_yellow")\n'
)
start = text.index('[node name="TaxiDash01"')
end = text.index('[node name="RunwayEdgeWest"')
text = text[:start] + taxi_node + "\n" + text[end:]

runway_node = (
    '[node name="RunwayCenterline" type="MultiMeshInstance3D" parent="Markings"]\n'
    "cast_shadow = 0\n"
    'multimesh = SubResource("MultiMesh_runway_center")\n'
    'material_override = ExtResource("4_white")\n'
)
start = text.index('[node name="RunwayCenter01"')
end = text.index('[node name="TaxiEdgeWest"')
text = text[:start] + runway_node + "\n" + text[end:]

text = text.replace(
    "Transform3D(0.15, 0, 0, 0, 1, 0, 0, 0, 160, 92.1, 0.021, 0)",
    "Transform3D(0.15, 0, 0, 0, 1, 0, 0, 0, 400, 92.1, 0.021, 0)",
)
text = text.replace(
    "Transform3D(0.15, 0, 0, 0, 1, 0, 0, 0, 160, 107.9, 0.021, 0)",
    "Transform3D(0.15, 0, 0, 0, 1, 0, 0, 0, 400, 107.9, 0.021, 0)",
)
text = text.replace(", 137.5, 0.02, -112)", ", 137.5, 0.02, -352)")
text = text.replace(", 140.5, 0.02, -112)", ", 140.5, 0.02, -352)")
text = text.replace(", 143.5, 0.02, -112)", ", 143.5, 0.02, -352)")
text = text.replace(", 146.5, 0.02, -112)", ", 146.5, 0.02, -352)")
text = text.replace(", 149.5, 0.02, -112)", ", 149.5, 0.02, -352)")
text = text.replace(", 152.5, 0.02, -112)", ", 152.5, 0.02, -352)")
text = text.replace(", 137.5, 0.02, 112)", ", 137.5, 0.02, 352)")
text = text.replace(", 140.5, 0.02, 112)", ", 140.5, 0.02, 352)")
text = text.replace(", 143.5, 0.02, 112)", ", 143.5, 0.02, 352)")
text = text.replace(", 146.5, 0.02, 112)", ", 146.5, 0.02, 352)")
text = text.replace(", 149.5, 0.02, 112)", ", 149.5, 0.02, 352)")
text = text.replace(", 152.5, 0.02, 112)", ", 152.5, 0.02, 352)")

lights = []
n = 0
for x in (91.6, 108.4):
    for z in frange(-180, 180, 60):
        n += 1
        lights.append(
            f'[node name="EdgeLight{n:02d}" parent="Background" instance=ExtResource("37_edgelight")]\n'
            f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 0, {z:g})\n"
        )
for x in (129.3, 160.7):
    for z in frange(-330, 330, 60):
        n += 1
        lights.append(
            f'[node name="EdgeLight{n:02d}" parent="Background" instance=ExtResource("37_edgelight")]\n'
            f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 0, {z:g})\n"
        )
start = text.index('[node name="EdgeLight01"')
text = text[:start] + "\n".join(lights)

numbers = (
    '\n[node name="RunwayNumberSouth" type="Label3D" parent="Markings"]\n'
    "transform = Transform3D(-1, 0, 0, 0, 0, 1, 0, 1, 0, 145, 0.03, -338)\n"
    "pixel_size = 0.06\n"
    "modulate = Color(0.88, 0.88, 0.86, 1)\n"
    'text = "36"\n'
    "font_size = 64\n"
    '\n[node name="RunwayNumberNorth" type="Label3D" parent="Markings"]\n'
    "transform = Transform3D(1, 0, 0, 0, 0, 1, 0, -1, 0, 145, 0.03, 338)\n"
    "pixel_size = 0.06\n"
    "modulate = Color(0.88, 0.88, 0.86, 1)\n"
    'text = "18"\n'
    "font_size = 64\n"
)
text = text.rstrip("\n") + "\n" + numbers

SCENE.write_text(text, encoding="utf-8")
print("runway dashes:", len(runway_z), "taxi dashes:", len(taxi_z), "edge lights:", n)