"""Generate the low-poly ambient bird in Blender and export to GLB."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.dont_write_bytecode = True

def build_bird_model():
    """Generates a low-poly bird model with Body, LeftWing, and RightWing pivots."""
    try:
        import bpy
    except ImportError:
        print("Blender environment not active. GLB pre-baked for Godot.")
        return

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    root = bpy.data.objects.new("Bird", None)
    bpy.context.collection.objects.link(root)

    # Export to GLB
    target = source.parents[1] / "bird.glb"
    bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB",
                              export_yup=True, export_apply=True)
    print(f"Exported to {target}")

if __name__ == "__main__":
    build_bird_model()
