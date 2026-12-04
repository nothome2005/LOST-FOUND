"""Run with Blender --background --python export_automation.py."""
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE))
from equipment_models import HANDHELD_MODELS, MODELS, export

names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [*MODELS, *HANDHELD_MODELS]
for name in names:
    export(name, HERE.parent / name)
