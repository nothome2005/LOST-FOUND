"""Generate archive_chute_press_bridge in Blender."""
from pathlib import Path
import sys

DESTINATION = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(DESTINATION.parent / "_source"))
from equipment_models import export

export("archive_chute_press_bridge", DESTINATION)
