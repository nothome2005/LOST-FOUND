"""Generate industrial hazard placards and analog pressure gauge dial for gas cylinders."""

import math
import os
from pathlib import Path
import random

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
TEXTURES_DIR = HERE.parent
RESOURCES_DIR = HERE.parents[3] / "resources" / "materials" / "world"


def _load_font(size: int) -> ImageFont.FreeTypeFont:
    for path in (
        r"C:\Windows\Fonts\segoeuib.ttf",
        r"C:\Windows\Fonts\arialbd.ttf",
        r"C:\Windows\Fonts\bahnschrift.ttf",
    ):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def _weather_label(img: Image.Image, seed: int) -> Image.Image:
    rng = random.Random(seed)
    w, h = img.size
    px = img.load()
    # Edge wear & subtle grime speckles
    for _ in range(int(w * h * 0.025)):
        x = rng.randint(0, w - 1)
        y = rng.randint(0, h - 1)
        r, g, b, a = px[x, y]
        if a > 32:
            d = rng.randint(-26, 8)
            if x < 16 or x > w - 17 or y < 16 or y > h - 17:
                if rng.random() < 0.25:
                    a = int(a * rng.uniform(0.35, 0.85))
            px[x, y] = (
                max(0, min(255, r + d)),
                max(0, min(255, g + d)),
                max(0, min(255, b + d)),
                a,
            )
    return img


def _draw_hazard_diamond(draw: ImageDraw.ImageDraw, cx: int, cy: int, half: int, fill_col: tuple, border_col: tuple) -> None:
    pts = [(cx, cy - half), (cx + half, cy), (cx, cy + half), (cx - half, cy)]
    draw.polygon(pts, fill=fill_col)
    draw.line(pts + [pts[0]], fill=border_col, width=10)
    # Flame / hazard exclamation glyph inside diamond
    flame = [
        (cx, cy - int(half * 0.52)),
        (cx + int(half * 0.26), cy + int(half * 0.06)),
        (cx + int(half * 0.14), cy + int(half * 0.42)),
        (cx - int(half * 0.14), cy + int(half * 0.42)),
        (cx - int(half * 0.26), cy + int(half * 0.06)),
    ]
    draw.polygon(flame, fill=border_col)
    draw.rectangle([cx - int(half * 0.28), cy + int(half * 0.50), cx + int(half * 0.28), cy + int(half * 0.58)], fill=border_col)


def generate_red_cylinder_decal() -> None:
    """White/red DANGER FLAMMABLE GAS industrial placard."""
    w, h = 512, 640
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Outer off-white vinyl placard
    draw.rounded_rectangle([12, 12, w - 12, h - 12], radius=16, fill=(236, 231, 218, 255), outline=(42, 40, 36, 255), width=6)
    # Red top DANGER header
    draw.rounded_rectangle([24, 24, w - 24, 134], radius=10, fill=(192, 44, 34, 255))
    font_hdr = _load_font(68)
    draw.text((w // 2, 79), "DANGER", fill=(246, 242, 232, 255), font=font_hdr, anchor="mm")

    # Central hazard diamond
    _draw_hazard_diamond(draw, w // 2, 310, 128, (232, 182, 36, 255), (26, 24, 22, 255))

    # Bold sub-label & specification lines
    font_sub = _load_font(44)
    draw.text((w // 2, 488), "FLAMMABLE GAS", fill=(26, 24, 22, 255), font=font_sub, anchor="mm")
    font_sm = _load_font(28)
    draw.text((w // 2, 540), "UN 1075 · PRESSURIZED", fill=(54, 52, 48, 255), font=font_sm, anchor="mm")
    draw.rectangle([48, 574, w - 48, 594], fill=(192, 44, 34, 255))

    _weather_label(img, 701)
    img.save(TEXTURES_DIR / "gas_decal_red.png")


def generate_grey_cylinder_decal() -> None:
    """White/orange WARNING COMPRESSED GAS industrial placard."""
    w, h = 512, 640
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    draw.rounded_rectangle([12, 12, w - 12, h - 12], radius=16, fill=(232, 227, 214, 255), outline=(42, 40, 36, 255), width=6)
    draw.rounded_rectangle([24, 24, w - 24, 134], radius=10, fill=(214, 108, 26, 255))
    font_hdr = _load_font(60)
    draw.text((w // 2, 79), "WARNING", fill=(246, 242, 232, 255), font=font_hdr, anchor="mm")

    # Yellow hazard triangle
    cx, cy, half = w // 2, 305, 118
    tri = [(cx, cy - half), (cx + half, cy + int(half * 0.85)), (cx - half, cy + int(half * 0.85))]
    draw.polygon(tri, fill=(234, 182, 34, 255))
    draw.line(tri + [tri[0]], fill=(24, 24, 22, 255), width=12, joint="curve")
    # Exclamation bar inside triangle
    draw.rectangle([cx - 11, cy - 52, cx + 11, cy + 24], fill=(24, 24, 22, 255))
    draw.ellipse([cx - 12, cy + 40, cx + 12, cy + 64], fill=(24, 24, 22, 255))

    font_sub = _load_font(40)
    draw.text((w // 2, 488), "COMPRESSED GAS", fill=(26, 24, 22, 255), font=font_sub, anchor="mm")
    font_sm = _load_font(28)
    draw.text((w // 2, 540), "HIGH PRESSURE · KEEP DRY", fill=(54, 52, 48, 255), font=font_sm, anchor="mm")
    draw.rectangle([48, 574, w - 48, 594], fill=(38, 40, 42, 255))

    _weather_label(img, 702)
    img.save(TEXTURES_DIR / "gas_decal_grey.png")


def generate_pressure_gauge_dial() -> None:
    """High-pressure analog gas regulator dial face (0..3000 PSI)."""
    size = 512
    img = Image.new("RGBA", (size, size), (236, 233, 224, 255))
    draw = ImageDraw.Draw(img)
    cx = cy = size // 2
    draw.ellipse([16, 16, size - 16, size - 16], fill=(244, 240, 230, 255), outline=(44, 46, 48, 255), width=12)
    draw.arc([68, 68, size - 68, size - 68], start=280, end=330, fill=(196, 44, 34, 255), width=18)

    for i in range(21):
        ang_deg = -135 + i * (270.0 / 20.0)
        rad = math.radians(ang_deg - 90.0)
        major = (i % 5 == 0)
        r_out = 200
        r_in = 158 if major else 178
        x0, y0 = cx + r_in * math.cos(rad), cy + r_in * math.sin(rad)
        x1, y1 = cx + r_out * math.cos(rad), cy + r_out * math.sin(rad)
        draw.line([(x0, y0), (x1, y1)], fill=(24, 26, 28, 255), width=8 if major else 4)

    font_lbl = _load_font(44)
    draw.text((cx, cy + 78), "PSI", fill=(36, 38, 40, 255), font=font_lbl, anchor="mm")

    # Pointer needle at ~1600 PSI
    n_rad = math.radians(18.0 - 90.0)
    nx, ny = cx + 170 * math.cos(n_rad), cy + 170 * math.sin(n_rad)
    draw.line([(cx, cy), (nx, ny)], fill=(26, 26, 28, 255), width=10)
    draw.ellipse([cx - 22, cy - 22, cx + 22, cy + 22], fill=(168, 128, 48, 255), outline=(36, 38, 40, 255), width=4)

    img.save(TEXTURES_DIR / "gas_gauge_dial.png")


if __name__ == "__main__":
    generate_red_cylinder_decal()
    generate_grey_cylinder_decal()
    generate_pressure_gauge_dial()
    print("Generated gas cylinder decals and gauge dial.")
