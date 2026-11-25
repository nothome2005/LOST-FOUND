"""Generate a heavy hex Navigation Bolt with a red cloth ribbon (S.T.A.L.K.E.R. Easter egg)."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material


def build(root):
    steel = material("Bolt steel", "7B8488", 0.38, 0.80)
    dark_thread = material("Bolt thread", "4F5659", 0.50, 0.65)
    red_cloth = material("Bolt red cloth", "D32F2F", 0.85, 0.0)

    # Hex head + threaded shaft lying flat along X
    cylinder("HexHead", (-0.042, 0, 0.018), 0.019, 0.018, steel, root, sides=6, axis="X")
    cylinder("Shaft", (0.005, 0, 0.018), 0.010, 0.078, dark_thread, root, sides=12, axis="X")
    # Red cloth ribbon tied around the shaft
    cylinder("RibbonKnot", (-0.018, 0, 0.018), 0.0125, 0.016, red_cloth, root, sides=10, axis="X")
    box("RibbonTailA", (-0.018, 0.026, 0.012), (0.014, 0.042, 0.004), red_cloth, root, bevel=0.001, rotation=(0.0, 0.0, 0.35))
    box("RibbonTailB", (-0.006, 0.024, 0.010), (0.012, 0.036, 0.004), red_cloth, root, bevel=0.001, rotation=(0.0, 0.0, -0.25))


build_asset(source, build)
