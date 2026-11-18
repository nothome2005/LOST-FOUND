"""Generate the terminal souvenir model in Blender."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset
from finds import build_find

build_asset(source, lambda root: build_find(root, "terminal_souvenir"))
