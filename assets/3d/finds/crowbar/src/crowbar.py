"""Generate a compact Red Crowbar (Half-Life Easter egg) for suitcase inspection."""

from pathlib import Path
import sys

source = Path(__file__).resolve()
sys.path.insert(0, str(source.parents[3] / "_shared" / "src"))
sys.dont_write_bytecode = True

from modeling import box, build_asset, cylinder, material, tube


def build(root):
    red_paint = material("Crowbar red", "C92E1C", 0.42, 0.25)
    steel_tip = material("Crowbar steel", "9AA3A8", 0.35, 0.78)
    tag_badge = material("Black Mesa tag", "E89B25", 0.48, 0.1)

    # Main shaft lying flat in XY plane at z = 0.010
    tube(
        "Shaft",
        [(-0.085, 0.0, 0.010), (0.045, 0.0, 0.010), (0.078, 0.016, 0.010), (0.092, 0.042, 0.010), (0.075, 0.056, 0.010)],
        0.0085,
        red_paint,
        root,
        sides=8,
    )
    # Flattened steel pry tip at rear
    box("RearTip", (-0.100, 0.0, 0.010), (0.032, 0.018, 0.007), steel_tip, root, bevel=0.002, rotation=(0.0, 0.14, 0.0))
    # Hooked steel claw tip at front
    box("HookTip", (0.068, 0.058, 0.010), (0.028, 0.016, 0.006), steel_tip, root, bevel=0.002, rotation=(0.0, 0.0, -0.45))
    # Small orange property tag band
    cylinder("PropertyBand", (-0.025, 0.0, 0.010), 0.0098, 0.018, tag_badge, root, sides=8, axis="X")


build_asset(source, build)
