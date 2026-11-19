"""One-shot: re-add the flagpole instance lost from the working tree."""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]
SCENE = ROOT / "scenes/world/hangar_yard.tscn"

text = SCENE.read_text(encoding="utf-8")
assert "flagpole" not in text, "flagpole already present"
m = re.search(r'\[ext_resource[^\]]*id="43_duffel"\]\n', text)
assert m
text = text[:m.end()] + '[ext_resource type="PackedScene" path="res://scenes/world/flagpole.tscn" id="44_flagpole"]\n' + text[m.end():]
node = (
    '[node name="Flagpole" parent="Props" instance=ExtResource("44_flagpole")]\n'
    "transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 16.122723, 0, 32.21904)\n\n"
)
anchor = '[node name="PropCollision"'
assert anchor in text
text = text.replace(anchor, node + anchor, 1)
SCENE.write_text(text, encoding="utf-8")
print("flagpole restored at original transform")