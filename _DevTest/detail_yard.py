"""One-shot scene edit: place the new yard props, oil/dirt decals and gravel bands.

Run once; not part of the game.
"""
import math
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
SCENE = ROOT / "scenes" / "world" / "hangar_yard.tscn"


def rot(yaw_deg):
    c, s = math.cos(math.radians(yaw_deg)), math.sin(math.radians(yaw_deg))
    return f"{c:.4f}, 0, {s:.4f}, 0, 1, 0, {-s:.4f}, 0, {c:.4f}"


def node(name, kind, parent, transform, extra=""):
    return f'[node name="{name}" type="{kind}" parent="{parent}"]\ntransform = Transform3D({transform})\n{extra}'


def instance(name, parent, transform, ext):
    return f'[node name="{name}" parent="{parent}" instance=ExtResource("{ext}")]\ntransform = Transform3D({transform})\n'


ext = (
    '[ext_resource type="PackedScene" uid="uid://cmchbwhjpgdx8" path="res://assets/3d/props/cable_reel/cable_reel.glb" id="46_reel"]\n'
    '[ext_resource type="PackedScene" uid="uid://c46eddum38mgi" path="res://assets/3d/props/tyre_stack/tyre_stack.glb" id="47_tyre"]\n'
    '[ext_resource type="PackedScene" uid="uid://bxpdr7tvddcdq" path="res://assets/3d/props/wheel_chocks/wheel_chocks.glb" id="48_chock"]\n'
    '[ext_resource type="PackedScene" uid="uid://bpkacwxpkt3lj" path="res://assets/3d/props/jersey_barrier/jersey_barrier.glb" id="49_barrier"]\n'
    '[ext_resource type="PackedScene" uid="uid://7bih7x3sp8g2" path="res://assets/3d/props/fence_sign/fence_sign.glb" id="50_sign"]\n'
    '[ext_resource type="Material" path="res://resources/materials/world/yard_stain.tres" id="51_stain"]\n'
    '[ext_resource type="Material" path="res://resources/materials/world/yard_dirt.tres" id="52_dirt"]\n'
    '[ext_resource type="Material" path="res://resources/materials/world/yard_gravel.tres" id="53_gravel"]\n'
)
sub = (
    '[sub_resource type="PlaneMesh" id="PlaneMesh_stain"]\nmaterial = ExtResource("51_stain")\nsize = Vector2(1, 1)\n\n'
    '[sub_resource type="PlaneMesh" id="PlaneMesh_dirt"]\nmaterial = ExtResource("52_dirt")\nsize = Vector2(1, 1)\n\n'
    '[sub_resource type="PlaneMesh" id="PlaneMesh_gravel"]\nmaterial = ExtResource("53_gravel")\nsize = Vector2(1, 1)\n\n'
    '[sub_resource type="BoxShape3D" id="BoxShape_reel"]\nsize = Vector3(1.1, 1.12, 1.12)\n\n'
    '[sub_resource type="BoxShape3D" id="BoxShape_tyre"]\nsize = Vector3(0.95, 0.7, 0.95)\n\n'
    '[sub_resource type="BoxShape3D" id="BoxShape_barrier"]\nsize = Vector3(0.58, 0.825, 2)\n\n'
)

props = ""
props += instance("CableReel", "Props", f"{rot(25)}, -9.6, 0, -6.8", "46_reel")
props += instance("TyreStackA", "Props", f"{rot(10)}, 16.6, 0, 7.6", "47_tyre")
props += instance("TyreStackB", "Props", f"{rot(-15)}, 17.4, 0, 8.3", "47_tyre")
props += instance("TyreStackC", "Props", f"{rot(40)}, -8.2, 0, 12.5", "47_tyre")
props += instance("ChocksFront", "Props", f"{rot(34.4)}, 14.614, 0.09, 10.738", "48_chock")
props += instance("ChocksRear", "Props", f"{rot(34.4)}, 12.386, 0.09, 12.262", "48_chock")
props += instance("BarrierA", "Props", "1, 0, 0, 0, 1, 0, 0, 0, 1, 29.6, 0, 17.5", "49_barrier")
props += instance("BarrierB", "Props", "1, 0, 0, 0, 1, 0, 0, 0, 1, 29.6, 0, 19.6", "49_barrier")
props += instance("BarrierC", "Props", f"{rot(90)}, 18.6, 0, 14.2", "49_barrier")
props += instance("FenceSignA", "Props", f"{rot(-90)}, 27.86, 1.5, 6.0", "50_sign")
props += instance("FenceSignB", "Props", f"{rot(-90)}, 27.86, 1.5, 20.5", "50_sign")

decals = '\n[node name="Decals" type="Node3D" parent="."]\n'
for name, x, z, sx, sz, yaw, mesh in (
    ("OilStainA", 13.5, 11.5, 3.2, 2.6, 20, "PlaneMesh_stain"),
    ("OilStainB", 5.6, -2.0, 2.4, 2.2, -10, "PlaneMesh_stain"),
    ("OilStainC", 17.4, 19.2, 2.6, 2.4, 40, "PlaneMesh_stain"),
    ("OilStainD", 11.6, 10.2, 2.0, 1.8, 70, "PlaneMesh_stain"),
    ("DirtA", 0, 5.4, 4.5, 3.0, 0, "PlaneMesh_dirt"),
    ("DirtB", -11.2, 0.5, 3.2, 4.0, 90, "PlaneMesh_dirt"),
    ("DirtC", 26.8, 10.5, 3.0, 3.4, 15, "PlaneMesh_dirt"),
    ("DirtD", 24, 26, 4.0, 3.2, -20, "PlaneMesh_dirt"),
):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    decals += node(name, "MeshInstance3D", "Decals",
                   f"{c * sx:.4f}, 0, {s * sx:.4f}, 0, 1, 0, {-s * sz:.4f}, 0, {c * sz:.4f}, {x}, 0.004, {z}",
                   f'cast_shadow = 0\nmesh = SubResource("{mesh}")\n')

gravel = ""
for name, x, z, sx, sz in (
    ("GravelBandEast", 29.2, 10.5, 2.2, 45),
    ("GravelBandWest", -13.1, 10.5, 2.0, 45),
    ("GravelBandSouth", 8, -13.1, 40, 2.0),
    ("GravelBandNorth", 8, 34.1, 40, 2.0),
):
    gravel += node(name, "MeshInstance3D", "Ground",
                   f"{sx}, 0, 0, 0, 1, 0, 0, 0, {sz}, {x}, -0.02, {z}",
                   'cast_shadow = 0\nmesh = SubResource("PlaneMesh_gravel")\n')

collisions = ""
for name, x, y, z, yaw, shape in (
    ("CableReel", -9.6, 0.56, -6.8, 25, "BoxShape_reel"),
    ("TyreStackA", 16.6, 0.35, 7.6, 10, "BoxShape_tyre"),
    ("TyreStackB", 17.4, 0.35, 8.3, -15, "BoxShape_tyre"),
    ("TyreStackC", -8.2, 0.35, 12.5, 40, "BoxShape_tyre"),
    ("BarrierA", 29.6, 0.41, 17.5, 0, "BoxShape_barrier"),
    ("BarrierB", 29.6, 0.41, 19.6, 0, "BoxShape_barrier"),
    ("BarrierC", 18.6, 0.41, 14.2, 90, "BoxShape_barrier"),
):
    collisions += node(name, "CollisionShape3D", "PropCollision", f"{rot(yaw)}, {x}, {y}, {z}",
                       f'shape = SubResource("{shape}")\n')

text = SCENE.read_text(encoding="utf-8")
anchor = '[ext_resource type="ArrayMesh" path="res://assets/3d/environment/grass_tuft/grass_tuft_mesh.res" id="45_grassmesh"]\n'
assert anchor in text
text = text.replace(anchor, anchor + ext, 1)
anchor = '[sub_resource type="BoxShape3D" id="BoxShape_ground"]'
assert anchor in text
text = text.replace(anchor, sub + anchor, 1)
text = text.rstrip("\n") + "\n\n" + props + decals + gravel + collisions
SCENE.write_text(text, encoding="utf-8")
print("props/decals/gravel/collision appended")