"""Generate chamfered wall sign frame in Blender."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, box, cylinder, material


def build_wall_sign_frame(root):
    frame = material("SignFrameDark", "343632", 0.55, 0.35)
    bolt = material("SignBolt", "989A92", 0.40, 0.65)

    # Back panel + outer perimeter rails (1.0m wide x 0.5m high, front faces +Y)
    box("Backing", (0.0, 0.010, 0.0), (1.00, 0.020, 0.50), frame, root, bevel=0.004)
    box("TopRail", (0.0, 0.024, 0.238), (1.02, 0.022, 0.030), frame, root, bevel=0.004)
    box("BotRail", (0.0, 0.024, -0.238), (1.02, 0.022, 0.030), frame, root, bevel=0.004)
    box("LeftRail", (-0.495, 0.024, 0.0), (0.030, 0.022, 0.50), frame, root, bevel=0.004)
    box("RightRail", (0.495, 0.024, 0.0), (0.030, 0.022, 0.50), frame, root, bevel=0.004)
    for sx in (-0.46, 0.46):
        for sz in (-0.21, 0.21):
            cylinder(f"Bolt{sx:.2f}_{sz:.2f}", (sx, 0.036, sz), 0.010, 0.012, bolt, root, sides=6, axis="Y")


build_asset(source, build_wall_sign_frame)
