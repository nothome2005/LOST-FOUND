"""Generate the electronic dial decoder model in Blender."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from inspection_tools import build_tool
from modeling import build_asset

build_asset(source, lambda root: build_tool(root, "dial_decoder"))
