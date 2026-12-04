"""Generate ceramic airport coffee mug in Blender."""

import math
from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset, cylinder, material, tube


def build_coffee_mug(root):
    ceramic = material("MugCeramic", "EAE0CA", 0.35)
    stripe = material("MugStripe", "D89D36", 0.45)
    coffee = material("CoffeeLiquid", "2B1B12", 0.22)

    cylinder("MugBody", (0, 0, 0.048), 0.040, 0.096, ceramic, root, sides=18, upper=0.042)
    cylinder("MugStripe", (0, 0, 0.072), 0.042, 0.012, stripe, root, sides=18)
    cylinder("CoffeeTop", (0, 0, 0.089), 0.035, 0.008, coffee, root, sides=16)
    tube("MugHandle", [
        (0.038, 0.0, 0.076),
        (0.062, 0.0, 0.068),
        (0.065, 0.0, 0.048),
        (0.062, 0.0, 0.028),
        (0.038, 0.0, 0.022),
    ], 0.006, ceramic, root, sides=8)


build_asset(source, build_coffee_mug)
