"""Raster dossier decorations: ink stamps, coffee ring, ruled-paper tile.

Godot's SVG importer does not render <text>, so Cyrillic stamp lettering is
baked into PNG here with a worn-ink alpha mask.

Run: python assets/textures/ui/src/build_stamps.py
"""

import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(os.path.join(HERE, ".."))
INK = (172, 52, 34)
FONT_DIR = "C:/Windows/Fonts"


def font(name, size):
    return ImageFont.truetype(os.path.join(FONT_DIR, name), size)


def smooth_noise(width, height, cells, seed):
    rng = np.random.default_rng(seed)
    small = rng.random((cells, cells)).astype(np.float32)
    img = Image.fromarray((small * 255).astype(np.uint8)).resize(
        (width, height), Image.BICUBIC
    )
    return np.asarray(img).astype(np.float32) / 255.0


def wear(img, seed, base=0.62):
    """Multiply alpha by worn-ink mask: broad fades plus fine speckle loss."""
    width, height = img.size
    broad = smooth_noise(width, height, 7, seed)
    fine = smooth_noise(width, height, 90, seed + 1)
    mask = base + (1.0 - base) * broad
    mask = np.where(fine > 0.78, mask * 0.25, mask)
    mask = np.where(fine < 0.12, mask * 0.55, mask)
    arr = np.asarray(img).astype(np.float32)
    arr[..., 3] *= np.clip(mask, 0.0, 1.0)
    return Image.fromarray(arr.astype(np.uint8))


def circular_text(draw_img, text, center, radius, fnt, bottom=False):
    measure = ImageDraw.Draw(draw_img)
    widths = [measure.textlength(ch, font=fnt) for ch in text]
    total = sum(widths) / radius
    theta = math.pi + total / 2 if bottom else -total / 2
    step = -1 if bottom else 1
    for ch, w in zip(text, widths):
        arc = w / radius
        mid = theta + step * arc / 2
        x = center[0] + math.sin(mid) * radius
        y = center[1] - math.cos(mid) * radius
        glyph = Image.new("RGBA", (int(w) + 24, fnt.size + 24), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glyph)
        gd.text((12, 6), ch, font=fnt, fill=INK + (255,))
        rot = math.degrees(mid) if not bottom else math.degrees(mid) - 180.0
        glyph = glyph.rotate(-rot, resample=Image.BICUBIC, expand=True)
        draw_img.alpha_composite(glyph, (int(x - glyph.size[0] / 2), int(y - glyph.size[1] / 2)))
        theta += step * arc


def build_seal():
    size = 512
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = (size / 2, size / 2)
    d.ellipse([16, 16, size - 16, size - 16], outline=INK + (255,), width=7)
    d.ellipse([34, 34, size - 34, size - 34], outline=INK + (255,), width=3)
    d.ellipse([150, 150, size - 150, size - 150], outline=INK + (255,), width=3)
    circular_text(img, "СЛУЖБА ПОТЕРЯННОГО БАГАЖА", c, 196, font("courbd.ttf", 40))
    circular_text(img, "ТЕРМИНАЛ 04 · УЧЁТ", c, 196, font("courbd.ttf", 40), bottom=True)
    plane = [
        (0, -78), (9, -34), (66, 8), (66, 22), (9, 10), (7, 46), (26, 62),
        (26, 74), (0, 66), (-26, 74), (-26, 62), (-7, 46), (-9, 10),
        (-66, 22), (-66, 8), (-9, -34),
    ]
    d.polygon([(c[0] + px, c[1] - 18 + py) for px, py in plane], fill=INK + (255,))
    d.text((c[0], c[1] + 96), "№ 04", font=font("courbd.ttf", 44), fill=INK + (255,), anchor="mm")
    for angle in (90, 270):
        x = c[0] + math.sin(math.radians(angle)) * 196
        y = c[1] - math.cos(math.radians(angle)) * 196
        d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=INK + (255,))
    wear(img, 11).save(os.path.join(OUT, "stamp_seal.png"))
    print("wrote stamp_seal.png")


def build_pause_stamp():
    w, h = 640, 220
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([6, 6, w - 6, h - 6], outline=INK + (255,), width=6)
    d.rectangle([18, 18, w - 18, h - 18], outline=INK + (255,), width=2)
    title = "ПЕРЕРЫВ"
    fnt = font("courbd.ttf", 86)
    spacing = 14
    widths = [d.textlength(ch, font=fnt) for ch in title]
    total = sum(widths) + spacing * (len(title) - 1)
    x = (w - total) / 2
    for ch, cw in zip(title, widths):
        d.text((x, 46), ch, font=fnt, fill=INK + (255,))
        x += cw + spacing
    d.line([40, 152, w - 40, 152], fill=INK + (255,), width=2)
    d.text((w / 2, 178), "СМЕНА ПРИОСТАНОВЛЕНА", font=font("courbd.ttf", 26),
           fill=INK + (255,), anchor="mm")
    wear(img, 23, base=0.55).save(os.path.join(OUT, "stamp_pause.png"))
    print("wrote stamp_pause.png")


def build_coffee_ring():
    size = 512
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = (size / 2, size / 2)
    brown = (96, 64, 32)
    d.ellipse([52, 52, size - 52, size - 52], outline=brown + (200,), width=16)
    d.ellipse([70, 70, size - 70, size - 70], outline=brown + (90,), width=5)
    d.arc([48, 48, size - 48, size - 48], 20, 130, fill=brown + (230,), width=22)
    d.ellipse([300, 40, 340, 78], fill=brown + (120,))
    d.ellipse([96, 400, 122, 426], fill=brown + (100,))
    img = img.filter(ImageFilter.GaussianBlur(1.2))
    arr = np.asarray(img).astype(np.float32)
    mask = smooth_noise(size, size, 6, 31)
    arr[..., 3] *= np.clip(0.25 + mask * 1.1, 0.0, 1.0)
    Image.fromarray(arr.astype(np.uint8)).save(os.path.join(OUT, "coffee_ring.png"))
    print("wrote coffee_ring.png")


def build_rules_tile():
    img = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.line([0, 31, 64, 31], fill=(233, 221, 194, 13), width=1)
    img.save(os.path.join(OUT, "paper_rules.png"))
    print("wrote paper_rules.png")


if __name__ == "__main__":
    build_seal()
    build_pause_stamp()
    build_coffee_ring()
    build_rules_tile()