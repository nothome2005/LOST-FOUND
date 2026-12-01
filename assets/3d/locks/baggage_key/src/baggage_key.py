"""Generate the found luggage padlock key model in Blender."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from lock_parts import build_lock
from modeling import build_asset

build_asset(source, lambda root: build_lock(root, "baggage_key"))
