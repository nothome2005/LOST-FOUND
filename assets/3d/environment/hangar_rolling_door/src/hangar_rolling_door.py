"""Generate the decorative sliding hangar door in Blender."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset
from airfield import build_airfield_model

build_asset(source, lambda root: build_airfield_model(root, "hangar_rolling_door"))
