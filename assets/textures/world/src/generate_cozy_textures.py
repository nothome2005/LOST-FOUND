"""Generate weathered floor-marking and vintage airport sign textures."""

from pathlib import Path
import random
from PIL import Image, ImageDraw, ImageFont


OUT_DIR = Path(__file__).resolve().parents[1]
FONT_PATH = Path("C:/Windows/Fonts/bahnschrift.ttf")
FALLBACK_FONT = Path("C:/Windows/Fonts/arialbd.ttf")


def load_font(size: int) -> ImageFont.FreeTypeFont:
    path = FONT_PATH if FONT_PATH.exists() else FALLBACK_FONT
    font = ImageFont.truetype(str(path), size=size)
    try:
        # Bahnschrift supports weight axis via variation; bold looks crisp on stencils
        font.set_variation_by_axes([700, 100])
    except Exception:
        pass
    return font


def add_paint_weathering(img: Image.Image, seed: int, alpha_drop_chance: float = 0.16, scuff_strength: int = 36) -> Image.Image:
    """Apply subtle concrete-speckle paint wear and edge grain."""
    rng = random.Random(seed)
    w, h = img.size
    px = img.load()
    # Coarse grain patches
    for _ in range(int(w * h * 0.015)):
        cx = rng.randint(0, w - 1)
        cy = rng.randint(0, h - 1)
        rw = rng.randint(1, 5)
        rh = rng.randint(1, 4)
        fade = rng.uniform(0.55, 0.92) if rng.random() < alpha_drop_chance * 2.5 else rng.uniform(0.88, 1.0)
        delta = rng.randint(-scuff_strength, scuff_strength // 2)
        for dx in range(rw):
            for dy in range(rh):
                x = cx + dx
                y = cy + dy
                if 0 <= x < w and 0 <= y < h:
                    r, g, b, a = px[x, y]
                    if a > 0:
                        na = max(0, min(255, int(a * fade)))
                        nr = max(0, min(255, r + delta))
                        ng = max(0, min(255, g + delta))
                        nb = max(0, min(255, b + delta))
                        px[x, y] = (nr, ng, nb, na)
    # Fine concrete speckles
    for _ in range(int(w * h * 0.04)):
        x = rng.randint(0, w - 1)
        y = rng.randint(0, h - 1)
        r, g, b, a = px[x, y]
        if a > 12:
            if rng.random() < alpha_drop_chance:
                a = int(a * rng.uniform(0.25, 0.7))
            else:
                d = rng.randint(-18, 10)
                r = max(0, min(255, r + d))
                g = max(0, min(255, g + d))
                b = max(0, min(255, b + d))
            px[x, y] = (r, g, b, a)
    return img


def draw_suitcase_icon(draw: ImageDraw.ImageDraw, cx: int, cy: int, scale: float, color: tuple) -> None:
    """Draw a clean stenciled suitcase icon centered at (cx, cy)."""
    bw = int(76 * scale)
    bh = int(50 * scale)
    x0, y0 = cx - bw // 2, cy - bh // 2 + int(6 * scale)
    x1, y1 = cx + bw // 2, cy + bh // 2 + int(6 * scale)
    r = max(4, int(8 * scale))
    draw.rounded_rectangle([x0, y0, x1, y1], radius=r, fill=color)
    # Handle cutout / top loop
    hw = int(30 * scale)
    hh = int(14 * scale)
    lw = max(3, int(6 * scale))
    draw.rounded_rectangle([cx - hw // 2, y0 - hh, cx + hw // 2, y0 + lw], radius=max(2, int(4 * scale)), outline=color, width=lw)
    # Stencil strap vertical slits (cut out with transparent if RGBA)
    gap = max(2, int(5 * scale))
    s_off = int(18 * scale)
    cut = (0, 0, 0, 0) if len(color) == 4 else (46, 48, 44)
    draw.rectangle([cx - s_off - gap // 2, y0 + 2, cx - s_off + gap // 2, y1 - 2], fill=cut)
    draw.rectangle([cx + s_off - gap // 2, y0 + 2, cx + s_off + gap // 2, y1 - 2], fill=cut)


def draw_airplane_icon(draw: ImageDraw.ImageDraw, cx: int, cy: int, size: float, color: tuple, angle_deg: float = -30.0) -> None:
    """Draw a clean stylized top-down/angled airport airplane silhouette."""
    import math
    rad = math.radians(angle_deg)
    ca, sa = math.cos(rad), math.sin(rad)

    def pt(x: float, y: float) -> tuple[float, float]:
        rx = x * ca - y * sa
        ry = x * sa + y * ca
        return (cx + rx * size, cy + ry * size)

    # Fuselage + swept wings + tail (facing +X in local coords)
    poly = [
        pt(0.95, 0.0),
        pt(0.65, 0.11),
        pt(0.22, 0.13),
        pt(-0.18, 0.85),
        pt(-0.36, 0.85),
        pt(-0.14, 0.13),
        pt(-0.62, 0.10),
        pt(-0.84, 0.36),
        pt(-0.96, 0.36),
        pt(-0.82, 0.0),
        pt(-0.96, -0.36),
        pt(-0.84, -0.36),
        pt(-0.62, -0.10),
        pt(-0.14, -0.13),
        pt(-0.36, -0.85),
        pt(-0.18, -0.85),
        pt(0.22, -0.13),
        pt(0.65, -0.11),
    ]
    draw.polygon(poly, fill=color)


def make_chevrons() -> None:
    w, h = 512, 512
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    col = (228, 215, 186, 215)
    for y_off in (170, 320):
        pts = [
            (116, y_off + 65),
            (256, y_off - 45),
            (396, y_off + 65),
            (396, y_off + 125),
            (256, y_off + 15),
            (116, y_off + 125),
        ]
        draw.polygon(pts, fill=col)
    add_paint_weathering(img, seed=101, alpha_drop_chance=0.20, scuff_strength=28)
    img.save(OUT_DIR / "floor_marking_chevrons.png")


def make_intake_marking() -> None:
    w, h = 1024, 1024
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    col = (216, 161, 54, 220)
    margin = 42
    stroke = 24
    # Outer yellow box border (top, left, right, bottom)
    draw.rectangle([margin, margin, w - margin, margin + stroke], fill=col)
    draw.rectangle([margin, margin, margin + stroke, h - margin], fill=col)
    draw.rectangle([w - margin - stroke, margin, w - margin, h - margin], fill=col)
    # Hazard band along the bottom-front edge (below text)
    band_top = h - 132
    band_bot = h - margin
    draw.rectangle([margin, band_top, w - margin, band_top + 14], fill=col)
    draw.rectangle([margin, band_bot - 14, w - margin, band_bot], fill=col)
    # Diagonal stripes inside hazard band
    stripe_img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(stripe_img)
    for sx in range(-200, w + 200, 76):
        sdraw.polygon([
            (sx, band_bot - 10),
            (sx + 38, band_bot - 10),
            (sx + 92, band_top + 10),
            (sx + 54, band_top + 10),
        ], fill=col)
    mask = Image.new("L", (w, h), 0)
    mdraw = ImageDraw.Draw(mask)
    mdraw.rectangle([margin + stroke, band_top + 12, w - margin - stroke, band_bot - 12], fill=255)
    img.paste(stripe_img, (0, 0), mask)

    # Suitcase icon and INTAKE label near front-bottom above hazard band
    draw = ImageDraw.Draw(img)
    draw_suitcase_icon(draw, w // 2, band_top - 165, 1.35, col)
    font = load_font(98)
    draw.text((w // 2, band_top - 70), "INTAKE", fill=col, font=font, anchor="mm")

    add_paint_weathering(img, seed=202, alpha_drop_chance=0.22, scuff_strength=34)
    img.save(OUT_DIR / "floor_marking_intake.png")


def make_workbench_marking() -> None:
    w, h = 1024, 1024
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    col = (106, 153, 84, 210)
    margin = 42
    stroke = 22
    # Left, top, bottom, and partial right border framing workbench floor zone
    draw.rectangle([margin, margin, w - margin, margin + stroke], fill=col)
    draw.rectangle([margin, margin, margin + stroke, h - margin], fill=col)
    draw.rectangle([margin, h - margin - stroke, w - margin, h - margin], fill=col)
    draw.rectangle([w - margin - stroke, margin, w - margin, h - margin], fill=col)

    # Suitcase icon and WORKBENCH / INSPECTION near front (+Z / bottom)
    draw_suitcase_icon(draw, 330, h - 255, 1.05, col)
    font = load_font(74)
    draw.multiline_text((330, h - 138), "WORKBENCH\nINSPECTION", fill=col, font=font, anchor="mm", align="center", spacing=6)

    add_paint_weathering(img, seed=303, alpha_drop_chance=0.22, scuff_strength=32)
    img.save(OUT_DIR / "floor_marking_workbench.png")


def _add_card_surface_wear(img: Image.Image, seed: int, strength: int = 12) -> Image.Image:
    rng = random.Random(seed)
    w, h = img.size
    px = img.load()
    for _ in range(int(w * h * 0.035)):
        x = rng.randint(0, w - 1)
        y = rng.randint(0, h - 1)
        r, g, b = px[x, y]
        d = rng.randint(-strength, strength)
        px[x, y] = (max(0, min(255, r + d)), max(0, min(255, g + d)), max(0, min(255, b + d)))
    return img


def make_sign_incoming() -> None:
    w, h = 1024, 512
    bg = (46, 48, 44)
    gold = (216, 161, 54)
    cream = (234, 212, 156)
    img = Image.new("RGB", (w, h), bg)
    draw = ImageDraw.Draw(img)
    # Inner chamfered ochre border
    draw.rounded_rectangle([24, 24, w - 24, h - 24], radius=16, outline=gold, width=10)
    # Subtle circular badge on left for airplane
    draw.ellipse([74, 118, 342, 386], outline=gold, width=7)
    draw_airplane_icon(draw, 208, 252, 112.0, gold, angle_deg=-26.0)
    # Bold vintage lettering on right
    font = load_font(112)
    draw.multiline_text((655, 254), "INCOMING\nBAGGAGE", fill=cream, font=font, anchor="mm", align="center", spacing=14)
    # Corner rivets
    for rx, ry in ((46, 46), (w - 46, 46), (46, h - 46), (w - 46, h - 46)):
        draw.ellipse([rx - 7, ry - 7, rx + 7, ry + 7], fill=(120, 118, 110))
    _add_card_surface_wear(img, seed=404, strength=10)
    img.save(OUT_DIR / "sign_incoming_baggage.png")


def make_sign_archive() -> None:
    w, h = 1024, 256
    bg = (46, 48, 44)
    cream = (232, 221, 194)
    gold = (216, 161, 54)
    img = Image.new("RGB", (w, h), bg)
    draw = ImageDraw.Draw(img)
    draw.rectangle([14, 14, w - 14, h - 14], outline=cream, width=6)
    draw_airplane_icon(draw, 190, h // 2, 66.0, gold, angle_deg=-22.0)
    font = load_font(126)
    draw.text((590, h // 2 + 4), "ARCHIVE", fill=cream, font=font, anchor="mm")
    _add_card_surface_wear(img, seed=505, strength=10)
    img.save(OUT_DIR / "sign_archive.png")


def make_sign_claims() -> None:
    w, h = 512, 192
    paper = (234, 224, 200)
    ink = (42, 42, 38)
    red = (182, 56, 44)
    img = Image.new("RGB", (w, h), paper)
    draw = ImageDraw.Draw(img)
    draw.rectangle([8, 8, w - 8, h - 8], outline=(168, 152, 124), width=4)
    draw_airplane_icon(draw, 108, h // 2 + 2, 44.0, ink, angle_deg=-24.0)
    font = load_font(82)
    draw.text((314, h // 2 + 4), "CLAIMS", fill=ink, font=font, anchor="mm")
    for tx, ty in ((32, 30), (w - 32, 30)):
        draw.ellipse([tx - 9, ty - 9, tx + 9, ty + 9], fill=red)
    _add_card_surface_wear(img, seed=606, strength=8)
    img.save(OUT_DIR / "sign_claims.png")


if __name__ == "__main__":
    make_chevrons()
    make_intake_marking()
    make_workbench_marking()
    make_sign_incoming()
    make_sign_archive()
    make_sign_claims()
    print("Generated all 6 cozy textures in", OUT_DIR)
