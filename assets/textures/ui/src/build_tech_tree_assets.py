"""Generate tactile paper textures, torn sheets, masking tape, ink splatters,
desk props, and all 24 fine-line technical SVG icons for the Godot Tech Tree UI.

Outputs to: assets/textures/ui/tech_tree/
"""

import argparse
import math
import os
import random
import xml.etree.ElementTree as ET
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
    "turtle": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="82" cy="86" rx="58" ry="8" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Far crawler track -->
      <path d="M26 59 L74 42 C78 40.5 84 42 86 46 L86 52 C86 56 82 58 78 59.5 L30 76.5 C24 78.5 20 75 20 70 V65 C20 62 22 60.5 26 59 Z" fill="#3f352c" stroke-width="2.2"/>
      <!-- Chassis lower hull -->
      <path d="M28 60 L82 40 L132 56 L78 76 Z" fill="#e7d8bc" stroke-width="2.2"/>
      <path d="M28 60 V68 L78 84 L132 64 V56 L78 76 Z" fill="#c4ad86" stroke-width="2.2"/>
      <!-- Front articulated steel scoop/bumper bar -->
      <path d="M126 62 L143 68 L139 73 L118 66 Z" fill="#e7d8bc" stroke-width="2.2"/>
      <path d="M132 58 L142 66 M124 61 L134 69" stroke-width="1.5"/>
      <!-- Near crawler track -->
      <path d="M62 73 L122 52 C128 50 134 53 134 59 V64 C134 69 130 72 125 74 L68 92 C61 94 55 90 55 84 V80 C55 76 58 74.5 62 73 Z" fill="#3f352c" stroke-width="2.6"/>
      <!-- Track inner bogie recess & sprockets -->
      <path d="M66 76 L122 56 C126 55 129 57 129 61 C129 64 127 66 123 68 L69 87 C64 88.5 60 86 60 82 C60 79 62 77 66 76 Z" fill="#5d5043" stroke-width="1.4"/>
      <circle cx="67" cy="82" r="4.8" fill="#e7d8bc" stroke-width="1.5"/>
      <circle cx="67" cy="82" r="1.7" fill="#1a140f" stroke="none"/>
      <circle cx="95" cy="72" r="4.2" fill="#e7d8bc" stroke-width="1.4"/>
      <circle cx="95" cy="72" r="1.5" fill="#1a140f" stroke="none"/>
      <circle cx="122" cy="62" r="4.8" fill="#e7d8bc" stroke-width="1.5"/>
      <circle cx="122" cy="62" r="1.7" fill="#1a140f" stroke="none"/>
      <!-- Tread grouser ribs -->
      <path d="M76 89 L76 85 M86 85.5 L86 81.5 M96 82 L96 78 M106 78.5 L106 74.5 M116 75 L116 71" stroke="#f8f2e4" stroke-width="1.1" stroke-opacity="0.7"/>
      <!-- Ridged flatbed roller deck + ochre side guard rails -->
      <path d="M32 54 L82 36 L126 50 L76 68 Z" fill="#f8f2e4" stroke-width="2.5"/>
      <path d="M44 58 L94 40 M54 61 L104 43 M64 64 L114 46" stroke="#2b2118" stroke-width="1.05" stroke-opacity="0.65"/>
      <!-- Ochre guard rails -->
      <path d="M32 54 L76 68 V72 L32 58 Z" fill="#d9902b" stroke-width="1.7"/>
      <path d="M76 68 L126 50 V54 L76 72 Z" fill="#c4ad86" stroke-width="1.7"/>
      <path d="M82 36 L126 50 V46 L82 32 Z" fill="#efb44c" stroke-width="1.5"/>
      <!-- Rear amber rotating beacon dome -->
      <ellipse cx="42" cy="48" rx="5.5" ry="2.8" fill="#5d5043" stroke-width="1.5"/>
      <path d="M37.5 47.5 V41.5 C37.5 38 46.5 38 46.5 41.5 V47.5 Z" fill="#efb44c" stroke-width="1.8"/>
      <path d="M40 41.5 C40 40 43.5 40 44 41.5" stroke="#f8f2e4" stroke-width="1.1"/>
      <!-- Beacon light-ray ticks -->
      <path d="M42 35 V31.5 M34 38 L31 36 M50 38 L53 36" stroke="#d9902b" stroke-width="1.3"/>
      <!-- Strapped suitcase riding on the deck -->
      <path d="M58 49 V31 L84 21 L104 28 V46 L78 56 Z" fill="#f8f2e4" stroke-width="2.5"/>
      <path d="M58 31 L78 38 L104 28" stroke-width="1.7"/>
      <path d="M78 38 V56" stroke-width="1.7"/>
      <!-- Suitcase shaded right face + pen hatching -->
      <path d="M78 38 L104 28 V46 L78 56 Z" fill="#c4ad86" stroke-width="1.7"/>
      <path d="M83 41 L100 34.5 M83 45.5 L100 39 M83 50 L100 43.5" stroke="#2b2118" stroke-width="0.95" stroke-opacity="0.55"/>
      <!-- Suitcase front left mid-tone -->
      <path d="M58 31 L78 38 V56 L58 49 Z" fill="#e7d8bc" stroke-width="1.7"/>
      <!-- Suitcase belt straps & handle -->
      <path d="M64 33 L90 23 M72 36 L98 26" stroke="#5d5043" stroke-width="1.5"/>
      <path d="M64 33 V51 M72 36 V54" stroke="#5d5043" stroke-width="1.4"/>
      <path d="M74 24.5 V20 C74 18.5 82 15.5 84 17 V21.5" stroke-width="2.0"/>
    </svg>""",

    "turtle_capacity_2": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="79" cy="88" rx="60" ry="7.5" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Crawler tracks -->
      <path d="M22 69 L82 48 C87 46 92 49 92 54 V58 L30 81 C24 83 19 80 19 75 C19 72 20 70 22 69 Z" fill="#3f352c" stroke-width="2.2"/>
      <path d="M60 76 L128 53 C134 51 139 54 139 60 V64 C139 69 135 72 130 74 L66 93 C60 95 54 91 54 86 V82 C54 79 56 77.5 60 76 Z" fill="#3f352c" stroke-width="2.6"/>
      <circle cx="65" cy="84" r="4.2" fill="#e7d8bc" stroke-width="1.4"/>
      <circle cx="96" cy="73.5" r="3.8" fill="#e7d8bc" stroke-width="1.3"/>
      <circle cx="127" cy="63" r="4.2" fill="#e7d8bc" stroke-width="1.4"/>
      <!-- Extended flatbed & ochre stanchion rails -->
      <path d="M24 62 L84 41 L136 56 L76 77 Z" fill="#e7d8bc" stroke-width="2.4"/>
      <path d="M24 62 V69 L76 84 L136 63 V56 L76 77 Z" fill="#c4ad86" stroke-width="2.2"/>
      <path d="M24 62 L76 77 V73 L24 58 Z" fill="#d9902b" stroke-width="1.5"/>
      <!-- Back trunk (classic strapped travel trunk) -->
      <path d="M72 52 V24 L102 13 L125 21 V49 L95 60 Z" fill="#f8f2e4" stroke-width="2.5"/>
      <path d="M72 24 L95 32 V60 L72 52 Z" fill="#e7d8bc" stroke-width="1.6"/>
      <path d="M95 32 L125 21 V49 L95 60 Z" fill="#c4ad86" stroke-width="1.6"/>
      <path d="M100 34 L120 26.5 M100 40 L120 32.5 M100 46 L120 38.5 M100 52 L120 44.5" stroke="#2b2118" stroke-width="0.95" stroke-opacity="0.55"/>
      <path d="M81 27 L111 16 M81 27 V55 M89 30 L119 19 M89 30 V58" stroke="#5d5043" stroke-width="1.4"/>
      <path d="M94 16 V11.5 L104 8.5 V13" stroke-width="1.8"/>
      <!-- Front hardshell ribbed suitcase -->
      <path d="M34 57 V31 L62 21 L84 28 V54 L56 64 Z" fill="#f8f2e4" stroke-width="2.5"/>
      <path d="M34 31 L56 38 V64 L34 57 Z" fill="#e7d8bc" stroke-width="1.6"/>
      <path d="M56 38 L84 28 V54 L56 64 Z" fill="#c4ad86" stroke-width="1.6"/>
      <!-- Hardshell ribs -->
      <path d="M39 39 L52 43.5 M39 45 L52 49.5 M39 51 L52 55.5" stroke="#2b2118" stroke-width="1.05" stroke-opacity="0.7"/>
      <path d="M62 40 L79 34 M62 46 L79 40 M62 52 L79 46" stroke="#2b2118" stroke-width="0.95" stroke-opacity="0.55"/>
      <path d="M53 24 V19.5 L64 16 V20.5" stroke-width="1.8"/>
      <!-- Ochre luggage tag hanging on front case -->
      <path d="M50 36 L47 42 L51 44 L54 38 Z" fill="#efb44c" stroke-width="1.1"/>
      <!-- Side stanchion uprights -->
      <path d="M26 59 V47 M51 67 V55 M76 75 V63" stroke="#1a140f" stroke-width="1.8"/>
      <path d="M26 49 L76 65" stroke="#d9902b" stroke-width="1.9"/>
      <!-- Clean geometric II tier pill badge (pure vector bars) -->
      <rect x="14" y="10" width="24" height="16" rx="3" fill="#f8f2e4" stroke="#1a140f" stroke-width="2.0"/>
      <path d="M21 14 H31 M21 22 H31 M23.5 14 V22 M28.5 14 V22" stroke="#d9902b" stroke-width="2.0"/>
    </svg>""",

    "turtle_capacity_3": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="81" cy="89" rx="61" ry="7" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Heavy twin crawler tracks -->
      <path d="M60 77 L130 54 C136 52 141 55 141 61 V65 C141 70 137 73 132 75 L66 94 C60 96 54 92 54 87 V83 C54 80 56 78.5 60 77 Z" fill="#3f352c" stroke-width="2.6"/>
      <circle cx="65" cy="85" r="4" fill="#e7d8bc" stroke-width="1.4"/>
      <circle cx="88" cy="77.5" r="3.6" fill="#e7d8bc" stroke-width="1.3"/>
      <circle cx="110" cy="70" r="3.6" fill="#e7d8bc" stroke-width="1.3"/>
      <circle cx="130" cy="63.5" r="4" fill="#e7d8bc" stroke-width="1.4"/>
      <!-- Armored deck -->
      <path d="M24 64 L84 44 L138 58 L78 78 Z" fill="#e7d8bc" stroke-width="2.3"/>
      <path d="M24 64 V71 L78 85 L138 65 V58 L78 78 Z" fill="#c4ad86" stroke-width="2.2"/>
      <!-- Bottom-right trunk -->
      <path d="M76 58 V37 L106 27 L128 34 V55 L98 65 Z" fill="#f8f2e4" stroke-width="2.3"/>
      <path d="M76 37 L98 44 V65 L76 58 Z" fill="#e7d8bc" stroke-width="1.5"/>
      <path d="M98 44 L128 34 V55 L98 65 Z" fill="#c4ad86" stroke-width="1.5"/>
      <path d="M103 46 L123 39.5 M103 52 L123 45.5 M103 58 L123 51.5" stroke="#2b2118" stroke-width="0.95" stroke-opacity="0.55"/>
      <!-- Bottom-left suitcase -->
      <path d="M32 61 V40 L60 30 L82 37 V58 L54 68 Z" fill="#f8f2e4" stroke-width="2.3"/>
      <path d="M32 40 L54 47 V68 L32 61 Z" fill="#e7d8bc" stroke-width="1.5"/>
      <path d="M54 47 L82 37 V58 L54 68 Z" fill="#c4ad86" stroke-width="1.5"/>
      <!-- Mid-layer duffel / case -->
      <path d="M44 37 V21 L72 12 L94 19 V35 L66 44 Z" fill="#f8f2e4" stroke-width="2.3"/>
      <path d="M44 21 L66 28 V44 L44 37 Z" fill="#e7d8bc" stroke-width="1.5"/>
      <path d="M66 28 L94 19 V35 L66 44 Z" fill="#c4ad86" stroke-width="1.5"/>
      <!-- Top-right small carry-on -->
      <path d="M84 32 V17 L107 9.5 L123 14.5 V29.5 L100 37 Z" fill="#f8f2e4" stroke-width="2.3"/>
      <path d="M84 17 L100 22 V37 L84 32 Z" fill="#e7d8bc" stroke-width="1.5"/>
      <path d="M100 22 L123 14.5 V29.5 L100 37 Z" fill="#c4ad86" stroke-width="1.5"/>
      <!-- Top handle -->
      <path d="M64 15 V10.5 L75 7 V11.5" stroke-width="1.8"/>
      <!-- Cinched ochre cargo tension strap + buckle across stack -->
      <path d="M46 66 L54 24 L82 14 L112 24 L118 59" stroke="#d9902b" stroke-width="2.1"/>
      <rect x="74" y="23" width="9" height="7" rx="1" fill="#efb44c" stroke="#1a140f" stroke-width="1.4" transform="rotate(-14 78 26)"/>
      <!-- Cage rail uprights -->
      <path d="M26 62 V46 L78 62 V78" stroke="#1a140f" stroke-width="1.8"/>
      <path d="M52 54 V70" stroke="#1a140f" stroke-width="1.5"/>
      <!-- Clean geometric III tier badge -->
      <rect x="11" y="9" width="28" height="16" rx="3" fill="#f8f2e4" stroke="#1a140f" stroke-width="2.0"/>
      <path d="M16.5 13 H33.5 M16.5 21 H33.5 M19.5 13 V21 M25 13 V21 M30.5 13 V21" stroke="#d9902b" stroke-width="2.0"/>
    </svg>""",

    "turtle_speed_2": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="86" cy="89" rx="44" ry="5.5" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Meshed spur gear peeking from right side -->
      <path d="M126 30 L132 28 L135 34 L141 35 L141 41 L146 46 L143 52 L146 58 L141 63 L141 69 L135 70 L132 76 L126 74 L120 76 L117 70 L114 66 V38 L117 34 L120 28 Z" fill="#c4ad86" stroke-width="2.3"/>
      <circle cx="126" cy="52" r="10.5" fill="#e7d8bc" stroke-width="1.6"/>
      <circle cx="126" cy="52" r="4.2" fill="#3f352c" stroke-width="1.4"/>
      <!-- Tachometer outer beveled housing -->
      <circle cx="80" cy="51" r="36" fill="#e7d8bc" stroke-width="2.7"/>
      <path d="M108 28 A36 36 0 0 1 108 74" stroke="#c4ad86" stroke-width="4" stroke-opacity="0.7"/>
      <circle cx="80" cy="51" r="29.5" fill="#f8f2e4" stroke-width="1.7"/>
      <!-- Redline danger zone arc -->
      <path d="M97 29.5 A26.5 26.5 0 0 1 106.5 51" stroke="#b53226" stroke-width="4.2"/>
      <!-- Inner subtle track arc -->
      <path d="M56 64 A26.5 26.5 0 1 1 104 64" stroke="#2b2118" stroke-width="1.0" stroke-opacity="0.45"/>
      <!-- Radial graduation tick marks -->
      <path d="M80 24 V29.5 M66.5 27.5 L69.5 32 M93.5 27.5 L90.5 32 M57 37.5 L61.5 40.5 M103 37.5 L98.5 40.5 M53.5 51 H59 M101 51 H106.5 M57 64.5 L61.5 61.5 M103 64.5 L98.5 61.5" stroke-width="1.7"/>
      <!-- Fine minor ticks -->
      <path d="M73 25 L74 28 M87 25 L86 28 M61 32 L63.5 34.5 M99 32 L96.5 34.5 M54.5 44 L57.5 45 M105.5 44 L102.5 45" stroke="#2b2118" stroke-width="1.0" stroke-opacity="0.65"/>
      <!-- Odometer inset window at bottom of dial -->
      <rect x="68" y="65" width="24" height="8" rx="1.5" fill="#3f352c" stroke-width="1.3"/>
      <path d="M73 69 H76 M79 69 H81 M84 69 H87" stroke="#f8f2e4" stroke-width="1.4"/>
      <!-- Swept crimson speedometer needle -->
      <path d="M75 55 L99 33 L82 54 Z" fill="#b53226" stroke="#b53226" stroke-width="2.0"/>
      <circle cx="80" cy="51" r="5.5" fill="#d9902b" stroke="#1a140f" stroke-width="2.0"/>
      <circle cx="80" cy="51" r="1.8" fill="#1a140f" stroke="none"/>
      <!-- Bezel corner mounting rivets -->
      <circle cx="80" cy="18.2" r="1.3" fill="#1a140f" stroke="none"/>
      <circle cx="80" cy="83.8" r="1.3" fill="#1a140f" stroke="none"/>
      <!-- Trailing speed streaks on left -->
      <path d="M14 38 H38 M8 51 H35 M17 64 H39" stroke="#1a140f" stroke-width="2.3"/>
      <path d="M22 44.5 H34 M24 57.5 H36" stroke="#d9902b" stroke-width="1.6"/>
    </svg>""",

    "turtle_speed_3": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="78" cy="87" rx="54" ry="7" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Mounting base feet -->
      <path d="M22 73 L34 69 L68 80 L56 85 Z" fill="#5d5043" stroke-width="2.0"/>
      <path d="M68 80 L102 68 L112 72 L78 84 Z" fill="#5d5043" stroke-width="2.0"/>
      <!-- Isometric diesel-electric servo motor housing -->
      <path d="M24 38 L72 20 L106 31 V65 L58 83 L24 72 Z" fill="#e7d8bc" stroke-width="2.6"/>
      <!-- Top lit plane -->
      <path d="M24 38 L72 20 L106 31 L58 49 Z" fill="#f8f2e4" stroke-width="1.7"/>
      <!-- Shaded right plane with dense cooling fins -->
      <path d="M58 49 L106 31 V65 L58 83 Z" fill="#c4ad86" stroke-width="1.7"/>
      <path d="M64 52 L100 38.5 M64 58 L100 44.5 M64 64 L100 50.5 M64 70 L100 56.5 M64 76 L100 62.5" stroke="#1a140f" stroke-width="1.5"/>
      <!-- Front face with exhaust louvers -->
      <path d="M24 38 L58 49 V83 L24 72 Z" fill="#e7d8bc" stroke-width="1.7"/>
      <path d="M31 48 L51 54.5 M31 54 L51 60.5 M31 60 L51 66.5 M31 66 L51 72.5" stroke="#2b2118" stroke-width="1.3"/>
      <!-- Top terminal junction box -->
      <path d="M44 28 L66 20 L80 24.5 V31 L58 39 L44 34.5 Z" fill="#d9902b" stroke-width="2.0"/>
      <path d="M44 28 L58 32.5 L80 24.5 M58 32.5 V39" stroke-width="1.4"/>
      <!-- Exposed toothed drive pulley & belt on right -->
      <path d="M106 49 H120" stroke="#3f352c" stroke-width="4.5"/>
      <path d="M106 49 H120" stroke="#f8f2e4" stroke-width="1.3"/>
      <circle cx="129" cy="54" r="15" fill="#e7d8bc" stroke-width="2.5"/>
      <circle cx="129" cy="54" r="9.5" fill="#f8f2e4" stroke-width="1.5"/>
      <circle cx="129" cy="54" r="4" fill="#3f352c" stroke-width="1.5"/>
      <path d="M129 39 V44 M129 64 V69 M114 54 H119 M139 54 H144 M118.5 43.5 L122 47 M136 61 L139.5 64.5 M139.5 43.5 L136 47 M122 61 L118.5 64.5" stroke-width="1.4"/>
      <!-- High-voltage amber lightning bolt emblem -->
      <path d="M109 8 L90 32 H103 L96 51 L119 26 H106 Z" fill="#efb44c" stroke="#1a140f" stroke-width="2.3"/>
      <!-- Velocity streaks -->
      <path d="M9 46 H20 M12 56 H20 M8 65 H19" stroke="#1a140f" stroke-width="2.0"/>
    </svg>""",

    "vacuum": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="86" cy="87" rx="58" ry="8" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Floor suction pipe flange on left -->
      <ellipse cx="22" cy="79" rx="11" ry="4.5" fill="#c4ad86" stroke-width="2.0"/>
      <ellipse cx="22" cy="78" rx="6.5" ry="2.6" fill="#3f352c" stroke-width="1.3"/>
      <!-- Thick corrugated curved suction hose snaking from turbine plinth to floor flange -->
      <path d="M56 71 C40 71 38 61 29 61 C22 61 19 67 19 77" stroke="#1a140f" stroke-width="12.5"/>
      <path d="M56 71 C40 71 38 61 29 61 C22 61 19 67 19 77" stroke="#5d5043" stroke-width="8.5"/>
      <!-- Ribbed corrugation rings along hose -->
      <path d="M47 66 L44 74 M39 62 L35 70 M30 58 L28 66 M22 62 L16 67 M23 70 L15 72" stroke="#1a140f" stroke-width="1.5"/>
      <!-- Heavy bolted steel turbine base plinth -->
      <path d="M54 62 L94 48 L142 62 L102 77 Z" fill="#f8f2e4" stroke-width="2.4"/>
      <path d="M54 62 V75 L102 90 L142 75 V62 L102 77 Z" fill="#e7d8bc" stroke-width="2.5"/>
      <path d="M102 77 L142 62 V75 L102 90 Z" fill="#c4ad86" stroke-width="1.8"/>
      <!-- Plinth side intake louvers & mounting lugs -->
      <path d="M62 71 L94 81 M62 75.5 L94 85.5" stroke="#2b2118" stroke-width="1.2"/>
      <path d="M109 79 L135 69.5 M109 83.5 L135 74" stroke="#2b2118" stroke-width="1.05" stroke-opacity="0.7"/>
      <rect x="96" y="85" width="12" height="5" fill="#5d5043" stroke-width="1.4"/>
      <!-- Flared trapezoidal ochre industrial hopper funnel -->
      <path d="M60 32 L98 20 L138 31 L100 44 Z" fill="#e7d8bc" stroke-width="2.6"/>
      <!-- Dark recessed intake throat inside hopper -->
      <path d="M68 32.5 L98 23.5 L130 31.5 L100 41 Z" fill="#3f352c" stroke-width="1.6"/>
      <path d="M77 35.5 L98 29 L120 34.5" stroke="#5d5043" stroke-width="1.3"/>
      <!-- Ochre sloped funnel walls -->
      <path d="M60 32 L73 59 L101 68 L100 44 Z" fill="#efb44c" stroke-width="2.4"/>
      <path d="M100 44 L101 68 L126 59 L138 31 Z" fill="#d9902b" stroke-width="2.4"/>
      <!-- Subtle hatching on shaded right funnel wall -->
      <path d="M106 49 L130 40 M106 56 L127 48 M106 62 L124 55" stroke="#2b2118" stroke-width="0.95" stroke-opacity="0.5"/>
      <!-- Aerodynamic suction swirl/chevron arrows diving into funnel -->
      <path d="M84 7 C84 15 92 18 94 28" stroke="#1a140f" stroke-width="1.9"/>
      <path d="M89.5 24 L94 29 L98.5 24" stroke="#1a140f" stroke-width="1.9"/>
      <path d="M111 10 C108 17 104 20 103 27" stroke="#2b2118" stroke-width="1.4" stroke-dasharray="3 3"/>
      <path d="M72 13 C74 19 80 22 83 28" stroke="#2b2118" stroke-width="1.4" stroke-dasharray="3 3"/>
    </svg>""",

    "conveyor": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="81" cy="87" rx="62" ry="7.5" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Sturdy A-frame steel legs & cross-bracing -->
      <path d="M32 62 V83 M76 76 V92 M128 56 V77" stroke-width="2.6"/>
      <path d="M32 76 L76 88 M76 86 L128 69" stroke-width="1.6"/>
      <path d="M27 83 H37 M71 92 H81 M123 77 H133" stroke-width="2.2"/>
      <!-- Conveyor bed frame -->
      <path d="M16 53 L92 25 L144 41 L68 69 Z" fill="#e7d8bc" stroke-width="2.6"/>
      <path d="M16 53 V62 L68 78 L144 50 V41 L68 69 Z" fill="#c4ad86" stroke-width="2.5"/>
      <!-- Side ochre guide rails -->
      <path d="M16 53 L68 69 V64 L16 48 Z" fill="#d9902b" stroke-width="1.7"/>
      <path d="M92 25 L144 41 V37 L92 21 Z" fill="#efb44c" stroke-width="1.6"/>
      <!-- Dark slatted rubber conveyor belt -->
      <path d="M24 52 L92 27.5 L136 41 L68 65.5 Z" fill="#3f352c" stroke-width="1.7"/>
      <!-- Crisp parallel belt slat lines -->
      <path d="M35 48 L79 61.5 M46 44 L90 57.5 M57 40 L101 53.5 M68 36 L112 49.5 M79 32 L123 45.5" stroke="#f8f2e4" stroke-width="1.0" stroke-opacity="0.55"/>
      <!-- Exposed roller axle rivets along side frame -->
      <circle cx="26" cy="60.5" r="2.2" fill="#3f352c" stroke="none"/>
      <circle cx="42" cy="65.5" r="2.2" fill="#3f352c" stroke="none"/>
      <circle cx="58" cy="70.5" r="2.2" fill="#3f352c" stroke="none"/>
      <circle cx="84" cy="68" r="2.2" fill="#3f352c" stroke="none"/>
      <circle cx="104" cy="60.5" r="2.2" fill="#3f352c" stroke="none"/>
      <circle cx="124" cy="53" r="2.2" fill="#3f352c" stroke="none"/>
      <!-- Directional flow chevron on belt -->
      <path d="M98 44 L108 41 L103 49" stroke="#efb44c" stroke-width="2.0"/>
      <!-- Detailed ribbed suitcase gliding on the belt -->
      <path d="M52 44 V24 L78 14 L98 21 V41 L72 51 Z" fill="#f8f2e4" stroke-width="2.5"/>
      <path d="M52 24 L72 31 V51 L52 44 Z" fill="#e7d8bc" stroke-width="1.6"/>
      <path d="M72 31 L98 21 V41 L72 51 Z" fill="#c4ad86" stroke-width="1.6"/>
      <path d="M77 34 L94 27.5 M77 39 L94 32.5 M77 44 L94 37.5" stroke="#2b2118" stroke-width="0.95" stroke-opacity="0.55"/>
      <path d="M57 32 L68 36 M57 38 L68 42" stroke="#2b2118" stroke-width="1.1"/>
      <path d="M68 17.5 V13 L79 9 V13.5" stroke-width="2.0"/>
    </svg>""",

    "scanner": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="80" cy="89" rx="60" ry="7" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Conveyor belt passing through arch -->
      <path d="M14 68 L80 45 L146 66 L80 89 Z" fill="#e7d8bc" stroke-width="2.3"/>
      <path d="M22 68 L80 48 L138 66 L80 86 Z" fill="#3f352c" stroke-width="1.4"/>
      <path d="M36 63 L94 81 M52 57.5 L110 75.5 M68 52 L126 70" stroke="#f8f2e4" stroke-width="0.95" stroke-opacity="0.5"/>
      <!-- Tall industrial X-ray gantry arch -->
      <path d="M40 67 V24 L80 10 L120 23 V66 L80 80 Z" fill="#f8f2e4" stroke-width="2.6"/>
      <path d="M40 24 L80 37 V80 L40 67 Z" fill="#e7d8bc" stroke-width="1.8"/>
      <path d="M80 37 L120 23 V66 L80 80 Z" fill="#c4ad86" stroke-width="1.8"/>
      <!-- Ochre accent trim band around top of gantry -->
      <path d="M40 24 L80 37 L120 23 V29 L80 43 L40 30 Z" fill="#d9902b" stroke-width="1.6"/>
      <!-- Tunnel entrance mouth with hanging lead-curtain strips -->
      <path d="M48 69 V42 L72 50 V77 Z" fill="#3f352c" stroke-width="1.8"/>
      <path d="M54 44 V71 M60 46 V73 M66 48 V75" stroke="#c4ad86" stroke-width="1.2" stroke-opacity="0.7"/>
      <!-- Recessed dark CRT monitor on right side cabinet -->
      <path d="M87 43 L113 34 V52 L87 61 Z" fill="#3f352c" stroke-width="1.7"/>
      <!-- Phosphor-green scan waveform / directive pulse inside CRT -->
      <path d="M90 52 L95 50 L98 44 L102 52 L106 46 L110 45" stroke="#62c983" stroke-width="1.9"/>
      <!-- Cooling louver vents below CRT -->
      <path d="M89 65 L111 57.5 M89 69.5 L111 62 M89 74 L111 66.5" stroke="#2b2118" stroke-width="1.15"/>
      <!-- Top dual status beacon (green + crimson indicator lamps) -->
      <path d="M68 14 L80 10 L92 14 V18 L80 22 L68 18 Z" fill="#5d5043" stroke-width="1.6"/>
      <circle cx="75" cy="11.5" r="3.4" fill="#62c983" stroke="#1a140f" stroke-width="1.6"/>
      <circle cx="85" cy="11.5" r="3.4" fill="#b53226" stroke="#1a140f" stroke-width="1.6"/>
    </svg>""",

    "flipper": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="81" cy="87" rx="60" ry="7.5" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Main isometric conveyor roller deck -->
      <path d="M16 62 L84 38 L144 57 L76 81 Z" fill="#e7d8bc" stroke-width="2.5"/>
      <path d="M16 62 V69 L76 88 L144 64 V57 L76 81 Z" fill="#c4ad86" stroke-width="2.3"/>
      <!-- Branch diverter chute extending toward top-right -->
      <path d="M84 38 L114 27 L146 37 L116 48 Z" fill="#f8f2e4" stroke-width="2.2"/>
      <path d="M116 48 L146 37 V43 L116 54 Z" fill="#c4ad86" stroke-width="1.8"/>
      <!-- Curved steel roller slats -->
      <path d="M30 62 L84 43 M42 66 L96 47 M54 70 L108 51 M66 74 L120 55" stroke="#5d5043" stroke-width="1.4"/>
      <path d="M96 41 L126 30.5 M106 44 L136 33.5" stroke="#5d5043" stroke-width="1.2"/>
      <!-- Side-mounted cylindrical pneumatic actuator housing -->
      <path d="M22 36 L48 27 L56 35 L30 44 Z" fill="#c4ad86" stroke-width="2.2"/>
      <ellipse cx="26" cy="40" rx="4.5" ry="6.2" transform="rotate(-22 26 40)" fill="#5d5043" stroke-width="1.8"/>
      <!-- Chrome piston rod extending from cylinder to paddle -->
      <path d="M52 33 L74 41" stroke="#1a140f" stroke-width="4.4"/>
      <path d="M52 33 L74 41" stroke="#f8f2e4" stroke-width="1.8"/>
      <!-- Pivoted ochre bumper diverter paddle -->
      <path d="M62 56 L104 26 L112 31 L70 61 Z" fill="#efb44c" stroke-width="2.5"/>
      <path d="M62 56 V62 L70 67 L112 37 V31 L70 61 Z" fill="#d9902b" stroke-width="1.8"/>
      <!-- Heavy pivot hub bolt -->
      <circle cx="67" cy="59" r="5.2" fill="#e7d8bc" stroke-width="2.0"/>
      <circle cx="67" cy="59" r="2.0" fill="#1a140f" stroke="none"/>
      <!-- Small suitcase being deflected -->
      <path d="M98 60 V48 L113 43 L124 47 V59 L109 64 Z" fill="#f8f2e4" stroke-width="2.1"/>
      <path d="M98 48 L109 52 V64 L98 60 Z" fill="#e7d8bc" stroke-width="1.3"/>
      <path d="M109 52 L124 47 V59 L109 64 Z" fill="#c4ad86" stroke-width="1.3"/>
      <!-- Phosphor-green clean-lane arrow + crimson diversion arc -->
      <path d="M114 17 H135 V31" stroke="#2c8249" stroke-width="2.5"/>
      <path d="M128 24 L135 31 L142 24" stroke="#2c8249" stroke-width="2.5"/>
      <path d="M77 24 C86 19 95 19 102 22" stroke="#b53226" stroke-width="1.9" stroke-dasharray="3 3"/>
    </svg>""",

    "fast_motor": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="78" cy="86" rx="54" ry="7" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Slotted mounting base feet -->
      <path d="M22 72 L36 67 L70 79 L56 84 Z" fill="#5d5043" stroke-width="2.1"/>
      <path d="M68 79 L100 67 L110 71 L78 83 Z" fill="#5d5043" stroke-width="2.1"/>
      <!-- Cylindrical ribbed 3-phase stator casing -->
      <path d="M28 34 L76 18 C88 15 102 25 104 42 C106 56 100 66 90 69 L42 84 Z" fill="#e7d8bc" stroke-width="2.6"/>
      <!-- Top lit highlight band -->
      <path d="M34 32 L78 18 C86 17 94 21 98 28 L52 44 C46 37 40 33 34 32 Z" fill="#f8f2e4" stroke-width="1.4"/>
      <!-- Dense parallel stator cooling fins -->
      <path d="M50 47 L98 31 M53 54 L101 38 M54 61 L102 45 M52 68 L100 52 M48 75 L96 59" stroke="#1a140f" stroke-width="1.65"/>
      <!-- Front fan-cowl endbell ellipse -->
      <ellipse cx="38" cy="59" rx="16" ry="25" transform="rotate(-14 38 59)" fill="#c4ad86" stroke-width="2.5"/>
      <ellipse cx="38" cy="59" rx="9.5" ry="15" transform="rotate(-14 38 59)" fill="#5d5043" stroke-width="1.5"/>
      <path d="M32 50 L44 68 M30 61 L46 57" stroke="#e7d8bc" stroke-width="1.2"/>
      <!-- Top terminal junction box with conduit gland -->
      <path d="M46 21 L68 13 L82 18 V27 L60 35 L46 30 Z" fill="#d9902b" stroke-width="2.2"/>
      <path d="M46 21 L60 26 L82 18 M60 26 V35" stroke-width="1.5"/>
      <circle cx="53" cy="28" r="1.4" fill="#1a140f" stroke="none"/>
      <circle cx="74" cy="24" r="1.4" fill="#1a140f" stroke="none"/>
      <!-- Protruding steel drive shaft -->
      <path d="M101 46 H120" stroke="#1a140f" stroke-width="6.5"/>
      <path d="M101 46 H120" stroke="#f8f2e4" stroke-width="2.2"/>
      <!-- Dual-groove belt pulley wheel -->
      <ellipse cx="126" cy="46" rx="10" ry="18" fill="#c4ad86" stroke-width="2.4"/>
      <ellipse cx="122" cy="46" rx="10" ry="18" fill="#f8f2e4" stroke-width="2.3"/>
      <ellipse cx="122" cy="46" rx="4.5" ry="8" fill="#5d5043" stroke-width="1.5"/>
      <!-- High-RPM curved rotational motion arcs -->
      <path d="M120 20 C134 20 144 31 144 46" stroke="#d9902b" stroke-width="2.2"/>
      <path d="M140 42 L144 47 L148 42" stroke="#d9902b" stroke-width="2.0"/>
      <path d="M142 58 C139 67 132 73 122 74" stroke="#1a140f" stroke-width="1.8" stroke-dasharray="4 3"/>
    </svg>""",

    "opener": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="80" cy="89" rx="62" ry="7" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Ribbed workbench mat -->
      <path d="M18 76 L72 59 L134 76 L80 93 Z" fill="#5d5043" stroke-width="2.2"/>
      <path d="M28 76 L72 62 L124 76 L80 90 Z" fill="#3f352c" stroke-width="1.3"/>
      <!-- Suitcase positioned on mat under press -->
      <path d="M56 76 V63 L76 56 L96 62 V75 L76 82 Z" fill="#f8f2e4" stroke-width="2.2"/>
      <path d="M56 63 L76 69 V82 L56 76 Z" fill="#e7d8bc" stroke-width="1.4"/>
      <path d="M76 69 L96 62 V75 L76 82 Z" fill="#c4ad86" stroke-width="1.4"/>
      <!-- Left & right vertical gantry steel columns -->
      <path d="M36 74 V26 L44 23 V71 Z" fill="#e7d8bc" stroke-width="2.4"/>
      <path d="M44 23 L50 25 V73 L44 71 Z" fill="#c4ad86" stroke-width="1.6"/>
      <path d="M30 74 L44 70 L54 73 L40 77 Z" fill="#5d5043" stroke-width="1.7"/>
      <path d="M106 76 V28 L114 25 V73 Z" fill="#e7d8bc" stroke-width="2.4"/>
      <path d="M114 25 L120 27 V75 L114 73 Z" fill="#c4ad86" stroke-width="1.6"/>
      <path d="M100 76 L114 72 L124 75 L110 79 Z" fill="#5d5043" stroke-width="1.7"/>
      <!-- Twin vertical pneumatic rams/pistons descending from crossbeam -->
      <rect x="57" y="34" width="11" height="14" rx="1.5" fill="#c4ad86" stroke-width="1.8"/>
      <path d="M62.5 48 V57 M57 57 H68" stroke="#1a140f" stroke-width="2.3"/>
      <rect x="86" y="36" width="11" height="14" rx="1.5" fill="#c4ad86" stroke-width="1.8"/>
      <path d="M91.5 50 V59 M86 59 H97" stroke="#1a140f" stroke-width="2.3"/>
      <!-- Heavy ochre upper BENCH PRESS crossbeam -->
      <path d="M28 19 L116 14 L126 18 V34 L38 39 L28 35 Z" fill="#efb44c" stroke-width="2.6"/>
      <path d="M28 19 L38 23 L126 18" stroke-width="1.6"/>
      <path d="M38 23 V39 L126 34 V18 Z" fill="#d9902b" stroke-width="1.8"/>
      <!-- Nameplate recess, pressure gauge dial & amber status lamp -->
      <rect x="60" y="24" width="34" height="10" rx="1" fill="#5d5043" stroke-width="1.4"/>
      <path d="M65 29 H89" stroke="#f8f2e4" stroke-width="1.3" stroke-dasharray="4 2"/>
      <circle cx="49" cy="30" r="3.4" fill="#efb44c" stroke="#1a140f" stroke-width="1.4"/>
      <circle cx="107" cy="27" r="4.8" fill="#f8f2e4" stroke="#1a140f" stroke-width="1.6"/>
      <path d="M107 27 L110 24.5" stroke="#b53226" stroke-width="1.5"/>
      <!-- Tethered ochre foot pedal on right floor -->
      <path d="M119 74 C126 75 129 80 133 83" stroke="#3f352c" stroke-width="1.6"/>
      <path d="M130 82 L144 78 L150 83 L136 87 Z" fill="#efb44c" stroke-width="2.0"/>
      <path d="M130 82 V86 L136 91 L150 87 V83 L136 87 Z" fill="#d9902b" stroke-width="1.6"/>
    </svg>""",

    "laser_cutter": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="80" cy="87" rx="44" ry="7" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Target combination lock plate below -->
      <path d="M44 79 L80 68 L116 79 L80 90 Z" fill="#e7d8bc" stroke-width="2.3"/>
      <path d="M44 79 V84 L80 95 L116 84 V79 L80 90 Z" fill="#c4ad86" stroke-width="2.0"/>
      <ellipse cx="80" cy="79" rx="12" ry="4.5" fill="#5d5043" stroke-width="1.5"/>
      <!-- Mounting rail flange at top -->
      <path d="M52 14 L80 6 L108 14 L80 22 Z" fill="#5d5043" stroke-width="2.2"/>
      <!-- Isometric optical laser turret housing -->
      <path d="M52 18 L80 10 L108 18 V41 L80 49 L52 41 Z" fill="#f8f2e4" stroke-width="2.6"/>
      <path d="M52 18 L80 26 V49 L52 41 Z" fill="#e7d8bc" stroke-width="1.7"/>
      <path d="M80 26 L108 18 V41 L80 49 Z" fill="#c4ad86" stroke-width="1.7"/>
      <!-- Ribbed heat-sink fins on right side -->
      <path d="M85 28 L103 22.5 M85 33.5 L103 28 M85 39 L103 33.5" stroke="#2b2118" stroke-width="1.25"/>
      <!-- Side red optic warning lens on front-left -->
      <ellipse cx="66" cy="34" rx="6.5" ry="7.5" fill="#5d5043" stroke-width="1.6"/>
      <ellipse cx="66" cy="34" rx="3.8" ry="4.5" fill="#b53226" stroke-width="1.3"/>
      <!-- Stepped armored lens nozzle barrel -->
      <path d="M68 46 L73 56 H87 L92 46 Z" fill="#c4ad86" stroke-width="2.2"/>
      <path d="M74 56 L77 61 H83 L86 56 Z" fill="#5d5043" stroke-width="1.8"/>
      <!-- Outer soft beam halo + razor-sharp crimson laser beam -->
      <path d="M80 61 V79" stroke="#b53226" stroke-width="5.2" stroke-opacity="0.24"/>
      <path d="M80 61 V79" stroke="#b53226" stroke-width="2.5"/>
      <path d="M80 62 V78" stroke="#f8f2e4" stroke-width="0.9" stroke-opacity="0.8"/>
      <!-- Focal point impact sparks -->
      <circle cx="80" cy="79" r="3.2" fill="#efb44c" stroke="#b53226" stroke-width="1.3"/>
      <path d="M72 74 L66 70 M88 74 L94 70 M71 80 L64 81 M89 80 L96 81 M75 72 L72 66 M85 72 L88 66" stroke="#b53226" stroke-width="1.5"/>
    </svg>""",

    "hydraulic_cutters": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="80" cy="91" rx="40" ry="5" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Dual curved braided hydraulic pressure hoses -->
      <path d="M58 17 C40 15 32 23 34 35 C36 43 44 44 50 43" stroke="#3f352c" stroke-width="3.6"/>
      <path d="M58 17 C40 15 32 23 34 35 C36 43 44 44 50 43" stroke="#c4ad86" stroke-width="1.2" stroke-dasharray="3 3"/>
      <path d="M102 17 C120 15 128 23 126 35 C124 43 116 44 110 43" stroke="#3f352c" stroke-width="3.6"/>
      <path d="M102 17 C120 15 128 23 126 35 C124 43 116 44 110 43" stroke="#c4ad86" stroke-width="1.2" stroke-dasharray="3 3"/>
      <!-- Top hydraulic manifold block -->
      <rect x="54" y="9" width="52" height="22" rx="3" fill="#d9902b" stroke-width="2.6"/>
      <rect x="60" y="13" width="40" height="14" rx="1.5" fill="#efb44c" stroke-width="1.3"/>
      <circle cx="65" cy="20" r="1.8" fill="#1a140f" stroke="none"/>
      <circle cx="95" cy="20" r="1.8" fill="#1a140f" stroke="none"/>
      <!-- Twin chrome actuator piston rods -->
      <path d="M66 31 L54 48 M94 31 L106 48" stroke="#1a140f" stroke-width="6.0"/>
      <path d="M66 31 L54 48 M94 31 L106 48" stroke="#f8f2e4" stroke-width="2.4"/>
      <!-- Massive overlapping forged steel scissor-shear blades -->
      <path d="M40 46 L56 42 L86 74 L78 83 L42 60 Z" fill="#f8f2e4" stroke-width="2.6"/>
      <path d="M46 51 L79 77" stroke="#2b2118" stroke-width="1.2" stroke-opacity="0.65"/>
      <path d="M120 46 L104 42 L74 74 L82 83 L118 60 Z" fill="#c4ad86" stroke-width="2.6"/>
      <path d="M114 51 L81 77" stroke="#2b2118" stroke-width="1.2" stroke-opacity="0.65"/>
      <!-- Heavy bolted central pivot hub -->
      <circle cx="80" cy="61" r="8.5" fill="#e7d8bc" stroke-width="2.4"/>
      <circle cx="80" cy="61" r="4.0" fill="#3f352c" stroke-width="1.5"/>
      <!-- Metallic bite glint cleanly above shadow -->
      <path d="M80 82 V88 M72 85 L76 82 M88 85 L84 82" stroke="#b53226" stroke-width="1.8"/>
    </svg>""",

    "confiscator": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <g transform="translate(0 -4)">
        <ellipse cx="64" cy="88" rx="48" ry="7" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
        <!-- Bolted cylindrical pedestal base column -->
        <ellipse cx="42" cy="84" rx="18" ry="6" fill="#5d5043" stroke-width="2.3"/>
        <path d="M30 82 V50 H54 V82 C54 85 30 85 30 82 Z" fill="#c4ad86" stroke-width="2.5"/>
        <path d="M34 52 V81 M40 53 V82" stroke="#f8f2e4" stroke-width="1.4" stroke-opacity="0.6"/>
        <!-- Swivel shoulder turret -->
        <ellipse cx="42" cy="50" rx="13" ry="4.5" fill="#e7d8bc" stroke-width="2.0"/>
        <circle cx="42" cy="44" r="9.5" fill="#e7d8bc" stroke-width="2.4"/>
        <circle cx="42" cy="44" r="3.6" fill="#3f352c" stroke-width="1.4"/>
        <!-- Articulated ochre upper arm -->
        <path d="M38 38 L70 15 L79 24 L47 47 Z" fill="#efb44c" stroke-width="2.5"/>
        <path d="M44 40 L72 20" stroke="#2b2118" stroke-width="1.15" stroke-opacity="0.65"/>
        <!-- Hydraulic elbow joint -->
        <circle cx="76" cy="20" r="8.5" fill="#e7d8bc" stroke-width="2.4"/>
        <circle cx="76" cy="20" r="3.2" fill="#3f352c" stroke-width="1.4"/>
        <!-- Articulated forearm link -->
        <path d="M82 17 L114 33 L109 42 L77 26 Z" fill="#e7d8bc" stroke-width="2.4"/>
        <!-- Wrist joint & electromagnet stem -->
        <circle cx="112" cy="39" r="5.5" fill="#c4ad86" stroke-width="2.1"/>
        <path d="M112 44.5 V53" stroke="#1a140f" stroke-width="3.4"/>
        <!-- Horseshoe electromagnet gripper with crimson pole tips -->
        <path d="M97 54 V66 A15 15 0 0 0 127 66 V54" stroke="#1a140f" stroke-width="9.5"/>
        <path d="M97 54 V66 A15 15 0 0 0 127 66 V54" stroke="#b53226" stroke-width="5.2"/>
        <!-- Silver/cream pole shoes -->
        <rect x="92.5" y="52" width="9" height="6" rx="1" fill="#f8f2e4" stroke="#1a140f" stroke-width="1.7"/>
        <rect x="122.5" y="52" width="9" height="6" rx="1" fill="#f8f2e4" stroke="#1a140f" stroke-width="1.7"/>
        <!-- Magnetic field arcs lifting a contraband item -->
        <path d="M103 79 C108 75 116 75 121 79" stroke="#b53226" stroke-width="1.6" stroke-dasharray="3 2.5"/>
        <path d="M105 84 C109 81 115 81 119 84" stroke="#b53226" stroke-width="1.3"/>
        <!-- Lifted contraband box/artifact -->
        <path d="M101 87 L112 83 L123 87 V93 L112 97 L101 93 Z" fill="#f8f2e4" stroke-width="2.0"/>
        <path d="M101 87 L112 91 L123 87 M112 91 V97" stroke-width="1.3"/>
      </g>
    </svg>""",

    "chute": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="83" cy="88" rx="60" ry="7" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Support steel struts under sloped chute -->
      <path d="M30 43 V74 M68 64 V84" stroke-width="2.4"/>
      <path d="M25 74 H35 M63 84 H73" stroke-width="2.0"/>
      <!-- Floor archive drop hopper bin on right -->
      <path d="M84 64 L138 64 L130 86 H84 Z" fill="#c4ad86" stroke-width="2.5"/>
      <path d="M84 64 L96 57 H144 L138 64 Z" fill="#3f352c" stroke-width="1.8"/>
      <path d="M91 74 H126 M91 79 H124" stroke="#2b2118" stroke-width="1.05" stroke-opacity="0.6"/>
      <!-- Sloped steel gravity roller chute frame -->
      <path d="M18 24 L42 15 L104 54 L80 64 Z" fill="#e7d8bc" stroke-width="2.6"/>
      <path d="M18 24 V35 L80 74 L104 64 V54 L80 64 Z" fill="#c4ad86" stroke-width="2.4"/>
      <!-- Ochre side guard rail trim -->
      <path d="M18 24 L80 64 V59 L18 19 Z" fill="#d9902b" stroke-width="1.8"/>
      <path d="M42 15 L104 54 V50 L42 11 Z" fill="#efb44c" stroke-width="1.6"/>
      <!-- 7 parallel chrome cylinder rollers inside chute -->
      <path d="M26 24 L46 17 M34 29 L54 22 M42 34 L62 27 M50 39 L70 32 M58 44 L78 37 M66 49 L86 42 M74 54 L94 47" stroke="#1a140f" stroke-width="3.2"/>
      <path d="M26 24 L46 17 M34 29 L54 22 M42 34 L62 27 M50 39 L70 32 M58 44 L78 37 M66 49 L86 42 M74 54 L94 47" stroke="#f8f2e4" stroke-width="1.3"/>
      <!-- Roller axle dots along near side rail -->
      <circle cx="28" cy="36" r="1.8" fill="#3f352c" stroke="none"/>
      <circle cx="42" cy="45" r="1.8" fill="#3f352c" stroke="none"/>
      <circle cx="56" cy="54" r="1.8" fill="#3f352c" stroke="none"/>
      <circle cx="70" cy="63" r="1.8" fill="#3f352c" stroke="none"/>
      <!-- Streamlined directional glide arrow -->
      <path d="M62 15 C82 22 98 33 114 52" stroke="#2c8249" stroke-width="2.4"/>
      <path d="M105 51 L115 53 L113 43" stroke="#2c8249" stroke-width="2.4"/>
    </svg>""",

    "uv_light": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <!-- Translucent ultraviolet light cone -->
      <path d="M90 25 L148 8 L148 74 L97 52 Z" fill="#a682e8" fill-opacity="0.18" stroke="none"/>
      <!-- Lanyard tailcap loop -->
      <path d="M18 70 C10 73 11 82 19 80" stroke="#5d5043" stroke-width="2.0"/>
      <!-- Cylindrical knurled dark-metal flashlight barrel -->
      <path d="M18 60 L66 36 L77 56 L29 80 C24 82 18 79 16 74 C14 69 15 62 18 60 Z" fill="#3f352c" stroke-width="2.6"/>
      <!-- Subtle barrel highlight stripe -->
      <path d="M24 63 L64 43" stroke="#e7d8bc" stroke-width="1.4" stroke-opacity="0.5"/>
      <!-- Machined knurled grip rings -->
      <path d="M29 55 L39 74 M37 51 L47 70 M45 47 L55 66" stroke="#f8f2e4" stroke-width="1.2" stroke-opacity="0.55"/>
      <!-- Raised thumb slide switch -->
      <path d="M51 40 L61 35 L65 41 L55 46 Z" fill="#efb44c" stroke-width="1.8"/>
      <!-- Stepped flared aluminum bezel head -->
      <path d="M66 36 L85 21 L101 51 L77 56 Z" fill="#e7d8bc" stroke-width="2.6"/>
      <path d="M72 44 L92 38" stroke="#c4ad86" stroke-width="4.5" stroke-opacity="0.7"/>
      <path d="M73 31 L86 54" stroke-width="1.5"/>
      <!-- Glowing violet UV emitter lens -->
      <ellipse cx="93" cy="36" rx="6.5" ry="15.5" transform="rotate(-27 93 36)" fill="#a682e8" stroke="#1a140f" stroke-width="2.3"/>
      <ellipse cx="93" cy="36" rx="3.2" ry="9" transform="rotate(-27 93 36)" fill="#6b45b8" stroke="none"/>
      <!-- Radiating UV beam rays -->
      <path d="M104 28 L138 15 M107 37 L144 37 M104 46 L138 61" stroke="#6b45b8" stroke-width="2.1"/>
      <path d="M108 32 L127 25 M108 42 L127 49" stroke="#6b45b8" stroke-width="1.3" stroke-dasharray="3 3"/>
      <!-- Hidden fluorescent code glyph revealed by UV beam -->
      <rect x="131" y="29" width="16" height="16" rx="2" fill="#f8f2e4" stroke="#6b45b8" stroke-width="1.6"/>
      <path d="M135 34 H143 M135 37.5 H141 M135 41 H143" stroke="#6b45b8" stroke-width="1.7"/>
    </svg>""",

    "seal_cutters": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <!-- Green security zip-tie seal being snipped -->
      <path d="M126 12 V88" stroke="#2c8249" stroke-width="3.6"/>
      <rect x="120.5" y="16" width="11" height="9" rx="1.5" fill="#62c983" stroke="#1a140f" stroke-width="1.8"/>
      <path d="M123 32 H129 M123 38 H129 M123 64 H129 M123 70 H129" stroke="#1a140f" stroke-width="1.1"/>
      <!-- Internal return leaf-spring between handles -->
      <path d="M44 42 C56 47 56 53 44 58" stroke="#5d5043" stroke-width="1.8"/>
      <!-- Upper ergonomic crimson-dipped insulated handle -->
      <path d="M18 22 C36 24 58 31 78 44 L73 51 C54 41 34 36 17 34 C13 33 13 22 18 22 Z" fill="#b53226" stroke-width="2.6"/>
      <path d="M25 27 C38 29 52 34 65 41" stroke="#f8f2e4" stroke-width="1.2" stroke-opacity="0.5"/>
      <!-- Lower ergonomic crimson-dipped insulated handle -->
      <path d="M18 78 C36 76 58 69 78 56 L73 49 C54 59 34 64 17 66 C13 67 13 78 18 78 Z" fill="#b53226" stroke-width="2.6"/>
      <path d="M25 73 C38 71 52 66 65 59" stroke="#f8f2e4" stroke-width="1.2" stroke-opacity="0.5"/>
      <!-- Forged hardened-steel cutting jaws -->
      <path d="M76 44 L123 28 L127 33 L106 50 L78 52 Z" fill="#f8f2e4" stroke-width="2.5"/>
      <path d="M76 56 L123 72 L127 67 L106 50 L78 48 Z" fill="#e7d8bc" stroke-width="2.5"/>
      <!-- Beveled cutting edge highlights -->
      <path d="M96 47 L122 33 M96 53 L122 67" stroke="#5d5043" stroke-width="1.3"/>
      <!-- Heavy riveted circular box-joint pivot -->
      <circle cx="80" cy="50" r="10.5" fill="#c4ad86" stroke-width="2.5"/>
      <circle cx="80" cy="50" r="4.5" fill="#3f352c" stroke-width="1.6"/>
      <!-- Crisp snap-spark ticks at cut point -->
      <path d="M132 45 L141 41 M133 50 H143 M132 55 L141 59" stroke="#d9902b" stroke-width="2.1"/>
    </svg>""",

    "lockpick": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="114" cy="88" rx="28" ry="5" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Chunky industrial padlock on right -->
      <path d="M98 42 V28 A16 16 0 0 1 130 28 V42" stroke="#1a140f" stroke-width="8.5"/>
      <path d="M98 42 V28 A16 16 0 0 1 130 28 V42" stroke="#e7d8bc" stroke-width="4.2"/>
      <!-- Padlock body with inset bevel & rivets -->
      <rect x="88" y="42" width="52" height="42" rx="5" fill="#e7d8bc" stroke-width="2.6"/>
      <path d="M130 42 H135 C138 42 140 44 140 47 V79 C140 82 138 84 135 84 H130 Z" fill="#c4ad86" stroke="none"/>
      <rect x="94" y="48" width="40" height="30" rx="2.5" fill="#f8f2e4" stroke-width="1.4"/>
      <circle cx="93" cy="47" r="1.4" fill="#1a140f" stroke="none"/>
      <circle cx="135" cy="47" r="1.4" fill="#1a140f" stroke="none"/>
      <circle cx="93" cy="79" r="1.4" fill="#1a140f" stroke="none"/>
      <circle cx="135" cy="79" r="1.4" fill="#1a140f" stroke="none"/>
      <!-- Keyhole escutcheon -->
      <circle cx="114" cy="60" r="5" fill="#3f352c" stroke-width="1.6"/>
      <path d="M111.5 64 L110.5 73 H117.5 L116.5 64 Z" fill="#3f352c" stroke-width="1.5"/>
      <!-- Unlock click-ticks near shackle -->
      <path d="M136 22 L144 17 M138 29 L147 28" stroke="#d9902b" stroke-width="2.0"/>
      <!-- Knurled-handle hook pick entering from left -->
      <rect x="14" y="37" width="38" height="12" rx="3" fill="#3f352c" stroke-width="2.4"/>
      <path d="M22 39 V47 M29 39 V47 M36 39 V47 M43 39 V47" stroke="#e7d8bc" stroke-width="1.15" stroke-opacity="0.65"/>
      <path d="M52 43 H96 L104 37 L107 40" stroke="#1a140f" stroke-width="2.6"/>
      <!-- L-shaped steel tension wrench below -->
      <path d="M18 71 H96 L104 63" stroke="#1a140f" stroke-width="4.2"/>
      <path d="M18 71 H96 L104 63" stroke="#e7d8bc" stroke-width="1.7"/>
      <!-- Rotational torque arc -->
      <path d="M74 53 A12 12 0 0 1 74 67" stroke="#b53226" stroke-width="1.8"/>
      <path d="M70 64 L74 68 L78 64" stroke="#b53226" stroke-width="1.6"/>
    </svg>""",

    "decoder": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="82" cy="89" rx="54" ry="6" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Coiled sensor cable from handheld unit to acoustic dial probe -->
      <path d="M84 44 C95 44 95 56 102 56 C109 56 108 66 117 66" stroke="#1a140f" stroke-width="2.5"/>
      <path d="M90 48 C93 52 97 50 99 54 M103 58 C105 62 109 61 112 64" stroke="#5d5043" stroke-width="1.4"/>
      <!-- Retro 1980s chamfered handheld decoder casing -->
      <path d="M24 14 H76 L84 22 V82 H32 L24 74 Z" fill="#e7d8bc" stroke-width="2.6"/>
      <path d="M76 14 L84 22 V82 H76 Z" fill="#c4ad86" stroke-width="1.5"/>
      <!-- Top sensor antenna stub -->
      <path d="M36 14 V7 M44 14 V9" stroke-width="2.4"/>
      <!-- Recessed dark CRT/LCD display screen -->
      <rect x="31" y="21" width="40" height="22" rx="2.5" fill="#3f352c" stroke-width="1.8"/>
      <!-- Phosphor-green acoustic signal bars inside screen -->
      <path d="M37 37 V31 M44 37 V26 M51 37 V29 M58 37 V24 M65 37 V32" stroke="#62c983" stroke-width="2.6"/>
      <!-- 3x3 tactile keypad grid -->
      <circle cx="38" cy="52" r="2.6" fill="#5d5043" stroke-width="1.3"/>
      <circle cx="51" cy="52" r="2.6" fill="#5d5043" stroke-width="1.3"/>
      <circle cx="64" cy="52" r="2.6" fill="#5d5043" stroke-width="1.3"/>
      <circle cx="38" cy="62" r="2.6" fill="#5d5043" stroke-width="1.3"/>
      <circle cx="51" cy="62" r="2.6" fill="#5d5043" stroke-width="1.3"/>
      <circle cx="64" cy="62" r="2.6" fill="#d9902b" stroke-width="1.3"/>
      <circle cx="38" cy="72" r="2.6" fill="#5d5043" stroke-width="1.3"/>
      <circle cx="51" cy="72" r="2.6" fill="#5d5043" stroke-width="1.3"/>
      <circle cx="64" cy="72" r="2.6" fill="#b53226" stroke-width="1.3"/>
      <!-- Circular combination dial + suction-cup acoustic probe on right -->
      <circle cx="127" cy="62" r="19" fill="#f8f2e4" stroke-width="2.5"/>
      <circle cx="127" cy="62" r="13.5" fill="#e7d8bc" stroke-width="1.5"/>
      <circle cx="127" cy="62" r="6.5" fill="#5d5043" stroke-width="1.6"/>
      <path d="M127 45 V49 M127 75 V79 M110 62 H114 M140 62 H144 M115 50 L118 53 M136 71 L139 74 M139 50 L136 53 M118 71 L115 74" stroke-width="1.5"/>
      <!-- Acoustic probe pulse waves -->
      <path d="M119 36 C124 33 130 33 135 36 M115 30 C122 26 132 26 139 30" stroke="#2c8249" stroke-width="1.7"/>
    </svg>""",

    "tape_player": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="80" cy="89" rx="58" ry="6" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Angled telescoping radio antenna -->
      <path d="M124 27 L146 9" stroke-width="2.2"/>
      <circle cx="146" cy="9" r="2.2" fill="#e7d8bc" stroke-width="1.4"/>
      <!-- Top fold-down chrome carry handle -->
      <path d="M36 28 L42 14 H118 L124 28" stroke="#1a140f" stroke-width="4.4"/>
      <path d="M36 28 L42 14 H118 L124 28" stroke="#e7d8bc" stroke-width="1.8"/>
      <rect x="64" y="11" width="32" height="6" rx="2" fill="#3f352c" stroke-width="1.6"/>
      <!-- Top transport push-keys (including crimson REC key) & rotary knobs -->
      <rect x="44" y="23" width="9" height="6" rx="1" fill="#b53226" stroke-width="1.6"/>
      <rect x="55" y="23" width="9" height="6" rx="1" fill="#f8f2e4" stroke-width="1.6"/>
      <rect x="66" y="23" width="9" height="6" rx="1" fill="#f8f2e4" stroke-width="1.6"/>
      <rect x="77" y="23" width="9" height="6" rx="1" fill="#efb44c" stroke-width="1.6"/>
      <rect x="100" y="22" width="10" height="7" rx="1.5" fill="#5d5043" stroke-width="1.6"/>
      <!-- Retro TR-60 boombox main chassis -->
      <path d="M20 33 L28 28 H132 L140 33 V82 H20 Z" fill="#e7d8bc" stroke-width="2.6"/>
      <path d="M20 33 H140 V82 H20 Z" fill="#e7d8bc" stroke-width="2.4"/>
      <!-- Ochre right trim side accent -->
      <path d="M132 33 H140 V82 H132 Z" fill="#d9902b" stroke-width="1.5"/>
      <!-- Top horizontal tuning dial scale strip -->
      <rect x="57" y="38" width="46" height="10" rx="1.5" fill="#f8f2e4" stroke-width="1.6"/>
      <path d="M63 41 V45 M70 41 V45 M77 41 V45 M84 41 V45 M91 41 V45 M97 41 V45" stroke="#2b2118" stroke-width="1.05"/>
      <path d="M81 38 V48" stroke="#b53226" stroke-width="2.0"/>
      <!-- Left circular slatted speaker grille -->
      <circle cx="38" cy="59" r="15.5" fill="#5d5043" stroke-width="2.2"/>
      <circle cx="38" cy="59" r="6" fill="#3f352c" stroke-width="1.2"/>
      <path d="M24 53 H52 M23 59 H53 M24 65 H52" stroke="#e7d8bc" stroke-width="1.4"/>
      <!-- Right circular slatted speaker grille -->
      <circle cx="116" cy="59" r="15.5" fill="#5d5043" stroke-width="2.2"/>
      <circle cx="116" cy="59" r="6" fill="#3f352c" stroke-width="1.2"/>
      <path d="M102 53 H130 M101 59 H131 M102 65 H130" stroke="#e7d8bc" stroke-width="1.4"/>
      <!-- Central recessed cassette deck bay with ochre frame -->
      <rect x="57" y="53" width="40" height="23" rx="2" fill="#3f352c" stroke="#d9902b" stroke-width="2.2"/>
      <rect x="62" y="56" width="30" height="5" fill="#e7d8bc" stroke="none"/>
      <circle cx="69" cy="67" r="4.2" fill="#f8f2e4" stroke="#1a140f" stroke-width="1.4"/>
      <circle cx="69" cy="67" r="1.5" fill="#1a140f" stroke="none"/>
      <circle cx="85" cy="67" r="4.2" fill="#f8f2e4" stroke="#1a140f" stroke-width="1.4"/>
      <circle cx="85" cy="67" r="1.5" fill="#1a140f" stroke="none"/>
    </svg>""",

    "cassette_set": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="82" cy="89" rx="56" ry="6" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Back cassette tilted slightly behind -->
      <g transform="rotate(-7 62 42)">
        <rect x="20" y="16" width="84" height="52" rx="4" fill="#c4ad86" stroke-width="2.4"/>
        <rect x="27" y="22" width="70" height="24" rx="2" fill="#efb44c" stroke-width="1.5"/>
        <path d="M32 28 H92" stroke="#1a140f" stroke-width="1.2"/>
        <rect x="42" y="34" width="40" height="10" rx="2" fill="#3f352c" stroke-width="1.3"/>
        <circle cx="51" cy="39" r="3.4" fill="#f8f2e4" stroke="none"/>
        <circle cx="73" cy="39" r="3.4" fill="#f8f2e4" stroke="none"/>
        <path d="M34 68 L39 58 H85 L90 68 Z" fill="#e7d8bc" stroke-width="1.5"/>
      </g>
      <!-- Foreground cassette crisp cream with retro stripes -->
      <g transform="rotate(4 96 58)">
        <rect x="52" y="32" width="88" height="54" rx="4" fill="#f8f2e4" stroke-width="2.6"/>
        <!-- Corner housing screws -->
        <circle cx="57" cy="37" r="1.3" fill="#1a140f" stroke="none"/>
        <circle cx="135" cy="37" r="1.3" fill="#1a140f" stroke="none"/>
        <circle cx="57" cy="81" r="1.3" fill="#1a140f" stroke="none"/>
        <circle cx="135" cy="81" r="1.3" fill="#1a140f" stroke="none"/>
        <!-- Label band with dual retro stripes -->
        <rect x="59" y="38" width="74" height="31" rx="2" fill="#e7d8bc" stroke-width="1.6"/>
        <path d="M60 44 H132" stroke="#b53226" stroke-width="2.6"/>
        <path d="M60 48 H132" stroke="#d9902b" stroke-width="2.0"/>
        <!-- Central recessed magnetic tape window -->
        <rect x="73" y="52" width="46" height="13" rx="2.5" fill="#3f352c" stroke-width="1.6"/>
        <!-- Dual toothed white tape spools -->
        <circle cx="84" cy="58.5" r="4.6" fill="#f8f2e4" stroke="#1a140f" stroke-width="1.4"/>
        <circle cx="84" cy="58.5" r="1.6" fill="#1a140f" stroke="none"/>
        <circle cx="108" cy="58.5" r="4.6" fill="#f8f2e4" stroke="#1a140f" stroke-width="1.4"/>
        <circle cx="108" cy="58.5" r="1.6" fill="#1a140f" stroke="none"/>
        <!-- Lower trapezoid tape head bridge with alignment holes -->
        <path d="M66 86 L72 74 H120 L126 86 Z" fill="#c4ad86" stroke-width="1.8"/>
        <circle cx="81" cy="81" r="2.2" fill="#3f352c" stroke="none"/>
        <circle cx="111" cy="81" r="2.2" fill="#3f352c" stroke="none"/>
        <circle cx="96" cy="82" r="1.6" fill="#3f352c" stroke="none"/>
      </g>
    </svg>""",

    "coffee_maker": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="78" cy="88" rx="46" ry="6.5" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Warming base plinth -->
      <path d="M32 76 L62 66 L114 78 L84 89 Z" fill="#5d5043" stroke-width="2.5"/>
      <path d="M32 76 V83 L84 95 L114 84 V78 L84 89 Z" fill="#3f352c" stroke-width="2.3"/>
      <!-- Rear vertical water reservoir column -->
      <path d="M36 74 V26 L64 17 L80 21 V69 L52 78 Z" fill="#e7d8bc" stroke-width="2.5"/>
      <path d="M52 31 V78 L80 69 V21 Z" fill="#c4ad86" stroke-width="1.6"/>
      <!-- Water sight-glass gauge ticks -->
      <rect x="41" y="36" width="6" height="30" rx="1.5" fill="#f8f2e4" stroke-width="1.4"/>
      <path d="M41 44 H47 M41 52 H47 M41 60 H47" stroke="#2b2118" stroke-width="1.1"/>
      <!-- Upper overhanging brew-head canopy -->
      <path d="M34 22 L68 11 L110 21 V35 L76 46 L34 35 Z" fill="#f8f2e4" stroke-width="2.6"/>
      <path d="M34 22 L76 33 V46 L34 35 Z" fill="#e7d8bc" stroke-width="1.7"/>
      <path d="M76 33 L110 21 V35 L76 46 Z" fill="#c4ad86" stroke-width="1.7"/>
      <!-- Glowing amber/crimson power pilot lamp & rocker switch -->
      <circle cx="88" cy="36" r="3.4" fill="#efb44c" stroke="#1a140f" stroke-width="1.5"/>
      <rect x="97" y="30" width="6" height="7" rx="1" fill="#b53226" stroke-width="1.3"/>
      <!-- Drip filter nozzle -->
      <path d="M84 44 V49" stroke="#3f352c" stroke-width="2.6"/>
      <!-- Glass carafe / stout mug on warming plate -->
      <path d="M69 52 H101 L104 79 H66 Z" fill="#f8f2e4" stroke-width="2.4"/>
      <!-- Rich dark brewed coffee inside carafe -->
      <path d="M68 63 H102 L104 79 H66 Z" fill="#4e321e" stroke-width="1.4"/>
      <ellipse cx="85" cy="63" rx="17" ry="2.6" fill="#6b452a" stroke="#1a140f" stroke-width="1.2"/>
      <!-- Carafe handle -->
      <path d="M101 56 H109 C114 56 114 72 108 72 H103" stroke="#1a140f" stroke-width="2.6"/>
      <!-- 3 delicate curling steam wisps rising above -->
      <path d="M122 44 C118 37 126 32 122 25 M131 48 C127 41 135 36 131 29 M126 60 C123 55 129 51 126 46" stroke="#2b2118" stroke-width="1.7" stroke-opacity="0.75"/>
    </svg>""",

    "desk_fan": """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="100" viewBox="0 0 160 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="80" cy="90" rx="34" ry="5.5" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Weighted stepped circular pedestal base -->
      <ellipse cx="80" cy="86" rx="28" ry="7.5" fill="#c4ad86" stroke-width="2.5"/>
      <ellipse cx="80" cy="82" rx="21" ry="5.5" fill="#e7d8bc" stroke-width="1.8"/>
      <!-- Front speed push-buttons on base -->
      <rect x="69" y="83" width="5" height="3.5" rx="0.8" fill="#3f352c" stroke="none"/>
      <rect x="77" y="84" width="6" height="3.5" rx="0.8" fill="#d9902b" stroke="none"/>
      <rect x="86" y="83" width="5" height="3.5" rx="0.8" fill="#3f352c" stroke="none"/>
      <!-- Curved gooseneck neck & oscillation stem -->
      <path d="M80 80 V62" stroke="#1a140f" stroke-width="5.2"/>
      <path d="M80 80 V62" stroke="#e7d8bc" stroke-width="2.0"/>
      <!-- Protective outer wire-mesh cage -->
      <circle cx="80" cy="39" r="29" fill="#f8f2e4" fill-opacity="0.78" stroke-width="2.7"/>
      <!-- 4 sculpted ochre-brass fan blades inside cage -->
      <path d="M80 39 C71 24 84 14 91 22 C95 27 89 35 80 39 Z" fill="#efb44c" stroke-width="2.0"/>
      <path d="M80 39 C95 30 105 43 97 50 C92 54 84 48 80 39 Z" fill="#d9902b" stroke-width="2.0"/>
      <path d="M80 39 C89 54 76 64 69 56 C65 51 71 43 80 39 Z" fill="#efb44c" stroke-width="2.0"/>
      <path d="M80 39 C65 48 55 35 63 28 C68 24 76 30 80 39 Z" fill="#d9902b" stroke-width="2.0"/>
      <!-- Concentric safety rings & radial guard spokes over blades -->
      <circle cx="80" cy="39" r="19" stroke="#2b2118" stroke-width="1.15" stroke-opacity="0.75"/>
      <path d="M80 10 V68 M51 39 H109 M59.5 18.5 L100.5 59.5 M100.5 18.5 L59.5 59.5" stroke="#2b2118" stroke-width="0.95" stroke-opacity="0.55"/>
      <!-- Central spinner hub cap -->
      <circle cx="80" cy="39" r="6.5" fill="#e7d8bc" stroke-width="2.2"/>
      <circle cx="80" cy="39" r="2.2" fill="#3f352c" stroke="none"/>
      <!-- Delicate airflow breeze wisps -->
      <path d="M117 27 C124 25 130 27 137 25 M119 39 C127 37 134 39 142 37 M117 51 C124 49 130 51 136 49" stroke="#2b2118" stroke-width="1.6" stroke-opacity="0.7"/>
    </svg>""",

    "padlock": """<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100" fill="none" stroke="#1a140f" stroke-linecap="round" stroke-linejoin="round">
      <ellipse cx="50" cy="91" rx="28" ry="4.5" fill="#2b1e10" fill-opacity="0.14" stroke="none"/>
      <!-- Thick hardened-steel U-shackle -->
      <path d="M31 44 V30 A19 19 0 0 1 69 30 V44" stroke="#1a140f" stroke-width="11"/>
      <path d="M31 44 V30 A19 19 0 0 1 69 30 V44" stroke="#e7d8bc" stroke-width="5.5"/>
      <path d="M35 28 A15.5 15.5 0 0 1 56 15" stroke="#f8f2e4" stroke-width="1.8"/>
      <!-- Locking collar sleeves -->
      <rect x="25" y="40" width="12" height="6" rx="1" fill="#c4ad86" stroke-width="1.8"/>
      <rect x="63" y="40" width="12" height="6" rx="1" fill="#c4ad86" stroke-width="1.8"/>
      <!-- Heavy chamfered steel/brass body -->
      <rect x="20" y="44" width="60" height="44" rx="6" fill="#e7d8bc" stroke-width="3.0"/>
      <!-- Shaded right bevel with crisp diagonal ink hatching -->
      <path d="M68 44 H74 C77.3 44 80 46.7 80 50 V82 C80 85.3 77.3 88 74 88 H68 Z" fill="#c4ad86" stroke="none"/>
      <path d="M70 50 L78 46 M70 58 L78 54 M70 66 L78 62 M70 74 L78 70 M70 82 L78 78" stroke="#2b2118" stroke-width="1.05" stroke-opacity="0.55"/>
      <!-- Re-stroke clean outer border over bevel -->
      <rect x="20" y="44" width="60" height="44" rx="6" stroke-width="3.0"/>
      <!-- Recessed inner face plate + 4 corner rivets -->
      <rect x="28" y="51" width="44" height="30" rx="3" fill="#f8f2e4" stroke-width="1.7"/>
      <circle cx="25" cy="49" r="1.8" fill="#1a140f" stroke="none"/>
      <circle cx="75" cy="49" r="1.8" fill="#1a140f" stroke="none"/>
      <circle cx="25" cy="83" r="1.8" fill="#1a140f" stroke="none"/>
      <circle cx="75" cy="83" r="1.8" fill="#1a140f" stroke="none"/>
      <!-- Escutcheon keyhole plate -->
      <circle cx="50" cy="63" r="5.8" fill="#3f352c" stroke-width="1.8"/>
      <path d="M47 67.5 L45.5 76.5 H54.5 L53 67.5 Z" fill="#3f352c" stroke-width="1.8"/>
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
    parser = argparse.ArgumentParser(description="Build tech tree textures and SVG icons.")
    parser.add_argument("--icons-only", action="store_true", help="Regenerate only the 24 tech tree SVG icons.")
    args = parser.parse_args()

    if not args.icons_only:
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

        for name, svg in PROPS.items():
            with open(os.path.join(PROPS_DIR, f"{name}.svg"), "w", encoding="utf-8") as f:
                f.write(svg)

    for name, svg in ICONS.items():
        scaled_svg = (
            svg.replace('width="160" height="100"', 'width="480" height="300"')
               .replace('width="100" height="100"', 'width="300" height="300"')
        )
        ET.fromstring(scaled_svg)
        with open(os.path.join(ICONS_DIR, f"icon_{name}.svg"), "w", encoding="utf-8") as f:
            f.write(scaled_svg)

    print(f"Generated {len(ICONS)} validated tech tree SVG icons in:", ICONS_DIR)


if __name__ == "__main__":
    main()
