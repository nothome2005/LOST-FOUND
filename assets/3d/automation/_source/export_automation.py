"""Run with Blender --background --python export_automation.py."""
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from equipment_models import MODELS, export

names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(MODELS)
for name in names:
    export(name, HERE.parent / name)
