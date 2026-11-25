"""Generate an Echo/Otklik anomaly detector (S.T.A.L.K.E.R. Easter egg)."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material, tube


def build(root):
    tactical_olive = material("Detector olive", "3E4A39", 0.62, 0.22)
    dark_grip = material("Detector grip", "1E2220", 0.75, 0.10)
    led_amber = material("Detector LED", "FFB300", 0.20, 0.0, emission=1.7)
    steel_prong = material("Detector steel", "8D9699", 0.35, 0.70)

    # Main rugged handheld casing
    box("MainCase", (0, 0, 0.022), (0.076, 0.118, 0.036), tactical_olive, root, bevel=0.005)
    box("RubberGrip", (0, -0.022, 0.022), (0.080, 0.056, 0.038), dark_grip, root, bevel=0.004)
    # Indicator window & glowing amber LED
    box("IndicatorWindow", (0, 0.032, 0.040), (0.042, 0.028, 0.006), dark_grip, root, bevel=0.002)
    cylinder("PulseLED", (0, 0.032, 0.043), 0.008, 0.005, led_amber, root, sides=12)
    # Top sensor loop / antenna
    tube("SensorLoop", [(-0.022, 0.058, 0.022), (-0.024, 0.082, 0.022), (0.024, 0.082, 0.022), (0.022, 0.058, 0.022)], 0.004, steel_prong, root, sides=8)


build_asset(source, build)
