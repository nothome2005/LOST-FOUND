"""Generate the display shelf model in Blender."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset
from archive import build_archive_model

build_asset(source, lambda root: build_archive_model(root, "display_shelf"))
