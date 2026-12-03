"""Generate tactile paper textures, torn sheets, masking tape, ink splatters,
desk props, and all 24 fine-line technical SVG icons for the Godot Tech Tree UI.

Outputs to: assets/textures/ui/tech_tree/
"""

import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.abspath(os.path.join(HERE, "..", "tech_tree"))
ICONS_DIR = os.path.join(OUT_DIR, "icons")
PROPS_DIR = os.path.join(OUT_DIR, "props")

os.makedirs(ICONS_DIR, exist_ok=True)
os.makedirs(PROPS_DIR, exist_ok=True)


def make_paper_tile(size: int, base_rgb: tuple[int, int, int], seed: int,
                    clouds: int, speckles: int, fibers: int, stains: int) -> Image.Image:
    rng = random.Random(seed)
    img = Image.new("RGBA", (size, size), (*base_rgb, 255))
    overlay = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)

    # Mottled pulp clouds (wrapped across edges for seamless tiling)
    for _ in range(clouds):
        x = rng.uniform(0, size)
        y = rng.uniform(0, size)
        r = rng.uniform(22, 68)
        dark = rng.random() > 0.45
        col = (72, 48, 22, rng.randint(6, 14)) if dark else (255, 246, 226, rng.randint(6, 14))
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                draw.ellipse((x + ox - r, y + oy - r, x + ox + r, y + oy + r), fill=col)

    overlay = overlay.filter(ImageFilter.GaussianBlur(radius=14))
    img = Image.alpha_composite(img, overlay)

    grain = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grain)

    # Speckles
    for _ in range(speckles):
        x = rng.uniform(0, size)
        y = rng.uniform(0, size)
        s = rng.uniform(0.8, 2.0)
        dark = rng.random() > 0.35
        col = (58, 38, 18, rng.randint(12, 34)) if dark else (255, 248, 232, rng.randint(14, 28))
        gd.rectangle((x, y, x + s, y + s), fill=col)

    # Short organic paper fibers
    for _ in range(fibers):
        x = rng.uniform(0, size)
        y = rng.uniform(0, size)
        ang = rng.uniform(0, math.tau)
        length = rng.uniform(4, 13)
        mx = x + math.cos(ang + 0.25) * length * 0.5
        my = y + math.sin(ang + 0.25) * length * 0.5
        ex = x + math.cos(ang) * length
        ey = y + math.sin(ang) * length
        dark = rng.random() > 0.42
        col = (68, 44, 20, rng.randint(14, 28)) if dark else (255, 246, 226, rng.randint(14, 28))
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                if -20 <= x + ox <= size + 20 and -20 <= y + oy <= size + 20:
                    gd.line(((x + ox, y + oy), (mx + ox, my + oy), (ex + ox, ey + oy)), fill=col, width=1)

    # Age spots
    spot_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    sd = ImageDraw.Draw(spot_layer)
    for _ in range(stains):
        x = rng.uniform(0, size)
        y = rng.uniform(0, size)
        r = rng.uniform(6, 18)
        sd.ellipse((x - r, y - r, x + r, y + r), fill=(88, 56, 24, rng.randint(10, 20)))
    spot_layer = spot_layer.filter(ImageFilter.GaussianBlur(radius=6))

    img = Image.alpha_composite(img, grain)
    img = Image.alpha_composite(img, spot_layer)
    return img.convert("RGB")


def make_ruled_paper_tile(paper_tile: Image.Image, line_step: int = 24) -> Image.Image:
    img = paper_tile.copy().convert("RGBA")
    draw = ImageDraw.Draw(img)
    w, h = img.size
    for y in range(line_step - 1, h, line_step):
        draw.line((0, y, w, y), fill=(75, 102, 134, 48), width=1)
    return img.convert("RGB")


def make_torn_notebook_sheet(paper_tile: Image.Image) -> Image.Image:
    w, h = 320, 270
    rng = random.Random(42)
    tiled = Image.new("RGBA", (w, h))
    tiled.paste(paper_tile.resize((320, 320)), (0, 0))
    draw = ImageDraw.Draw(tiled)

    # Horizontal rules + left red margin
    for y in range(22, h, 21):
        draw.line((0, y, w, y), fill=(75, 102, 134, 52), width=1)
    draw.line((24, 0, 24, h), fill=(186, 68, 62, 82), width=2)

    # Organic torn polygon mask
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    pts = []
    for x in range(8, w - 8, 12):
        pts.append((x, 4 + rng.uniform(-3, 3)))
    for y in range(8, h - 8, 12):
        pts.append((w - 5 + rng.uniform(-3, 3), y))
    for x in range(w - 8, 8, -12):
        pts.append((x, h - 5 + rng.uniform(-3, 3)))
    for y in range(h - 8, 8, -12):
        pts.append((5 + rng.uniform(-3, 3), y))
    md.polygon(pts, fill=255)

    # Border & shadow
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.polygon([(px + 3, py + 4) for px, py in pts], fill=(24, 16, 8, 72))
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=4))

    tiled.putalpha(mask)
    edge = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ed = ImageDraw.Draw(edge)
    ed.polygon(pts, outline=(145, 130, 108, 180), width=1)
    out = Image.alpha_composite(shadow, tiled)
    out = Image.alpha_composite(out, edge)
    return out


def make_torn_header_strip(paper_tile: Image.Image) -> Image.Image:
    w, h = 580, 76
    rng = random.Random(19)
    sheet = Image.new("RGBA", (w, h))
    sheet.paste(paper_tile.resize((580, 580)), (0, 0))
    pts = [(6, 4), (w - 16, 4)]
    for y in range(10, h - 8, 8):
        pts.append((w - 16 + rng.uniform(-6, 5), y))
    pts.extend([(w - 16, h - 6), (6, h - 6)])

    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    sheet.putalpha(mask)

    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).polygon([(x + 3, y + 4) for x, y in pts], fill=(26, 18, 8, 85))
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=3.5))

    edge = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(edge).polygon(pts, outline=(156, 140, 118, 210), width=1)
    return Image.alpha_composite(Image.alpha_composite(shadow, sheet), edge)


def make_serrated_receipt(paper_tile: Image.Image) -> Image.Image:
    w, h = 196, 78
    sheet = Image.new("RGBA", (w, h))
    sheet.paste(paper_tile.resize((256, 256)), (0, 0))
    pts = []
    step = 10
    for i, x in enumerate(range(6, w - 6, step)):
        pts.append((x, 4 if i % 2 == 0 else 10))
    pts.extend([(w - 6, h - 6), (6, h - 6)])

    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    sheet.putalpha(mask)

    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).polygon([(x + 2, y + 4) for x, y in pts], fill=(24, 15, 6, 88))
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=3))

    edge = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ed = ImageDraw.Draw(edge)
    ed.polygon(pts, outline=(162, 146, 124, 210), width=1)
    # Red staple at top center
    ed.rectangle((w // 2 - 12, 9, w // 2 + 12, 13), fill=(182, 46, 36, 240))
    return Image.alpha_composite(Image.alpha_composite(shadow, sheet), edge)


def make_masking_tape() -> Image.Image:
    w, h = 112, 34
    rng = random.Random(77)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pts = [(6, 5)]
    pts.append((w - 6, 5))
    for y in range(8, h - 6, 5):
        pts.append((w - 6 + rng.uniform(-3, 2), y))
    pts.append((w - 6, h - 6))
    pts.append((6, h - 6))
    for y in range(h - 9, 6, -5):
        pts.append((6 + rng.uniform(-2, 3), y))

    tape = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    td = ImageDraw.Draw(tape)
    td.polygon(pts, fill=(236, 224, 188, 165), outline=(165, 148, 114, 125))
    for y in range(7, h - 7, 3):
        td.line((9, y, w - 9, y), fill=(255, 248, 226, 28), width=1)
    return Image.alpha_composite(img, tape)


def make_ink_splatter() -> Image.Image:
    w, h = 180, 110
    rng = random.Random(303)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    clusters = [(44, 58, 7), (72, 46, 4.5), (105, 62, 5.2), (130, 48, 3.2)]
    for cx, cy, cr in clusters:
        d.ellipse((cx - cr, cy - cr, cx + cr, cy + cr), fill=(26, 20, 15, 110))
    for _ in range(34):
        x = rng.uniform(14, w - 14)
        y = rng.uniform(14, h - 14)
        r = rng.uniform(1.0, 3.2)
        d.ellipse((x - r, y - r, x + r, y + r), fill=(26, 20, 15, rng.randint(55, 115)))
    return img


def make_creases() -> tuple[Image.Image, Image.Image]:
    # Vertical folder spine crease
    vw, vh = 64, 128
    vimg = Image.new("RGBA", (vw, vh), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vimg)
    for x in range(vw):
        dist = abs(x - vw * 0.5) / (vw * 0.5)
        if x < vw * 0.5:
            alpha = int(max(0.0, (1.0 - dist * 1.15)) * 78)
            vd.line((x, 0, x, vh), fill=(40, 25, 10, alpha))
        elif x < vw * 0.58:
            alpha = int(max(0.0, 1.0 - (x - vw * 0.5) / (vw * 0.08)) * 42)
            vd.line((x, 0, x, vh), fill=(255, 240, 210, alpha))
        else:
            alpha = int(max(0.0, (1.0 - dist * 1.25)) * 45)
            vd.line((x, 0, x, vh), fill=(40, 25, 10, alpha))

    # Horizontal fold crease
    hw, hh = 128, 18
    himg = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))
    hd = ImageDraw.Draw(himg)
    for y in range(hh):
        if y < 8:
            alpha = int((y / 7.0) * 72)
            hd.line((0, y, hw, y), fill=(40, 25, 10, alpha))
        else:
            alpha = int((1.0 - (y - 8) / 10.0) * 52)
            hd.line((0, y, hw, y), fill=(255, 240, 210, alpha))
    return vimg, himg


ICONS: dict[str, str] = {
    "turtle": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="42" cy="43" rx="28" ry="3.2" fill="#2d2012" fill-opacity="0.14" stroke="none"/>
      <ellipse cx="22" cy="36" rx="4.2" ry="4.5" fill="#e5d7be" stroke-width="1.2"/>
      <ellipse cx="22" cy="36" rx="1.6" ry="1.8" fill="#1c1611" stroke="none"/>
      <ellipse cx="56" cy="32" rx="4.2" ry="4.5" fill="#e5d7be" stroke-width="1.2"/>
      <ellipse cx="56" cy="32" rx="1.6" ry="1.8" fill="#1c1611" stroke="none"/>
      <path d="M12 28 L42 17 L66 24 L36 35 Z" fill="#fff8eb" fill-opacity="0.7" stroke-width="1.2"/>
      <path d="M12 28 V32 L36 39 L66 28 V24" fill="#a88e66" fill-opacity="0.45" stroke-width="1.2"/>
      <path d="M36 35 V39 M16 30 V33 M21 31.5 V34.5 M26 33 V36 M31 34.5 V37.5" stroke-width="0.9"/>
      <ellipse cx="38" cy="39" rx="4.4" ry="4.6" fill="#e5d7be" stroke-width="1.2"/>
      <ellipse cx="38" cy="39" rx="1.7" ry="1.8" fill="#1c1611" stroke="none"/>
      <path d="M44 24 V16 L53 12 L62 15 V23 L53 26 Z" fill="#ebdcc0" fill-opacity="0.85" stroke-width="1.2"/>
      <path d="M44 16 L53 19 L62 15 M53 19 V26" stroke-width="1"/>
      <path d="M47 15 L53 12.8 L59 14.8 L53 17 Z" fill="#f5efe2" stroke-width="0.85"/>
      <path d="M18 25 V17 L30 12 L40 15 V23 L28 28 Z" fill="#f5efe2" stroke-width="1.2"/>
      <path d="M18 17 L28 20 L40 15 M28 20 V28" stroke-width="1"/>
      <path d="M23 15 L33 18 M25 14 V12 L30 10.5 V12.5" stroke-width="0.9"/>
    </svg>""",
    "turtle_capacity_2": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="40" cy="44" rx="28" ry="3" fill="#2d2012" fill-opacity="0.14" stroke="none"/>
      <path d="M10 35 L40 24 L70 33 L40 43 Z" fill="#b49870" fill-opacity="0.45" stroke-width="1.2"/>
      <path d="M10 35 V38 L40 46 L70 36 V33" stroke-width="1.15"/>
      <path d="M16 32 V17 L29 12 L38 15 V30 L25 35 Z" fill="#f5efe2" stroke-width="1.2"/>
      <path d="M16 17 L25 20 L38 15 M25 20 V35" stroke-width="1"/>
      <path d="M41 33 V18 L54 13 L63 16 V31 L50 36 Z" fill="#ebdcc0" stroke-width="1.2"/>
      <path d="M41 18 L50 21 L63 16 M50 21 V36" stroke-width="1"/>
      <path d="M25 13 V10.5 L30 9.5 V12 M50 14 V11.5 L55 10.5 V13" stroke-width="0.9"/>
    </svg>""",
    "turtle_capacity_3": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="40" cy="45" rx="29" ry="3" fill="#2d2012" fill-opacity="0.14" stroke="none"/>
      <path d="M11 36 L40 26 L69 34 L40 44 Z" fill="#a88e66" fill-opacity="0.45" stroke-width="1.15"/>
      <path d="M15 34 V22 L28 17 L38 20 V32 L25 37 Z" fill="#f5efe2" stroke-width="1.15"/>
      <path d="M15 22 L25 25 L38 20 M25 25 V37" stroke-width="0.95"/>
      <path d="M41 34 V22 L54 17 L64 20 V32 L51 37 Z" fill="#ebdcc0" stroke-width="1.15"/>
      <path d="M41 22 L51 25 L64 20 M51 25 V37" stroke-width="0.95"/>
      <path d="M21 19 V9 L34 4 L43 7 V17 L30 22 Z" fill="#f5efe2" stroke-width="1.15"/>
      <path d="M21 9 L30 12 L43 7 M30 12 V22" stroke-width="0.95"/>
      <path d="M44 19 V10 L56 6 L63 8 V17 L51 21 Z" fill="#ebdcc0" stroke-width="1.15"/>
      <path d="M44 10 L51 12 L63 8 M51 12 V21" stroke-width="0.95"/>
    </svg>""",
    "turtle_speed_2": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <circle cx="42" cy="26" r="18" fill="#ebdcc0" stroke-width="1.25"/>
      <circle cx="42" cy="26" r="14.5" fill="#f5efe2" stroke-width="1"/>
      <path d="M42 13 V16 M31 18 L33 20 M53 18 L51 20 M28 26 H31 M53 26 H56" stroke-width="1"/>
      <path d="M42 26 L51 17" stroke="#a62f25" stroke-width="1.6"/>
      <circle cx="42" cy="26" r="2.2" fill="#1c1611"/>
      <path d="M10 21 H20 M7 26 H18 M11 31 H20" stroke-width="1"/>
    </svg>""",
    "turtle_speed_3": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M14 19 L38 11 L52 16 V32 L28 40 L14 35 Z" fill="#ebdcc0" stroke-width="1.2"/>
      <path d="M14 19 L28 24 L52 16 M28 24 V40" stroke-width="1"/>
      <path d="M32 25 L48 19 M32 29 L48 23 M32 33 L48 27" stroke-width="0.85"/>
      <circle cx="58" cy="26" r="6.5" fill="#f5efe2" stroke-width="1.15"/>
      <circle cx="58" cy="26" r="2.2" fill="#1c1611"/>
      <path d="M48 4 L40 15 H46 L43 24 L53 13 H47 Z" fill="#efe09a" stroke-width="1.05"/>
    </svg>""",
    "vacuum": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="36" cy="44" rx="26" ry="3" fill="#2d2012" fill-opacity="0.14" stroke="none"/>
      <path d="M14 19 L36 11 L48 15 V35 L26 43 L14 38 Z" fill="#ebdcc0" stroke-width="1.2"/>
      <path d="M14 19 L26 23 L48 15 M26 23 V43" stroke-width="1"/>
      <path d="M21 14 L25 7 H41 L37 15 Z" fill="#f5efe2" stroke-width="1.15"/>
      <circle cx="20" cy="30" r="5" fill="#e5d7be" stroke-width="1.05"/>
      <path d="M20 26 V34 M16 30 H24" stroke-width="0.9"/>
      <path d="M48 24 H58 C64 24, 66 15, 70 12" stroke-width="2.2"/>
      <path d="M66 12 L71 10 L71 16" stroke-width="1.2"/>
    </svg>""",
    "conveyor": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="40" cy="44" rx="29" ry="3" fill="#2d2012" fill-opacity="0.14" stroke="none"/>
      <path d="M16 31 V40 M38 38 V44 M64 27 V37" stroke-width="1.25"/>
      <path d="M10 26 L44 13 L70 21 L36 34 Z" fill="#ebdcc0" stroke-width="1.2"/>
      <path d="M10 26 V30 L36 38 L70 25 V21" fill="#a88e66" fill-opacity="0.48" stroke-width="1.2"/>
      <path d="M15 26 L44 15 L65 21.5 L36 32.5 Z" fill="#3c3024" fill-opacity="0.22" stroke-width="0.95"/>
      <circle cx="15" cy="30" r="1.4" fill="#1c1611" stroke="none"/>
      <circle cx="25" cy="33" r="1.4" fill="#1c1611" stroke="none"/>
      <circle cx="35" cy="36" r="1.4" fill="#1c1611" stroke="none"/>
      <circle cx="52" cy="29.5" r="1.4" fill="#1c1611" stroke="none"/>
      <circle cx="64" cy="25" r="1.4" fill="#1c1611" stroke="none"/>
      <path d="M29 21 V13 L40 9 L48 12 V20 L37 24 Z" fill="#f5efe2" stroke-width="1.2"/>
      <path d="M29 13 L37 16 L48 12 M37 16 V24" stroke-width="1"/>
      <path d="M36 11 V8.5 L41 7.5 V10" stroke-width="0.9"/>
    </svg>""",
    "scanner": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M8 35 L40 23 L72 33 L40 45 Z" fill="#a88e66" fill-opacity="0.45" stroke-width="1.15"/>
      <path d="M21 32 V14 L40 7 L59 13 V31 L40 38 Z" fill="#f5efe2" stroke-width="1.2"/>
      <path d="M21 14 L40 20 L59 13 M40 20 V38" stroke-width="1"/>
      <path d="M26 31 V20 L36 16.5 V27.5 Z" fill="#2d241c" fill-opacity="0.82" stroke-width="0.95"/>
      <rect x="44" y="21" width="9" height="7" fill="#2d241c" fill-opacity="0.85" stroke-width="0.85"/>
      <path d="M46 24.5 H51" stroke="#73c287" stroke-width="1.1"/>
      <rect x="37" y="4" width="6" height="3.5" fill="#f0b354" stroke-width="0.85"/>
    </svg>""",
    "flipper": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M10 33 L42 21 L70 30 L38 42 Z" fill="#ebdcc0" stroke-width="1.2"/>
      <path d="M10 33 V37 L38 46 L70 34 V30" fill="#a88e66" fill-opacity="0.45" stroke-width="1.2"/>
      <rect x="16" y="18" width="13" height="5" rx="1" fill="#e5d7be" stroke-width="1.05" transform="rotate(-18 22 20)"/>
      <path d="M28 19 L38 16" stroke-width="1.5"/>
      <path d="M35 28 L56 12 L59 15 L38 31 Z" fill="#f5efe2" stroke-width="1.2"/>
      <circle cx="37" cy="29.5" r="2.6" fill="#e5d7be" stroke-width="1.05"/>
      <path d="M54 8 H64 V18" stroke="#1b6938" stroke-width="1.4"/>
    </svg>""",
    "fast_motor": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M13 20 L37 11 L51 16 V32 L27 41 L13 36 Z" fill="#ebdcc0" stroke-width="1.2"/>
      <path d="M13 20 L27 25 L51 16 M27 25 V41" stroke-width="1"/>
      <path d="M31 27 L47 21 M31 31 L47 25 M31 35 L47 29" stroke-width="0.85"/>
      <path d="M51 24 H59" stroke-width="1.9"/>
      <circle cx="62" cy="24" r="6" fill="#f5efe2" stroke-width="1.15"/>
      <circle cx="62" cy="24" r="2" fill="#1c1611" stroke="none"/>
    </svg>""",
    "opener": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M14 38 L40 28 L66 36 L40 46 Z" fill="#a88e66" fill-opacity="0.45" stroke-width="1.2"/>
      <path d="M22 35 V10 L36 5 L47 9 V18 L31 23 V34 Z" fill="#ebdcc0" stroke-width="1.2"/>
      <path d="M22 10 L31 13 L47 9 M31 13 V23" stroke-width="1"/>
      <rect x="36" y="16" width="7" height="8" fill="#e5d7be" stroke-width="1.05"/>
      <path d="M39.5 24 V30 M33 30 H46" stroke-width="1.5"/>
      <path d="M52 40 L62 37 L67 40 L57 43 Z" fill="#f5efe2" stroke-width="1.05"/>
    </svg>""",
    "laser_cutter": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M26 7 L40 3 L54 7 V19 L40 23 L26 19 Z" fill="#ebdcc0" stroke-width="1.2"/>
      <path d="M26 7 L40 11 L54 7 M40 11 V23" stroke-width="1"/>
      <path d="M34 22 L38 29 H42 L46 22" fill="#e5d7be" stroke-width="1.05"/>
      <path d="M40 29 V41" stroke="#a62f25" stroke-width="1.9"/>
      <ellipse cx="40" cy="43" rx="14" ry="3.5" fill="#f5efe2" stroke-width="1.05"/>
    </svg>""",
    "hydraulic_cutters": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <rect x="29" y="6" width="22" height="11" rx="1.5" fill="#ebdcc0" stroke-width="1.15"/>
      <path d="M34 17 L25 28 M46 17 L55 28" stroke-width="1.7"/>
      <path d="M20 27 L40 43 L44 39 L26 23 Z" fill="#f5efe2" stroke-width="1.2"/>
      <path d="M60 27 L40 43 L36 39 L54 23 Z" fill="#e5d7be" stroke-width="1.2"/>
      <circle cx="40" cy="35" r="2.8" fill="#1c1611"/>
    </svg>""",
    "confiscator": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M14 10 H46" stroke-width="2.1"/>
      <rect x="23" y="6" width="12" height="7" fill="#e5d7be" stroke-width="1.1"/>
      <path d="M29 13 L41 21 V27" stroke-width="1.7"/>
      <path d="M33 27 V34 A8 8 0 0 0 49 34 V27" stroke="#a62f25" stroke-width="2.7"/>
      <rect x="37" y="40" width="8" height="5" fill="#f5efe2" stroke-width="1"/>
    </svg>""",
    "chute": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M10 12 L22 8 L52 27 L40 32 Z" fill="#f5efe2" stroke-width="1.2"/>
      <path d="M10 12 V19 L40 38 L52 33 V27" fill="#a88e66" fill-opacity="0.48" stroke-width="1.2"/>
      <path d="M40 32 H68 L64 41 H40 Z" fill="#ebdcc0" stroke-width="1.15"/>
      <circle cx="46" cy="36.5" r="1.6" fill="#1c1611" stroke="none"/>
      <circle cx="53" cy="36.5" r="1.6" fill="#1c1611" stroke="none"/>
      <circle cx="60" cy="36.5" r="1.6" fill="#1c1611" stroke="none"/>
    </svg>""",
    "uv_light": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M11 29 L33 18 L38 26 L16 37 Z" fill="#4b3e30" fill-opacity="0.82" stroke-width="1.2"/>
      <path d="M33 18 L43 12 L49 24 L38 26 Z" fill="#e5d7be" stroke-width="1.2"/>
      <ellipse cx="46" cy="18" rx="2.6" ry="6" transform="rotate(-24 46 18)" fill="#efe09a" stroke-width="1.05"/>
      <path d="M51 15 L67 9 M52 19 L69 20 M51 23 L66 30" stroke="#5d3f8c" stroke-width="1.3"/>
    </svg>""",
    "seal_cutters": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M12 16 C22 18, 32 22, 40 26" stroke="#a62f25" stroke-width="3.2"/>
      <path d="M12 37 C22 35, 32 31, 40 27" stroke="#a62f25" stroke-width="3.2"/>
      <path d="M38 24 L58 17 L52 26 Z" fill="#f5efe2" stroke-width="1.15"/>
      <path d="M38 28 L58 35 L52 26 Z" fill="#e5d7be" stroke-width="1.15"/>
      <circle cx="40" cy="26" r="2.6" fill="#1c1611"/>
      <path d="M56 10 V40" stroke="#1b6938" stroke-width="1.4"/>
    </svg>""",
    "lockpick": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M48 20 V14 A8 8 0 0 1 64 14 V20" stroke-width="2.1"/>
      <rect x="44" y="20" width="24" height="21" rx="2" fill="#ebdcc0" stroke-width="1.2"/>
      <circle cx="56" cy="29" r="2.4" fill="#1c1611" stroke="none"/>
      <path d="M56 31 V36" stroke-width="1.6"/>
      <rect x="10" y="20" width="16" height="4.5" rx="1" fill="#483c30" stroke-width="1.05"/>
      <path d="M26 22 H46 L50 19 M12 35 H48 L52 31" stroke-width="1.5"/>
    </svg>""",
    "decoder": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M18 10 H43 L47 14 V41 H22 L18 37 Z" fill="#ebdcc0" stroke-width="1.2"/>
      <rect x="23" y="14" width="19" height="9" fill="#3b3229" stroke-width="0.95"/>
      <path d="M26 18.5 H39" stroke="#73c287" stroke-width="1.3"/>
      <path d="M47 22 C55 22, 54 31, 60 31" stroke-width="1.3"/>
      <circle cx="64" cy="31" r="6.5" fill="#f5efe2" stroke-width="1.15"/>
      <circle cx="64" cy="31" r="2.4" fill="#e5d7be" stroke-width="0.95"/>
    </svg>""",
    "tape_player": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M13 15 L20 11 H63 L67 15 V39 H13 Z" fill="#ebdcc0" stroke-width="1.2"/>
      <rect x="18" y="20" width="27" height="14" rx="1" fill="#3b3229" stroke-width="1"/>
      <circle cx="26" cy="27" r="3" fill="#f5efe2" stroke-width="0.85"/>
      <circle cx="37" cy="27" r="3" fill="#f5efe2" stroke-width="0.85"/>
      <circle cx="56" cy="27" r="6.5" fill="#e5d7be" stroke-width="1.05"/>
      <path d="M20 13 H26 M30 13 H36 M40 13 H46" stroke-width="1.4"/>
    </svg>""",
    "cassette_set": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <rect x="14" y="9" width="38" height="24" rx="2" fill="#d2b991" stroke-width="1.15"/>
      <rect x="19" y="13" width="28" height="7" fill="#efe09a" stroke-width="0.85"/>
      <rect x="28" y="17" width="38" height="24" rx="2" fill="#f5efe2" stroke-width="1.2"/>
      <rect x="33" y="21" width="28" height="7" fill="#e5d7be" stroke-width="0.85"/>
      <circle cx="40" cy="33" r="2.4" fill="#1c1611" stroke="none"/>
      <circle cx="54" cy="33" r="2.4" fill="#1c1611" stroke="none"/>
    </svg>""",
    "coffee_maker": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M18 10 H46 V43 H18 Z" fill="#ebdcc0" stroke-width="1.2"/>
      <path d="M31 24 H46 L48 38 H29 Z" fill="#f5efe2" stroke-width="1.15"/>
      <path d="M30 32 H47 L48 38 H29 Z" fill="#4e3524" stroke="none"/>
      <path d="M46 26 H51 A3 3 0 0 1 51 33 H47" stroke-width="1.15"/>
      <path d="M56 17 C54 13, 58 11, 56 7 M62 19 C60 15, 64 13, 62 9" stroke-width="1.1"/>
    </svg>""",
    "desk_fan": """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="50" viewBox="0 0 80 50" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="40" cy="43" rx="13" ry="3.5" fill="#d2b991" stroke-width="1.15"/>
      <path d="M40 41 V31" stroke-width="2.1"/>
      <circle cx="40" cy="19" r="13.5" fill="#f5efe2" fill-opacity="0.7" stroke-width="1.2"/>
      <path d="M40 19 C35 11, 43 8, 45 13 Z" fill="#483c30" fill-opacity="0.75" stroke-width="0.95"/>
      <path d="M40 19 C48 17, 50 25, 44 26 Z" fill="#483c30" fill-opacity="0.75" stroke-width="0.95"/>
      <path d="M40 19 C34 27, 28 21, 34 16 Z" fill="#483c30" fill-opacity="0.75" stroke-width="0.95"/>
      <circle cx="40" cy="19" r="2.2" fill="#f5efe2" stroke-width="1"/>
    </svg>""",
    "padlock": """<svg xmlns="http://www.w3.org/2000/svg" width="46" height="46" viewBox="0 0 46 46" fill="none" stroke="#1c1611" stroke-linecap="round" stroke-linejoin="round">
      <path d="M15 20 V14 A8 8 0 0 1 31 14 V20" stroke-width="2.2"/>
      <rect x="11" y="20" width="24" height="19" rx="2.5" fill="#ebdcc0" fill-opacity="0.6" stroke-width="1.25"/>
      <path d="M14 23 H32" stroke-width="0.75" stroke-opacity="0.45"/>
      <circle cx="23" cy="28" r="2.2" fill="none" stroke-width="1.25"/>
      <path d="M23 30.2 V34" stroke-width="1.6"/>
    </svg>"""
}

PROPS: dict[str, str] = {
    "binder_clip": """<svg xmlns="http://www.w3.org/2000/svg" width="36" height="44" viewBox="0 0 36 44" fill="none">
      <path d="M8 14 C2 14, 2 6, 10 8 L20 12" stroke="#c3cad1" stroke-width="2.1" stroke-linecap="round"/>
      <path d="M8 30 C2 30, 2 38, 10 36 L20 32" stroke="#c3cad1" stroke-width="2.1" stroke-linecap="round"/>
      <path d="M12 10 L31 14 V30 L12 34 Z" fill="#22201e" stroke="#4e4a45" stroke-width="1.2"/>
      <path d="M15 14 L27 17 V27 L15 30 Z" fill="#383531"/>
    </svg>""",
    "rubber_stamp_kit": """<svg xmlns="http://www.w3.org/2000/svg" width="96" height="44" viewBox="0 0 96 44" fill="none">
      <rect x="4" y="22" width="34" height="18" rx="2" fill="#2c446e" stroke="#18263d" stroke-width="1.3" transform="rotate(-14 21 31)"/>
      <rect x="7" y="25" width="28" height="10" rx="1" fill="#3a598f" transform="rotate(-14 21 31)"/>
      <path d="M40 34 L62 19 L74 30 L52 42 Z" fill="#5e3a22" stroke="#301c0f" stroke-width="1.2"/>
      <path d="M55 21 L67 7 C71 3, 78 9, 74 13 L62 27 Z" fill="#8c5938" stroke="#301c0f" stroke-width="1.2"/>
    </svg>""",
    "desk_bolts": """<svg xmlns="http://www.w3.org/2000/svg" width="96" height="28" viewBox="0 0 96 28" fill="none">
      <path d="M10 18 L28 11 L30 15 L12 22 Z" fill="#b8c0c8" stroke="#3c4248" stroke-width="1"/>
      <path d="M14 16 L16 20 M19 14 L21 18 M24 12 L26 16" stroke="#5b6268" stroke-width="0.8"/>
      <rect x="6" y="15" width="6" height="9" rx="1" fill="#889098" stroke="#3c4248" stroke-width="1" transform="rotate(-20 9 19)"/>
      <path d="M48 16 L66 20 L65 24 L47 20 Z" fill="#b8c0c8" stroke="#3c4248" stroke-width="1"/>
      <path d="M53 17 L52 21 M58 18 L57 22 M63 19 L62 23" stroke="#5b6268" stroke-width="0.8"/>
      <circle cx="46" cy="18" r="3.8" fill="#889098" stroke="#3c4248" stroke-width="1"/>
      <path d="M74 21 L92 15 L93 18 L75 24 Z" fill="#aeb6be" stroke="#3c4248" stroke-width="1"/>
    </svg>""",
    "desk_pencil": """<svg xmlns="http://www.w3.org/2000/svg" width="24" height="140" viewBox="0 0 24 140" fill="none">
      <path d="M6 14 L12 0 L18 14 V138 H6 Z" fill="#e6b84c" stroke="#5e4722" stroke-width="1.1"/>
      <path d="M6 14 L12 0 L18 14 Z" fill="#ebd3b0" stroke="#5e4722" stroke-width="0.9"/>
      <path d="M10 4.5 L12 0 L14 4.5 Z" fill="#2b2622"/>
    </svg>""",
    "blueprint_scrap": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="28" viewBox="0 0 160 28" fill="none">
      <path d="M4 28 L16 2 L148 4 L156 28 Z" fill="#e8dfd0" stroke="#7d6e5a" stroke-width="1.1"/>
      <path d="M26 10 H120 M24 16 H95" stroke="#4d6782" stroke-width="1.1" stroke-dasharray="6 3"/>
    </svg>"""
}


def main() -> None:
    kraft = make_paper_tile(512, (206, 178, 134), seed=7, clouds=70, speckles=3200, fibers=1100, stains=14)
    kraft.save(os.path.join(OUT_DIR, "kraft_board_albedo.png"))

    paper = make_paper_tile(512, (245, 239, 226), seed=11, clouds=40, speckles=1600, fibers=550, stains=5)
    paper.save(os.path.join(OUT_DIR, "dossier_paper_albedo.png"))

    ruled = make_ruled_paper_tile(paper, line_step=24)
    ruled.save(os.path.join(OUT_DIR, "dossier_paper_ruled.png"))

    make_torn_notebook_sheet(paper).save(os.path.join(OUT_DIR, "torn_notebook_sheet.png"))
    make_torn_header_strip(paper).save(os.path.join(OUT_DIR, "torn_header_strip.png"))
    make_serrated_receipt(paper).save(os.path.join(OUT_DIR, "serrated_receipt.png"))
    make_masking_tape().save(os.path.join(OUT_DIR, "masking_tape.png"))
    make_ink_splatter().save(os.path.join(OUT_DIR, "ink_splatter.png"))

    v_crease, h_crease = make_creases()
    v_crease.save(os.path.join(OUT_DIR, "folder_crease_v.png"))
    h_crease.save(os.path.join(OUT_DIR, "folder_crease_h.png"))

    for name, svg in ICONS.items():
        scaled_svg = svg.replace('width="80" height="50"', 'width="240" height="150"').replace('width="46" height="46"', 'width="138" height="138"')
        with open(os.path.join(ICONS_DIR, f"icon_{name}.svg"), "w", encoding="utf-8") as f:
            f.write(scaled_svg)

    for name, svg in PROPS.items():
        with open(os.path.join(PROPS_DIR, f"{name}.svg"), "w", encoding="utf-8") as f:
            f.write(svg)

    print("Generated tech tree textures and SVGs in:", OUT_DIR)


if __name__ == "__main__":
    main()
