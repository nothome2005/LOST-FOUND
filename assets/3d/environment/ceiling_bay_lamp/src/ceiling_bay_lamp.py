"""Generate the wide industrial high-bay ceiling lamp in Blender."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset
from warehouse import build_warehouse_model

build_asset(source, lambda root: build_warehouse_model(root, "ceiling_bay_lamp"))
