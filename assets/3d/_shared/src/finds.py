"""High-craft stylized belongings found inside luggage."""

from modeling import material
from finds_everyday import (
    build_folded_scarf,
    build_pocket_notebook,
    build_postcard_set,
    build_ski_gloves,
    build_toilet_paper,
    build_toiletry_pouch,
    build_travel_mug,
    build_travel_umbrella,
    build_water_bottle,
)
from finds_gear import (
    build_alarm_clock,
    build_compass,
    build_flashlight,
    build_headphones,
    build_sunglasses,
    build_travel_camera,
    build_wristwatch,
)
from finds_souvenirs import (
    build_ceramic_cat,
    build_gold_bar,
    build_moon_lamp,
    build_terminal_souvenir,
    build_toy_duck,
    build_toy_train,
)


BUILDERS = {
    "toy_duck": build_toy_duck,
    "sunglasses": build_sunglasses,
    "ski_gloves": build_ski_gloves,
    "terminal_souvenir": build_terminal_souvenir,
    "toy_train": build_toy_train,
    "moon_lamp": build_moon_lamp,
    "compass": build_compass,
    "flashlight": build_flashlight,
    "travel_camera": build_travel_camera,
    "headphones": build_headphones,
    "water_bottle": build_water_bottle,
    "travel_mug": build_travel_mug,
    "alarm_clock": build_alarm_clock,
    "wristwatch": build_wristwatch,
    "pocket_notebook": build_pocket_notebook,
    "folded_scarf": build_folded_scarf,
    "travel_umbrella": build_travel_umbrella,
    "postcard_set": build_postcard_set,
    "ceramic_cat": build_ceramic_cat,
    "toiletry_pouch": build_toiletry_pouch,
    "toilet_paper": build_toilet_paper,
    "gold_bar": build_gold_bar,
}


def build_find(root, kind):
    materials = {
        "dark": material("Graphite", "26323B", 0.52, 0.18),
        "rubber_dark": material("Matte rubber", "1D2328", 0.84, 0.02),
        "leather_dark": material("Dark leatherette", "24282C", 0.68, 0.04),
        "gloss_black": material("Gloss black", "14181C", 0.16, 0.05, coat=0.7),
        "steel": material("Satin aluminum", "B4C2CA", 0.30, 0.72),
        "brass": material("Brushed brass", "D0A854", 0.32, 0.78),
        "gold_metal": material("Polished gold", "E0B856", 0.22, 0.88),
        "gold_bullion": material("Bullion 24K gold", "F0C04A", 0.18, 0.96, coat=0.15),
        "gold_recess": material("Stamped gold", "D4A336", 0.34, 0.94),
        "paper_white": material("Soft tissue paper", "F6F3EC", 0.88, 0.0),
        "cardboard": material("Kraft cardboard", "A87E55", 0.86, 0.0),
        "blue": material("Denim blue", "4E7E98", 0.62, 0.05),
        "glass": material("Tinted glass", "2D4A5C", 0.14, 0.32),
        "glass_reflect": material("Polarized lens", "183140", 0.08, 0.62, coat=0.9),
        "crystal_glass": material("Crystal glass", "DCEFF7", 0.06, 0.08, alpha=0.25, coat=1.0),
        "laser_frost": material("Laser frost", "F4FBFF", 0.35, 0.0, emission=0.65),
        "teal": material("Petrol enamel", "448C86", 0.38, 0.12, coat=0.35),
        "teal_dark": material("Deep petrol", "2F6864", 0.52, 0.08),
        "teal_metal": material("Anodized teal", "3E8A84", 0.34, 0.58),
        "green": material("Sage enamel", "4F7F67", 0.42, 0.15),
        "brick": material("Brick red", "BC4D4F", 0.42, 0.08),
        "rose": material("Soft rose", "E69BA3", 0.32, 0.02, coat=0.5),
        "cream": material("Ivory", "F3E7D0", 0.58, 0.02),
        "ivory_gloss": material("Gloss ivory", "FAF4E8", 0.14, 0.0, coat=0.9),
        "porcelain": material("Glazed porcelain", "F6EFE2", 0.18, 0.02, coat=0.85),
        "warm": material("Caramel", "9C7152", 0.58, 0.04),
        "leather": material("Saddle leather", "7E5136", 0.62, 0.04),
        "walnut": material("Dark walnut", "523625", 0.55, 0.04),
        "orange": material("Aviation orange", "E57E3B", 0.36, 0.16),
        "yellow": material("Rubber duck yellow", "F6CC44", 0.32, 0.02, coat=0.4),
        "gold": material("Golden ochre", "DDA032", 0.48, 0.06),
        "purple": material("Plum wool", "805F82", 0.82, 0.0),
        "purple_dark": material("Deep plum", "5E4461", 0.78, 0.0),
        "moon_glow": material("Moon highland", "F9E9C0", 0.74, 0.0, emission=0.30),
        "moon_crater": material("Moon crater", "C9A97E", 0.85, 0.0, emission=0.08),
        "moon_maria": material("Moon maria", "DEC69C", 0.80, 0.0, emission=0.16),
    }
    BUILDERS[kind](root, materials)
