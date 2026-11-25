"""Generate the 1024x1024 Baggage Tag Texture Atlas for Lost & Found.

Contains 6 international pictorial tag variations (4x2 grid, each cell 256x512):
  0: Standard Airline Barcode Tag (KBP / PS-752, barcode, delta glyph)
  1: VIP / Priority Tag (Fiery red/orange, bold 'VIP', crown)
  2: Heavy Tag (Aviation yellow, hazard chevrons, weight icon '> 23')
  3: Fragile Tag (White, red border, wine glass / crack pictogram)
  4: Personal ID Tag (Leather holder, stitching, passenger card window)
  5: Torn Off Stub (Jagged ripped paper, alpha bottom)
  6-7: Empty / Reserved

No 2D painted strap loops: hanging tags attach via real 3D closed-loop cord geometry,
and lid sticker tags adhere cleanly without phantom strings.
Supersampled 2x (2048x2048 down to 1024x1024) for ultra-crisp edges.
"""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

W, H = 2048, 2048
COLS, ROWS = 4, 2
CW = W // COLS  # 512 at 2x
CH = H // ROWS  # 1024 at 2x

# Safe card padding inside each 512x1024 cell (prevents mipmap bleed across cells)
PAD_X = 32
PAD_Y = 16
EYELET_REL_Y = 52  # Center of brass eyelet relative to card top (ty0)

# Transparent edge colors matching each tag so linear/mipmap filtering has zero black alpha halos.
CELL_BG_COLORS = [
    (245, 244, 238, 0),  # 0: white/cream paper
    (228, 48, 28, 0),    # 1: VIP red
    (255, 215, 10, 0),   # 2: yellow heavy
    (210, 30, 40, 0),    # 3: fragile red border
    (52, 38, 28, 0),     # 4: dark brown leather
    (242, 240, 232, 0),  # 5: torn cream paper
]

img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)
for idx, col in enumerate(CELL_BG_COLORS):
    cx0 = (idx % COLS) * CW
    cy0 = (idx // COLS) * CH
    draw.rectangle([cx0, cy0, cx0 + CW - 1, cy0 + CH - 1], fill=col)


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


font_huge = load_font(126, bold=True)
font_large = load_font(78, bold=True)
font_med = load_font(52, bold=True)
font_gate = load_font(46, bold=True)
font_small = load_font(34, bold=True)
font_mono = load_font(28, bold=False)


def draw_eyelet(d: ImageDraw.ImageDraw, cx: int, cy: int, r_outer: int = 24, r_inner: int = 12):
    """Draws metallic brass reinforcement eyelet with dark punch hole."""
    d.ellipse(
        [cx - r_outer, cy - r_outer, cx + r_outer, cy + r_outer],
        fill=(195, 160, 75, 255),
        outline=(130, 100, 40, 255),
        width=3,
    )
    d.ellipse([cx - r_inner, cy - r_inner, cx + r_inner, cy + r_inner], fill=(28, 28, 32, 255))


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
        bbox = font_mono.getbbox(code_str)
        tw = bbox[2] - bbox[0]
        d.text((x0 + (bw - tw) // 2, y0 + bh + 10), code_str, fill=color, font=font_mono)


def draw_hazard_band(dst_img: Image.Image, x0: int, y0: int, x1: int, y1: int):
    """Draws cleanly clipped diagonal black/yellow hazard chevrons inside [x0, y0, x1, y1]."""
    bw = x1 - x0
    bh = y1 - y0
    band = Image.new("RGBA", (bw, bh), (20, 20, 20, 255))
    bd = ImageDraw.Draw(band)
    for sx in range(-bh, bw + bh, 50):
        bd.polygon([(sx, 0), (sx + 24, 0), (sx + 24 + bh // 2, bh), (sx + bh // 2, bh)], fill=(255, 215, 10, 255))
    dst_img.paste(band, (x0, y0))


# -------------------------------------------------------------
# 0: Standard Airline Barcode Tag (KBP / PS-752)
# -------------------------------------------------------------
def render_tag_0(d: ImageDraw.ImageDraw, ox: int, oy: int):
    tx0, ty0 = ox + PAD_X, oy + PAD_Y
    tx1, ty1 = ox + CW - PAD_X, oy + CH - PAD_Y
    cx = ox + CW // 2

    d.rounded_rectangle([tx0, ty0, tx1, ty1], radius=24, fill=(245, 244, 238, 255), outline=(195, 192, 184, 255), width=4)
    # Perforation side notches (transparent matching paper RGB so no dark edge halo)
    notch_y = ty0 + 275
    d.ellipse([tx0 - 18, notch_y - 18, tx0 + 18, notch_y + 18], fill=(245, 244, 238, 0))
    d.ellipse([tx1 - 18, notch_y - 18, tx1 + 18, notch_y + 18], fill=(245, 244, 238, 0))
    draw_eyelet(d, cx, ty0 + EYELET_REL_Y, 26, 13)

    # Top header bar
    d.rectangle([tx0 + 14, ty0 + 105, tx1 - 14, ty0 + 127], fill=(30, 45, 60, 255))

    # Delta chevron icon
    d.polygon([(cx, ty0 + 152), (cx - 42, ty0 + 204), (cx, ty0 + 188), (cx + 42, ty0 + 204)], fill=(30, 45, 60, 255))

    # Big prominent Airport Code: KBP
    bbox = font_huge.getbbox("KBP")
    tw = bbox[2] - bbox[0]
    d.text((cx - tw // 2, ty0 + 218), "KBP", fill=(20, 25, 30, 255), font=font_huge)

    # Flight code & Gate cleanly separated with boxed gate badge
    d.line([(tx0 + 30, ty0 + 375), (tx1 - 30, ty0 + 375)], fill=(180, 180, 175, 255), width=3)
    d.text((tx0 + 34, ty0 + 402), "PS-752", fill=(35, 45, 55, 255), font=font_med)

    gate_txt = "B4"
    gbbox = font_gate.getbbox(gate_txt)
    gtw = gbbox[2] - gbbox[0]
    gth = gbbox[3] - gbbox[1]
    bx1 = tx1 - 32
    bx0 = bx1 - gtw - 28
    by0 = ty0 + 398
    by1 = by0 + gth + 24
    d.rounded_rectangle([bx0, by0, bx1, by1], radius=8, fill=(30, 45, 60, 255))
    d.text((bx0 + 14, by0 + 8), gate_txt, fill=(245, 244, 238, 255), font=font_gate)

    # Mid divider
    d.line([(tx0 + 30, ty0 + 495), (tx1 - 30, ty0 + 495)], fill=(180, 180, 175, 255), width=3)

    # Circular transfer routing stamp
    d.ellipse([cx - 52, ty0 + 522, cx + 52, ty0 + 626], outline=(185, 50, 50, 200), width=5)
    d.polygon([(cx, ty0 + 544), (cx - 26, ty0 + 594), (cx + 26, ty0 + 594)], fill=(185, 50, 50, 200))

    # Barcode
    draw_barcode(d, tx0 + 36, ty0 + 685, (tx1 - tx0) - 72, 185, color=(25, 25, 30, 255), code_str="0 842 195 7234")


# -------------------------------------------------------------
# 1: VIP / Priority Tag (Fiery Red/Orange, Bold VIP, Crown)
# -------------------------------------------------------------
def render_tag_1(d: ImageDraw.ImageDraw, ox: int, oy: int):
    tx0, ty0 = ox + PAD_X, oy + PAD_Y
    tx1, ty1 = ox + CW - PAD_X, oy + CH - PAD_Y
    cx = ox + CW // 2

    d.rounded_rectangle([tx0, ty0, tx1, ty1], radius=24, fill=(228, 48, 28, 255), outline=(170, 30, 15, 255), width=5)
    draw_eyelet(d, cx, ty0 + EYELET_REL_Y, 26, 13)

    # Gold header bars
    d.rectangle([tx0 + 16, ty0 + 108, tx1 - 16, ty0 + 144], fill=(255, 205, 55, 255))
    d.rectangle([tx0 + 16, ty1 - 135, tx1 - 16, ty1 - 98], fill=(255, 205, 55, 255))

    # Crown pictogram above VIP
    crown_y = ty0 + 230
    d.polygon([
        (cx - 72, crown_y + 45), (cx - 88, crown_y - 25), (cx - 35, crown_y + 15),
        (cx, crown_y - 45), (cx + 35, crown_y + 15), (cx + 88, crown_y - 25),
        (cx + 72, crown_y + 45),
    ], fill=(255, 220, 75, 255), outline=(255, 245, 180, 255))
    for jx in (-88, -35, 0, 35, 88):
        jy = crown_y - 25 if abs(jx) == 88 else (crown_y - 45 if jx == 0 else crown_y + 15)
        d.ellipse([cx + jx - 8, jy - 8, cx + jx + 8, jy + 8], fill=(255, 255, 255, 255))

    # Giant VIP text
    bbox = font_huge.getbbox("VIP")
    tw = bbox[2] - bbox[0]
    d.text((cx - tw // 2 + 5, ty0 + 340), "VIP", fill=(140, 20, 10, 255), font=font_huge)
    d.text((cx - tw // 2, ty0 + 335), "VIP", fill=(255, 255, 255, 255), font=font_huge)

    # Priority chevron arrows: >>>
    chev_y = ty0 + 530
    for i in (-1, 0, 1):
        chx = cx + i * 52
        d.polygon([
            (chx - 18, chev_y - 25), (chx + 12, chev_y), (chx - 18, chev_y + 25),
            (chx - 6, chev_y + 25), (chx + 24, chev_y), (chx - 6, chev_y - 25),
        ], fill=(255, 220, 75, 255))

    # Barcode section
    d.rounded_rectangle([tx0 + 26, ty0 + 615, tx1 - 26, ty1 - 155], radius=12, fill=(250, 245, 240, 255))
    draw_barcode(d, tx0 + 40, ty0 + 635, (tx1 - tx0) - 80, 130, color=(30, 30, 30, 255), code_str="VIP 099 441")


# -------------------------------------------------------------
# 2: Heavy Tag (Aviation Yellow, Hazard Chevrons, Kettlebell '> 23')
# -------------------------------------------------------------
def render_tag_2(d: ImageDraw.ImageDraw, dst_img: Image.Image, ox: int, oy: int):
    tx0, ty0 = ox + PAD_X, oy + PAD_Y
    tx1, ty1 = ox + CW - PAD_X, oy + CH - PAD_Y
    cx = ox + CW // 2

    d.rounded_rectangle([tx0, ty0, tx1, ty1], radius=24, fill=(255, 215, 10, 255), outline=(200, 160, 0, 255), width=5)
    draw_eyelet(d, cx, ty0 + EYELET_REL_Y, 26, 13)

    # Clipped diagonal hazard chevrons
    chev_h = 46
    draw_hazard_band(dst_img, tx0 + 12, ty0 + 108, tx1 - 12, ty0 + 108 + chev_h)
    draw_hazard_band(dst_img, tx0 + 12, ty1 - 148, tx1 - 12, ty1 - 148 + chev_h)

    # Kettlebell / weight pictogram
    kw, kh = 190, 175
    kx, ky = cx - kw // 2, ty0 + 268
    d.arc([cx - 58, ky - 62, cx + 58, ky + 22], 180, 360, fill=(20, 20, 20, 255), width=28)
    d.rounded_rectangle([kx, ky, kx + kw, ky + kh], radius=36, fill=(20, 20, 20, 255))
    bbox = font_large.getbbox("> 23")
    tw = bbox[2] - bbox[0]
    d.text((cx - tw // 2, ky + 34), "> 23", fill=(255, 215, 10, 255), font=font_large)

    # Warning triangle
    tri_y = ty0 + 505
    d.polygon([(cx, tri_y), (cx - 58, tri_y + 92), (cx + 58, tri_y + 92)], fill=(20, 20, 20, 255))
    d.polygon([(cx, tri_y + 16), (cx - 42, tri_y + 84), (cx + 42, tri_y + 84)], fill=(255, 215, 10, 255))
    d.line([(cx, tri_y + 36), (cx, tri_y + 62)], fill=(20, 20, 20, 255), width=8)
    d.ellipse([cx - 4, tri_y + 68, cx + 4, tri_y + 76], fill=(20, 20, 20, 255))

    # Barcode
    draw_barcode(d, tx0 + 36, ty0 + 660, (tx1 - tx0) - 72, 130, color=(20, 20, 20, 255), code_str="23.8 KG")


# -------------------------------------------------------------
# 3: Fragile Tag (White, Red Border, Wine Glass / Crack Pictogram)
# -------------------------------------------------------------
def render_tag_3(d: ImageDraw.ImageDraw, ox: int, oy: int):
    tx0, ty0 = ox + PAD_X, oy + PAD_Y
    tx1, ty1 = ox + CW - PAD_X, oy + CH - PAD_Y
    cx = ox + CW // 2

    d.rounded_rectangle([tx0, ty0, tx1, ty1], radius=24, fill=(255, 255, 255, 255), outline=(210, 30, 40, 255), width=10)
    draw_eyelet(d, cx, ty0 + EYELET_REL_Y, 26, 13)

    # Two upward orientation arrows
    for sx in (-125, 125):
        ax = cx + sx
        ay = ty0 + 275
        d.line([(ax, ay + 125), (ax, ay)], fill=(210, 30, 40, 255), width=16)
        d.polygon([(ax, ay - 22), (ax - 30, ay + 20), (ax + 30, ay + 20)], fill=(210, 30, 40, 255))

    # Wine glass / broken glass pictogram
    gy = ty0 + 235
    d.pieslice([cx - 75, gy, cx + 75, gy + 150], 0, 180, fill=(210, 30, 40, 255))
    d.rectangle([cx - 9, gy + 140, cx + 9, gy + 245], fill=(210, 30, 40, 255))
    d.ellipse([cx - 65, gy + 235, cx + 65, gy + 261], fill=(210, 30, 40, 255))

    # Crack line through glass
    d.line([
        (cx - 20, gy - 10), (cx + 5, gy + 45), (cx - 15, gy + 85),
        (cx + 20, gy + 130), (cx - 5, gy + 175),
    ], fill=(255, 255, 255, 255), width=8)

    d.line([(tx0 + 28, ty0 + 565), (tx1 - 28, ty0 + 565)], fill=(210, 30, 40, 255), width=4)
    draw_barcode(d, tx0 + 36, ty0 + 635, (tx1 - tx0) - 72, 185, color=(210, 30, 40, 255), code_str="FRG 918 004")


# -------------------------------------------------------------
# 4: Personal Passenger ID Tag (Leather Holder, Stitching, ID Window)
# -------------------------------------------------------------
def render_tag_4(d: ImageDraw.ImageDraw, ox: int, oy: int):
    tx0, ty0 = ox + PAD_X, oy + PAD_Y
    tx1, ty1 = ox + CW - PAD_X, oy + CH - PAD_Y
    cx = ox + CW // 2

    # Dark brown leather tag body with rounded corners (no floating 2D top spike!)
    d.rounded_rectangle([tx0, ty0, tx1, ty1], radius=28, fill=(52, 38, 28, 255), outline=(32, 22, 16, 255), width=6)

    # Reinforced brass grommet at top center so the 3D loop hooks cleanly through it
    draw_eyelet(d, cx, ty0 + EYELET_REL_Y, 28, 14)

    # Contrast saddle stitching
    pad = 18
    for step in range(tx0 + pad, tx1 - pad, 18):
        d.line([(step, ty0 + pad), (step + 9, ty0 + pad)], fill=(225, 210, 175, 255), width=3)
        d.line([(step, ty1 - pad), (step + 9, ty1 - pad)], fill=(225, 210, 175, 255), width=3)
    for step in range(ty0 + pad, ty1 - pad, 18):
        d.line([(tx0 + pad, step), (tx0 + pad, step + 9)], fill=(225, 210, 175, 255), width=3)
        d.line([(tx1 - pad, step), (tx1 - pad, step + 9)], fill=(225, 210, 175, 255), width=3)

    # Clear plastic ID window
    wx0, wy0 = tx0 + 36, ty0 + 125
    wx1, wy1 = tx1 - 36, ty1 - 56
    d.rounded_rectangle([wx0, wy0, wx1, wy1], radius=16, fill=(245, 242, 235, 255), outline=(160, 140, 115, 255), width=4)

    # Avatar silhouette inside window
    py = wy0 + 95
    d.ellipse([cx - 34, py - 34, cx + 34, py + 34], fill=(60, 70, 85, 255))
    d.pieslice([cx - 68, py + 22, cx + 68, py + 148], 180, 360, fill=(60, 70, 85, 255))

    # Text placeholder bars
    line_y = wy0 + 245
    for w_frac in (0.75, 0.55, 0.85, 0.65, 0.40):
        lw = int((wx1 - wx0 - 60) * w_frac)
        d.rounded_rectangle([wx0 + 30, line_y, wx0 + 30 + lw, line_y + 18], radius=9, fill=(80, 90, 105, 255))
        line_y += 52


# -------------------------------------------------------------
# 5: Torn Off Stub (Ripped Ragged Paper, Alpha Bottom, 3D Loop Only)
# -------------------------------------------------------------
def render_tag_5(d: ImageDraw.ImageDraw, ox: int, oy: int):
    tx0, ty0 = ox + PAD_X, oy + PAD_Y
    tx1 = ox + CW - PAD_X
    cx = ox + CW // 2

    tear_pts = [
        (tx0, ty0 + 18),
        (tx0 + 22, ty0 + 4),
        (tx1 - 22, ty0 + 4),
        (tx1, ty0 + 18),
        (tx1, ty0 + 210),
        (tx1 - 26, ty0 + 185),
        (tx1 - 54, ty0 + 230),
        (tx1 - 92, ty0 + 178),
        (tx1 - 130, ty0 + 245),
        (tx1 - 176, ty0 + 184),
        (tx1 - 224, ty0 + 235),
        (tx1 - 275, ty0 + 172),
        (tx1 - 330, ty0 + 222),
        (tx0 + 42, ty0 + 188),
        (tx0, ty0 + 215),
    ]
    d.polygon(tear_pts, fill=(242, 240, 232, 255), outline=(190, 185, 175, 255))
    draw_eyelet(d, cx, ty0 + EYELET_REL_Y, 26, 13)

    # Frayed paper fibers along the tear
    for i in range(len(tear_pts) - 6, len(tear_pts) - 1):
        p1 = tear_pts[i]
        p2 = tear_pts[i + 1]
        mx = (p1[0] + p2[0]) // 2
        my = (p1[1] + p2[1]) // 2
        d.line([(mx, my), (mx + 4, my + 16)], fill=(255, 255, 255, 210), width=3)
        d.line([(mx - 6, my - 2), (mx - 2, my + 12)], fill=(220, 215, 205, 210), width=2)

    # Remnant barcode snippet on the stub
    draw_barcode(d, tx0 + 36, ty0 + 115, (tx1 - tx0) - 72, 48, color=(35, 35, 40, 255))


# Render all 6 variations
render_tag_0(draw, 0 * CW, 0 * CH)
render_tag_1(draw, 1 * CW, 0 * CH)
render_tag_2(draw, img, 2 * CW, 0 * CH)
render_tag_3(draw, 3 * CW, 0 * CH)
render_tag_4(draw, 0 * CW, 1 * CH)
render_tag_5(draw, 1 * CW, 1 * CH)

# Downsample 2x with high quality Lanczos filter
final_img = img.resize((1024, 1024), Image.Resampling.LANCZOS)
out_path = Path("assets/textures/baggage/tag_atlas.png")
out_path.parent.mkdir(parents=True, exist_ok=True)
final_img.save(out_path, "PNG")
print(f"Baggage Tag Atlas successfully saved to: {out_path} ({final_img.size[0]}x{final_img.size[1]})")
