"""Generate under-bench storage totes and cardboard box cluster in Blender."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, box, material


def build_under_bench_bins(root):
    green = material("ToteSageGreen", "5A7D56", 0.68)
    green_lid = material("ToteSageLid", "466343", 0.65)
    ochre = material("BinOchre", "C8963E", 0.68)
    ochre_lid = material("BinOchreLid", "A67A30", 0.65)
    cardboard = material("BoxBrown", "B08A5E", 0.90)
    tape = material("BoxTape", "C7B183", 0.48)
    label = material("BinLabel", "F2EAD6", 0.85)

    # Sage-green lidded plastic tote on left
    box("GreenBody", (-0.26, 0.02, 0.135), (0.40, 0.34, 0.27), green, root, bevel=0.010, rotation=(0, 0, 0.04))
    box("GreenLid", (-0.26, 0.02, 0.282), (0.42, 0.36, 0.032), green_lid, root, bevel=0.006, rotation=(0, 0, 0.04))
    box("GreenLabel", (-0.26, 0.192, 0.16), (0.13, 0.004, 0.07), label, root, bevel=0.001, rotation=(0, 0, 0.04))

    # Warm mustard-ochre tote on right-back
    box("OchreBody", (0.20, -0.04, 0.115), (0.36, 0.32, 0.23), ochre, root, bevel=0.010, rotation=(0, 0, -0.05))
    box("OchreLid", (0.20, -0.04, 0.242), (0.38, 0.34, 0.030), ochre_lid, root, bevel=0.006, rotation=(0, 0, -0.05))

    # Compact cardboard box stacked neatly on top of sage tote or beside ochre bin
    box("SmallBox", (0.18, 0.12, 0.35), (0.28, 0.24, 0.18), cardboard, root, bevel=0.005, rotation=(0, 0, 0.12))
    box("SmallTape", (0.18, 0.12, 0.442), (0.045, 0.242, 0.004), tape, root, bevel=0.001, rotation=(0, 0, 0.12))


build_asset(source, build_under_bench_bins)
