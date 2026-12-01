"""Generate archive_receiver_workshop_press in Blender."""
from pathlib import Path
import sys

DESTINATION = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(DESTINATION.parent / "archive_receiver" / "src"))
from archive_receiver import export_part

export_part("archive_receiver_workshop_press", DESTINATION)
