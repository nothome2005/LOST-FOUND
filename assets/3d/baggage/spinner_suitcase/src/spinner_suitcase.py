"""Generate the spinner suitcase model in Blender."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import build_asset
from baggage import build_case

build_asset(source, lambda root: build_case(root, "spinner_suitcase"), animation_mode="NLA_TRACKS")
