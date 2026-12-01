"""Generate bench_opener_inline in Blender."""
from pathlib import Path
import sys

DESTINATION = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(DESTINATION.parent / "_source"))
from equipment_models import export

export("bench_opener_inline", DESTINATION)
