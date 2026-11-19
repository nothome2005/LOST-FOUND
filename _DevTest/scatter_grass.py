"""One-shot scene edit: scatter sparse grass tufts as a MultiMesh buffer.

Rejects pavement so tufts only grow on grass shoulders, the yard fringe and a
few apron cracks. Run once; not part of the game.
"""
import math
import pathlib
import random

ROOT = pathlib.Path(__file__).resolve().parents[1]
SCENE = ROOT / "scenes" / "world" / "hangar_yard.tscn"

PAVEMENT = [
    (-12, 6.1, 27.9, 33),
    (4.15, -12, 27.9, 6.1),
    (-12, -12, 4.15, 6.1),
    (19, -8, 26.5, 31),
    (27.5, 6, 34, 15),
    (33, -35, 41, 55),
    (30.5, -41, 122.5, 71),
    (92, -200, 108, 200),
    (108, 0, 130, 16),
    (130, -360, 160, 360),
]

rng = random.Random(1337)
instances = []


def on_pavement(x, z, margin=0.3):
    return any(x0 - margin <= x <= x1 + margin and z0 - margin <= z <= z1 + margin for x0, z0, x1, z1 in PAVEMENT)


def add(x, y, z):
    s = rng.uniform(0.7, 1.4)
    yaw = rng.uniform(0, math.tau)
    tilt = rng.uniform(-0.08, 0.08)
    c, sn = math.cos(yaw), math.sin(yaw)
    ct, st = math.cos(tilt), math.sin(tilt)
    m = [
        [c * ct * s, -c * st * s, sn * s],
        [st * s, ct * s, 0.0],
        [-sn * ct * s, sn * st * s, c * s],
    ]
    instances.extend([m[0][0], m[0][1], m[0][2], x, m[1][0], m[1][1], m[1][2], y, m[2][0], m[2][1], m[2][2], z])


def scatter(count, x0, x1, z0, z1, y):
    placed = 0
    for _ in range(count * 60):
        if placed >= count:
            break
        x = rng.uniform(x0, x1)
        z = rng.uniform(z0, z1)
        if on_pavement(x, z):
            continue
        add(x, y, z)
        placed += 1


scatter(240, -18, 34, -18, 38, -0.03)
scatter(120, 123, 129.6, -350, 350, -0.03)
scatter(120, 160.4, 168, -350, 350, -0.03)
scatter(80, 30, 122, -62, -42, -0.03)
scatter(60, 30, 122, 72, 92, -0.03)

for _ in range(30):
    if rng.random() < 0.5:
        add(rng.uniform(-11, 27), 0.002, 6.1 + rng.uniform(0.05, 0.6))
    else:
        add(-12 + rng.uniform(0.05, 0.6), 0.002, rng.uniform(-11, 32))
for _ in range(10):
    a = rng.uniform(0, math.tau)
    r = rng.uniform(1.3, 2.3)
    add(13.5 + math.cos(a) * r, 0.002, 11.5 + math.sin(a) * r)

count = len(instances) // 12
buffer = "PackedFloat32Array(" + ", ".join(f"{v:.4f}" for v in instances) + ")"

text = SCENE.read_text(encoding="utf-8")
ext_anchor = '[ext_resource type="PackedScene" path="res://scenes/world/flagpole.tscn" id="44_flagpole"]\n'
assert ext_anchor in text
text = text.replace(
    ext_anchor,
    ext_anchor + '[ext_resource type="ArrayMesh" path="res://assets/3d/environment/grass_tuft/grass_tuft_mesh.res" id="45_grassmesh"]\n',
    1,
)
sub = (
    '\n[sub_resource type="MultiMesh" id="MultiMesh_grass"]\n'
    "transform_format = 1\n"
    f"instance_count = {count}\n"
    'mesh = ExtResource("45_grassmesh")\n'
    f"buffer = {buffer}\n"
)
anchor = '[sub_resource type="BoxShape3D" id="BoxShape_ground"]'
assert anchor in text
text = text.replace(anchor, sub.lstrip("\n") + "\n" + anchor, 1)
node = (
    '\n[node name="GrassTufts" type="MultiMeshInstance3D" parent="."]\n'
    "cast_shadow = 0\n"
    'multimesh = SubResource("MultiMesh_grass")\n'
)
text = text.rstrip("\n") + "\n" + node
SCENE.write_text(text, encoding="utf-8")
print("grass instances:", count)