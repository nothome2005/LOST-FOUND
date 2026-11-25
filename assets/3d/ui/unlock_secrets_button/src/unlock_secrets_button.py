"""Generate a subtle, weathered retro-industrial 3D service keycap for the main menu vortex."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material


def build(root):
    housing = material("Secret button housing", "364042", 0.65, 0.18)
    keycap = material("Secret button cap", "4A433B", 0.58, 0.08)
    brass_trim = material("Secret button trim", "7A6342", 0.48, 0.35)

    # Compact weathered steel housing + muted brass bezel + matte bakelite cap
    box("Housing", (0, 0, 0), (0.42, 0.18, 0.10), housing, root, bevel=0.012)
    box("BrassBezel", (0, 0, 0.042), (0.39, 0.15, 0.025), brass_trim, root, bevel=0.006)
    box("Keycap", (0, 0, 0.068), (0.34, 0.12, 0.040), keycap, root, bevel=0.009)
    for sx in (-1, 1):
        for sy in (-1, 1):
            cylinder(f"Rivet_{sx}_{sy}", (sx * 0.175, sy * 0.062, 0.052), 0.007, 0.008, brass_trim, root, sides=8)


build_asset(source, build)
