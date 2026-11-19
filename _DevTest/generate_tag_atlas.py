"""Generate the 1024x1024 Baggage Tag Texture Atlas for Lost & Found.

Contains 6 international pictorial tag variations (4x2 grid, each cell 256x512):
  0: Standard Airline Barcode Tag (KBP / 752, barcode, delta glyph)
  1: VIP / Priority Tag (Fiery red/orange, bold 'VIP', crown)
  2: Heavy Tag (Aviation yellow, hazard chevrons, weight icon '> 23')
  3: Fragile Tag (White, red border, wine glass / crack pictogram)
  4: Personal ID Tag (Leather holder, stitching, passenger card window)
  5: Torn Off Stub (Plastic loop, jagged ripped paper, transparent bottom)
  6-7: Empty / Reserved

Follows strict user rule: NO words on tags, only 'VIP' and international numbers/symbols.
Supersampled 2x (2048x2048 down to 1024x1024) for ultra-crisp edges.
"""

from pathlib import Path
import math
from PIL import Image, ImageDraw, ImageFont

W, H = 2048, 2048
COLS, ROWS = 4, 2
CW = W // COLS  # 512 at 2x
CH = H // ROWS  # 1024 at 2x

img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)

def load_font(size: int, bold: bool = False):
    names = [
        "arialbd.ttf" if bold else "arial.ttf",
        "segoeuib.ttf" if bold else "segoeui.ttf",
        "consola.ttf",
    ]
    for name in names:
        try:
            return ImageFont.truetype(name, size)
        except Exception:
            continue
    return ImageFont.load_default()

font_huge = load_font(130, bold=True)
font_large = load_font(80, bold=True)
font_med = load_font(52, bold=True)
font_small = load_font(34, bold=True)
font_mono = load_font(28, bold=False)

def draw_eyelet(d: ImageDraw.ImageDraw, cx: int, cy: int, r_outer: int = 24, r_inner: int = 12):
    """Draws metallic brass reinforcement eyelet with punch hole."""
    d.ellipse([cx - r_outer, cy - r_outer, cx + r_outer, cy + r_outer], fill=(195, 160, 75, 255), outline=(130, 100, 40, 255), width=3)
    d.ellipse([cx - r_inner, cy - r_inner, cx + r_inner, cy + r_inner], fill=(30, 30, 30, 255))

def draw_strap_loop(d: ImageDraw.ImageDraw, cx: int, top_y: int, eyelet_y: int):
    """Draws a nylon/plastic hanging strap loop going up from the eyelet."""
    # Loop strap
    strap_w = 12
    d.line([(cx - 8, top_y), (cx - 4, eyelet_y - 10)], fill=(40, 40, 45, 255), width=strap_w)
    d.line([(cx + 8, top_y), (cx + 4, eyelet_y - 10)], fill=(30, 30, 35, 255), width=strap_w)
    d.arc([cx - 24, top_y - 16, cx + 24, top_y + 16], 180, 360, fill=(40, 40, 45, 255), width=strap_w)

def draw_barcode(d: ImageDraw.ImageDraw, x0: int, y0: int, bw: int, bh: int, color=(25, 25, 25, 255), code_str=""):
    """Draws dense procedural barcode bars and optional numeric code."""
    pattern = [2, 1, 3, 1, 1, 2, 4, 1, 2, 3, 1, 1, 3, 2, 1, 4, 1, 2, 1, 3, 2, 1, 1, 3, 1, 4, 2, 1, 2, 3, 1, 1, 2, 4, 1, 3, 2, 1, 3, 1, 1, 2]
    total_weight = sum(pattern)
    step = bw / total_weight
    curr_x = float(x0)
    for i, w_val in enumerate(pattern):
        bar_w = max(1.0, w_val * step)
        if i % 2 == 0:
            d.rectangle([int(curr_x), y0, int(curr_x + bar_w), y0 + bh], fill=color)
        curr_x += bar_w
    if code_str:
        # Centered monospace numbers under barcode
        bbox = font_mono.getbbox(code_str)
        tw = bbox[2] - bbox[0]
        d.text((x0 + (bw - tw) // 2, y0 + bh + 8), code_str, fill=color, font=font_mono)

# -------------------------------------------------------------
# 0: Standard Airline Barcode Tag (KBP / 752)
# -------------------------------------------------------------
def render_tag_0(d: ImageDraw.ImageDraw, ox: int, oy: int):
    tx0, ty0 = ox + 48, oy + 80
    tx1, ty1 = ox + CW - 48, oy + CH - 60
    draw_strap_loop(d, ox + CW // 2, oy + 20, ty0 + 60)
    # Card backing
    d.rounded_rectangle([tx0, ty0, tx1, ty1], radius=24, fill=(245, 244, 238, 255), outline=(200, 198, 190, 255), width=4)
    # Side notches
    notch_y = ty0 + 260
    d.ellipse([tx0 - 18, notch_y - 18, tx0 + 18, notch_y + 18], fill=(0, 0, 0, 0))
    d.ellipse([tx1 - 18, notch_y - 18, tx1 + 18, notch_y + 18], fill=(0, 0, 0, 0))
    draw_eyelet(d, ox + CW // 2, ty0 + 55, 26, 13)

    # Top header bar
    d.rectangle([tx0 + 12, ty0 + 105, tx1 - 12, ty0 + 125], fill=(30, 45, 60, 255))

    # Delta airline bird / chevron icon
    cx = ox + CW // 2
    d.polygon([(cx, ty0 + 145), (cx - 40, ty0 + 195), (cx, ty0 + 180), (cx + 40, ty0 + 195)], fill=(30, 45, 60, 255))

    # Big prominent Airport Code: KBP
    bbox = font_huge.getbbox("KBP")
    tw = bbox[2] - bbox[0]
    d.text((cx - tw // 2, ty0 + 200), "KBP", fill=(20, 25, 30, 255), font=font_huge)

    # Flight code & Gate
    d.line([(tx0 + 30, ty0 + 350), (tx1 - 30, ty0 + 350)], fill=(180, 180, 175, 255), width=3)
    d.text((tx0 + 40, ty0 + 370), "PS-752", fill=(40, 50, 60, 255), font=font_large)
    d.text((tx1 - 140, ty0 + 380), "B4", fill=(100, 110, 120, 255), font=font_med)

    # Mid divider
    d.line([(tx0 + 30, ty0 + 470), (tx1 - 30, ty0 + 470)], fill=(180, 180, 175, 255), width=3)

    # Circular transfer routing stamp
    d.ellipse([cx - 50, ty0 + 490, cx + 50, ty0 + 590], outline=(180, 50, 50, 180), width=4)
    d.polygon([(cx, ty0 + 510), (cx - 25, ty0 + 560), (cx + 25, ty0 + 560)], fill=(180, 50, 50, 180))

    # Barcode
    draw_barcode(d, tx0 + 36, ty0 + 640, (tx1 - tx0) - 72, 170, color=(25, 25, 30, 255), code_str="0 842 195 7234")

# -------------------------------------------------------------
# 1: VIP / Priority Tag (Fiery Red/Orange, Bold VIP, Crown)
# -------------------------------------------------------------
def render_tag_1(d: ImageDraw.ImageDraw, ox: int, oy: int):
    tx0, ty0 = ox + 48, oy + 80
    tx1, ty1 = ox + CW - 48, oy + CH - 60
    draw_strap_loop(d, ox + CW // 2, oy + 20, ty0 + 60)
    # Bright fiery red background
    d.rounded_rectangle([tx0, ty0, tx1, ty1], radius=24, fill=(228, 48, 28, 255), outline=(170, 30, 15, 255), width=5)
    draw_eyelet(d, ox + CW // 2, ty0 + 55, 28, 14)

    # Gold header bar
    d.rectangle([tx0 + 16, ty0 + 110, tx1 - 16, ty0 + 145], fill=(255, 205, 55, 255))
    d.rectangle([tx0 + 16, ty1 - 145, tx1 - 16, ty1 - 110], fill=(255, 205, 55, 255))

    cx = ox + CW // 2
    # Crown pictogram above VIP
    crown_y = ty0 + 210
    d.polygon([
        (cx - 70, crown_y + 45), (cx - 85, crown_y - 25), (cx - 35, crown_y + 15),
        (cx, crown_y - 45), (cx + 35, crown_y + 15), (cx + 85, crown_y - 25),
        (cx + 70, crown_y + 45)
    ], fill=(255, 220, 75, 255), outline=(255, 245, 180, 255))
    # Crown jewels (circles)
    for jx in (-85, -35, 0, 35, 85):
        jy = crown_y - 25 if abs(jx) == 85 else (crown_y - 45 if jx == 0 else crown_y + 15)
        d.ellipse([cx + jx - 8, jy - 8, cx + jx + 8, jy + 8], fill=(255, 255, 255, 255))

    # Giant VIP text
    bbox = font_huge.getbbox("VIP")
    tw = bbox[2] - bbox[0]
    # Gold drop shadow
    d.text((cx - tw // 2 + 5, ty0 + 315), "VIP", fill=(140, 20, 10, 255), font=font_huge)
    d.text((cx - tw // 2, ty0 + 310), "VIP", fill=(255, 255, 255, 255), font=font_huge)

    # Priority chevron arrows: >>>
    chev_y = ty0 + 490
    for i in (-1, 0, 1):
        chx = cx + i * 50
        d.polygon([(chx - 18, chev_y - 25), (chx + 12, chev_y), (chx - 18, chev_y + 25), (chx - 6, chev_y + 25), (chx + 24, chev_y), (chx - 6, chev_y - 25)], fill=(255, 220, 75, 255))

    # Barcode section at bottom
    d.rounded_rectangle([tx0 + 26, ty0 + 570, tx1 - 26, ty1 - 165], radius=12, fill=(250, 245, 240, 255))
    draw_barcode(d, tx0 + 40, ty0 + 585, (tx1 - tx0) - 80, 120, color=(30, 30, 30, 255), code_str="VIP 099 441")

# -------------------------------------------------------------
# 2: Heavy Tag (Aviation Yellow, Hazard Chevrons, Kettlebell '> 23')
# -------------------------------------------------------------
def render_tag_2(d: ImageDraw.ImageDraw, ox: int, oy: int):
    tx0, ty0 = ox + 48, oy + 80
    tx1, ty1 = ox + CW - 48, oy + CH - 60
    draw_strap_loop(d, ox + CW // 2, oy + 20, ty0 + 60)
    # Caution aviation yellow background
    d.rounded_rectangle([tx0, ty0, tx1, ty1], radius=24, fill=(255, 215, 10, 255), outline=(200, 160, 0, 255), width=5)
    draw_eyelet(d, ox + CW // 2, ty0 + 55, 28, 14)

    # Top diagonal hazard chevrons
    cx = ox + CW // 2
    chev_h = 45
    for band_y in (ty0 + 110, ty1 - 150):
        d.rectangle([tx0 + 10, band_y, tx1 - 10, band_y + chev_h], fill=(20, 20, 20, 255))
        for x in range(tx0 + 10, tx1, 50):
            d.polygon([(x, band_y), (x + 24, band_y), (x + 44, band_y + chev_h), (x + 20, band_y + chev_h)], fill=(255, 215, 10, 255))

    # Large kettlebell / weight pictogram
    kw = 180
    kh = 170
    kx = cx - kw // 2
    ky = ty0 + 260
    # Kettlebell handle
    d.arc([cx - 55, ky - 60, cx + 55, ky + 20], 180, 360, fill=(20, 20, 20, 255), width=28)
    # Kettlebell body
    d.rounded_rectangle([kx, ky, kx + kw, ky + kh], radius=36, fill=(20, 20, 20, 255))
    # Cutout text inside weight: > 23
    bbox = font_large.getbbox("> 23")
    tw = bbox[2] - bbox[0]
    d.text((cx - tw // 2, ky + 30), "> 23", fill=(255, 215, 10, 255), font=font_large)

    # Warning triangle
    tri_y = ty0 + 510
    d.polygon([(cx, tri_y), (cx - 55, tri_y + 90), (cx + 55, tri_y + 90)], fill=(20, 20, 20, 255))
    d.polygon([(cx, tri_y + 16), (cx - 40, tri_y + 82), (cx + 40, tri_y + 82)], fill=(255, 215, 10, 255))
    # Exclamation point
    d.line([(cx, tri_y + 35), (cx, tri_y + 60)], fill=(20, 20, 20, 255), width=8)
    d.ellipse([cx - 4, tri_y + 68, cx + 4, tri_y + 76], fill=(20, 20, 20, 255))

    # Barcode
    draw_barcode(d, tx0 + 36, ty0 + 650, (tx1 - tx0) - 72, 120, color=(20, 20, 20, 255), code_str="23.8 KG")

# -------------------------------------------------------------
# 3: Fragile Tag (White, Red Border, Wine Glass / Crack Pictogram)
# -------------------------------------------------------------
def render_tag_3(d: ImageDraw.ImageDraw, ox: int, oy: int):
    tx0, ty0 = ox + 48, oy + 80
    tx1, ty1 = ox + CW - 48, oy + CH - 60
    draw_strap_loop(d, ox + CW // 2, oy + 20, ty0 + 60)
    # Clean white background
    d.rounded_rectangle([tx0, ty0, tx1, ty1], radius=24, fill=(255, 255, 255, 255), outline=(210, 30, 40, 255), width=10)
    draw_eyelet(d, ox + CW // 2, ty0 + 55, 28, 14)

    cx = ox + CW // 2
    # Two upward orientation arrows: ^^
    for sx in (-120, 120):
        ax = cx + sx
        ay = ty0 + 260
        d.line([(ax, ay + 120), (ax, ay)], fill=(210, 30, 40, 255), width=16)
        d.polygon([(ax, ay - 20), (ax - 30, ay + 20), (ax + 30, ay + 20)], fill=(210, 30, 40, 255))

    # Wine Glass / Broken glass pictogram in center
    gy = ty0 + 220
    # Bowl
    d.pieslice([cx - 75, gy, cx + 75, gy + 150], 0, 180, fill=(210, 30, 40, 255))
    # Stem
    d.rectangle([cx - 9, gy + 140, cx + 9, gy + 240], fill=(210, 30, 40, 255))
    # Base
    d.ellipse([cx - 65, gy + 230, cx + 65, gy + 256], fill=(210, 30, 40, 255))

    # Crack lightning line through glass
    d.line([
        (cx - 20, gy - 10), (cx + 5, gy + 45), (cx - 15, gy + 85),
        (cx + 20, gy + 130), (cx - 5, gy + 175)
    ], fill=(255, 255, 255, 255), width=8)

    # Red seal banner
    d.line([(tx0 + 25, ty0 + 530), (tx1 - 25, ty0 + 530)], fill=(210, 30, 40, 255), width=4)

    # Barcode
    draw_barcode(d, tx0 + 36, ty0 + 580, (tx1 - tx0) - 72, 170, color=(210, 30, 40, 255), code_str="FRG 918 004")

# -------------------------------------------------------------
# 4: Personal Passenger ID Tag (Leather Holder, Stitching, ID Window)
# -------------------------------------------------------------
def render_tag_4(d: ImageDraw.ImageDraw, ox: int, oy: int):
    tx0, ty0 = ox + 48, oy + 80
    tx1, ty1 = ox + CW - 48, oy + CH - 60
    # Leather top strap with metal buckle
    cx = ox + CW // 2
    d.rectangle([cx - 16, oy + 20, cx + 16, ty0 + 40], fill=(50, 35, 25, 255))
    d.rectangle([cx - 24, oy + 40, cx + 24, oy + 65], fill=(200, 175, 95, 255), outline=(130, 100, 40, 255), width=4)

    # Dark brown leather tag body
    d.rounded_rectangle([tx0, ty0, tx1, ty1], radius=28, fill=(48, 36, 28, 255), outline=(32, 22, 16, 255), width=6)

    # Contrast saddle stitching (dashed beige line)
    pad = 18
    # Draw dashed border
    for step in range(tx0 + pad, tx1 - pad, 18):
        d.line([(step, ty0 + pad), (step + 9, ty0 + pad)], fill=(225, 210, 175, 255), width=3)
        d.line([(step, ty1 - pad), (step + 9, ty1 - pad)], fill=(225, 210, 175, 255), width=3)
    for step in range(ty0 + pad, ty1 - pad, 18):
        d.line([(tx0 + pad, step), (tx0 + pad, step + 9)], fill=(225, 210, 175, 255), width=3)
        d.line([(tx1 - pad, step), (tx1 - pad, step + 9)], fill=(225, 210, 175, 255), width=3)

    # Clear transparent plastic ID window
    wx0, wy0 = tx0 + 38, ty0 + 130
    wx1, wy1 = tx1 - 38, ty1 - 60
    d.rounded_rectangle([wx0, wy0, wx1, wy1], radius=16, fill=(245, 242, 235, 255), outline=(160, 140, 115, 255), width=4)

    # Inside ID card: passenger avatar silhouette
    px = cx
    py = wy0 + 80
    d.ellipse([px - 32, py - 32, px + 32, py + 32], fill=(60, 70, 85, 255))
    d.pieslice([px - 65, py + 20, px + 65, py + 140], 180, 360, fill=(60, 70, 85, 255))

    # Simulated text lines (name, phone, address bars)
    line_y = wy0 + 220
    for w_frac in (0.75, 0.55, 0.85, 0.65, 0.40):
        lw = int((wx1 - wx0 - 60) * w_frac)
        d.rounded_rectangle([wx0 + 30, line_y, wx0 + 30 + lw, line_y + 16], radius=8, fill=(80, 90, 105, 255))
        line_y += 44

# -------------------------------------------------------------
# 5: Torn Off Stub (Plastic Loop, Ripped Ragged Paper, Alpha Bottom)
# -------------------------------------------------------------
def render_tag_5(d: ImageDraw.ImageDraw, ox: int, oy: int):
    tx0, ty0 = ox + 48, oy + 80
    tx1 = ox + CW - 48
    draw_strap_loop(d, ox + CW // 2, oy + 20, ty0 + 60)

    # Ripped off paper stub (only top 25% exists, bottom is discarded by alpha!)
    # Jagged torn edge points
    tear_pts = [
        (tx0, ty0 + 20),
        (tx0 + 20, ty0 + 12),
        (tx1 - 20, ty0 + 12),
        (tx1, ty0 + 20),
        (tx1, ty0 + 190),
        (tx1 - 25, ty0 + 175),
        (tx1 - 50, ty0 + 210),
        (tx1 - 85, ty0 + 165),
        (tx1 - 120, ty0 + 225),
        (tx1 - 165, ty0 + 170),
        (tx1 - 210, ty0 + 215),
        (tx1 - 260, ty0 + 160),
        (tx1 - 310, ty0 + 205),
        (tx0 + 40, ty0 + 175),
        (tx0, ty0 + 195),
    ]
    d.polygon(tear_pts, fill=(240, 238, 230, 255), outline=(190, 185, 175, 255))
    draw_eyelet(d, ox + CW // 2, ty0 + 55, 28, 14)

    # Frayed paper fibers along the tear
    for i in range(len(tear_pts) - 5, len(tear_pts) - 1):
        p1 = tear_pts[i]
        p2 = tear_pts[i + 1]
        mx = (p1[0] + p2[0]) // 2
        my = (p1[1] + p2[1]) // 2
        d.line([(mx, my), (mx + 4, my + 14)], fill=(255, 255, 255, 200), width=3)
        d.line([(mx - 6, my - 2), (mx - 2, my + 10)], fill=(220, 215, 205, 200), width=2)

    # Remnant barcode snippet on the stub
    draw_barcode(d, tx0 + 36, ty0 + 110, (tx1 - tx0) - 72, 45, color=(35, 35, 40, 255))

# Render all 6 variations
render_tag_0(draw, 0 * CW, 0 * CH)
render_tag_1(draw, 1 * CW, 0 * CH)
render_tag_2(draw, 2 * CW, 0 * CH)
render_tag_3(draw, 3 * CW, 0 * CH)
render_tag_4(draw, 0 * CW, 1 * CH)
render_tag_5(draw, 1 * CW, 1 * CH)

# Downsample 2x with high quality Lanczos filter
final_img = img.resize((1024, 1024), Image.Resampling.LANCZOS)
out_path = Path("assets/textures/baggage/tag_atlas.png")
out_path.parent.mkdir(parents=True, exist_ok=True)
final_img.save(out_path, "PNG")
print(f"Baggage Tag Atlas successfully saved to: {out_path} ({final_img.size[0]}x{final_img.size[1]})")
