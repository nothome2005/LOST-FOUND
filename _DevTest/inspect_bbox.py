import sys
from pathlib import Path
import bpy
from mathutils import Vector
root = Path(__file__).resolve().parents[1]
blend = root / sys.argv[sys.argv.index("--")+1]
bpy.ops.wm.open_mainfile(filepath=str(blend))
for o in bpy.context.scene.objects:
    if o.type != "MESH":
        continue
    ws = [o.matrix_world @ Vector(c) for c in o.bound_box]
    lo = Vector((min(v.x for v in ws), min(v.y for v in ws), min(v.z for v in ws)))
    hi = Vector((max(v.x for v in ws), max(v.y for v in ws), max(v.z for v in ws)))
    print(o.name, "size", tuple(round(x,2) for x in (hi-lo)), "rot", tuple(round(x,2) for x in o.matrix_world.to_euler()))
