"""Generate a Weighted Mini-Cube with pink heart emblems (Portal Easter egg)."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material


def build(root):
    light_shell = material("Cube light grey", "C8CDD0", 0.45, 0.15)
    dark_core = material("Cube dark grey", "373D42", 0.58, 0.25)
    pink_heart = material("Cube pink heart", "F06292", 0.32, 0.05, emission=0.85)

    # Inner dark core
    box("Core", (0, 0, 0.055), (0.104, 0.104, 0.104), dark_core, root, bevel=0.004)

    # 8 corner armored bumpers
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                box(
                    f"Corner_{sx}_{sy}_{sz}",
                    (sx * 0.041, sy * 0.041, 0.055 + sz * 0.041),
                    (0.036, 0.036, 0.036),
                    light_shell,
                    root,
                    bevel=0.004,
                )

    # Circular emblem discs + pink heart accents on top and 4 sides
    cylinder("TopDisc", (0, 0, 0.108), 0.026, 0.006, light_shell, root, sides=16)
    box("TopHeartA", (-0.006, 0.002, 0.112), (0.014, 0.014, 0.004), pink_heart, root, bevel=0.001, rotation=(0, 0, 0.785))
    box("TopHeartB", (0.006, 0.002, 0.112), (0.014, 0.014, 0.004), pink_heart, root, bevel=0.001, rotation=(0, 0, 0.785))

    for axis, pos in (("X", (0.054, 0, 0.055)), ("X", (-0.054, 0, 0.055)), ("Y", (0, 0.054, 0.055)), ("Y", (0, -0.054, 0.055))):
        cylinder("SideDisc", pos, 0.024, 0.005, light_shell, root, sides=16, axis=axis)
        cylinder("SideHeart", pos, 0.013, 0.007, pink_heart, root, sides=12, axis=axis)


build_asset(source, build)
