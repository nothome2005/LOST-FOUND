import math
from PIL import Image, ImageDraw, ImageFont

# 4 columns x 2 rows, each tile 256x256 -> 1024x512 atlas
TILE_SIZE = 256
COLS = 4
ROWS = 2
WIDTH = COLS * TILE_SIZE
HEIGHT = ROWS * TILE_SIZE

atlas = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))

def get_tile_origin(idx):
    col = idx % COLS
    row = idx // COLS
    return col * TILE_SIZE, row * TILE_SIZE

# Helper to draw circular sticker backing
def draw_backing(draw, ox, oy, r, color, border_color=(240, 240, 240, 255), border_w=4):
    cx, cy = ox + TILE_SIZE // 2, oy + TILE_SIZE // 2
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color, outline=border_color, width=border_w)
    return cx, cy

# Helper to draw rounded rect backing
def draw_rect_backing(draw, ox, oy, w, h, color, border_color=(240, 240, 240, 255), border_w=4):
    cx, cy = ox + TILE_SIZE // 2, oy + TILE_SIZE // 2
    x0, y0 = cx - w // 2, cy - h // 2
    x1, y1 = cx + w // 2, cy + h // 2
    draw.rounded_rectangle([x0, y0, x1, y1], radius=16, fill=color, outline=border_color, width=border_w)
    return cx, cy

# ----------------------------------------------------
# 0: Saturn Planet
# ----------------------------------------------------
ox, oy = get_tile_origin(0)
draw = ImageDraw.Draw(atlas)
cx, cy = draw_backing(draw, ox, oy, 100, (44, 65, 79, 255)) # Dark navy
# Planet body
pr = 45
draw.ellipse([cx - pr, cy - pr, cx + pr, cy + pr], fill=(241, 205, 120, 255))
# Ring (tilted ellipse outline)
for dr in range(-5, 6):
    draw.ellipse([cx - 85, cy - 25 + dr, cx + 85, cy + 25 + dr], outline=(241, 205, 120, 255), width=2)
# Half planet overlay for 3D ring wrap
draw.pieslice([cx - pr, cy - pr, cx + pr, cy + pr], start=0, end=180, fill=(241, 205, 120, 255))

# ----------------------------------------------------
# 1: Retro Space Rocket
# ----------------------------------------------------
ox, oy = get_tile_origin(1)
draw = ImageDraw.Draw(atlas)
cx, cy = draw_backing(draw, ox, oy, 100, (30, 40, 60, 255)) # Deep space
# Rocket fuselage (pointed ellipse / polygon)
rocket_pts = [
    (cx, cy - 65),       # nose
    (cx + 24, cy + 10),  # right side
    (cx + 18, cy + 45),  # right base
    (cx - 18, cy + 45),  # left base
    (cx - 24, cy + 10),  # left side
]
draw.polygon(rocket_pts, fill=(240, 240, 245, 255))
# Fins
draw.polygon([(cx - 18, cy + 25), (cx - 40, cy + 50), (cx - 18, cy + 45)], fill=(215, 60, 50, 255))
draw.polygon([(cx + 18, cy + 25), (cx + 40, cy + 50), (cx + 18, cy + 45)], fill=(215, 60, 50, 255))
# Porthole
draw.ellipse([cx - 10, cy - 20, cx + 10, cy], fill=(60, 160, 220, 255), outline=(215, 60, 50, 255), width=3)
# Exhaust flame
draw.polygon([(cx - 12, cy + 45), (cx, cy + 70), (cx + 12, cy + 45)], fill=(245, 160, 40, 255))

# ----------------------------------------------------
# 2: Flying Saucer / UFO
# ----------------------------------------------------
ox, oy = get_tile_origin(2)
draw = ImageDraw.Draw(atlas)
cx, cy = draw_backing(draw, ox, oy, 100, (25, 30, 45, 255))
# Light beam
draw.polygon([(cx - 15, cy + 5), (cx - 50, cy + 80), (cx + 50, cy + 80), (cx + 15, cy + 5)], fill=(255, 255, 180, 80))
# Saucer dome
draw.ellipse([cx - 25, cy - 35, cx + 25, cy + 5], fill=(120, 220, 240, 255))
# Saucer hull
draw.ellipse([cx - 65, cy - 10, cx + 65, cy + 18], fill=(190, 200, 210, 255), outline=(130, 140, 150, 255), width=2)
# Lights on rim
for lx in [-40, -20, 0, 20, 40]:
    draw.ellipse([cx + lx - 4, cy + 1, cx + lx + 4, cy + 9], fill=(240, 220, 50, 255))

# ----------------------------------------------------
# 3: Orbiting Satellite
# ----------------------------------------------------
ox, oy = get_tile_origin(3)
draw = ImageDraw.Draw(atlas)
cx, cy = draw_backing(draw, ox, oy, 100, (35, 45, 60, 255))
# Satellite body (cube)
draw.rectangle([cx - 18, cy - 18, cx + 18, cy + 18], fill=(220, 225, 230, 255), outline=(160, 170, 180, 255), width=2)
# Solar panels
draw.rectangle([cx - 70, cy - 12, cx - 22, cy + 12], fill=(40, 100, 200, 255), outline=(200, 200, 210, 255), width=2)
draw.rectangle([cx + 22, cy - 12, cx + 70, cy + 12], fill=(40, 100, 200, 255), outline=(200, 200, 210, 255), width=2)
# Grid lines on panels
draw.line([(cx - 46, cy - 12), (cx - 46, cy + 12)], fill=(200, 200, 210, 255), width=1)
draw.line([(cx + 46, cy - 12), (cx + 46, cy + 12)], fill=(200, 200, 210, 255), width=1)
# Antenna dish
draw.arc([cx - 20, cy - 45, cx + 20, cy - 15], start=200, end=340, fill=(240, 180, 50, 255), width=3)
draw.line([(cx, cy - 18), (cx, cy - 30)], fill=(200, 200, 210, 255), width=2)

# ----------------------------------------------------
# 4: Yellow Duck
# ----------------------------------------------------
ox, oy = get_tile_origin(4)
draw = ImageDraw.Draw(atlas)
cx, cy = draw_backing(draw, ox, oy, 100, (243, 231, 208, 255)) # Cream backing
# Body
draw.ellipse([cx - 50, cy - 15, cx + 30, cy + 45], fill=(243, 198, 79, 255))
# Head
draw.ellipse([cx - 5, cy - 50, cx + 45, cy], fill=(243, 198, 79, 255))
# Bill / Beak
draw.polygon([(cx + 35, cy - 30), (cx + 65, cy - 22), (cx + 35, cy - 14)], fill=(228, 131, 72, 255))
# Eye
draw.ellipse([cx + 20, cy - 38, cx + 28, cy - 30], fill=(41, 51, 65, 255))
draw.ellipse([cx + 22, cy - 36, cx + 25, cy - 33], fill=(255, 255, 255, 255))
# Wing curve
draw.arc([cx - 35, cy, cx + 5, cy + 30], start=30, end=170, fill=(215, 170, 55, 255), width=3)

# ----------------------------------------------------
# 5: Fragile Wine Glass Stamp
# ----------------------------------------------------
ox, oy = get_tile_origin(5)
draw = ImageDraw.Draw(atlas)
cx, cy = draw_rect_backing(draw, ox, oy, 190, 190, (200, 45, 45, 255)) # Red stamp
# Wine glass icon (white)
# Bowl
draw.chord([cx - 30, cy - 55, cx + 30, cy + 5], start=0, end=180, fill=(255, 255, 255, 255))
# Stem
draw.rectangle([cx - 4, cy + 5, cx + 4, cy + 42], fill=(255, 255, 255, 255))
# Base
draw.ellipse([cx - 28, cy + 38, cx + 28, cy + 48], fill=(255, 255, 255, 255))
# Crack in glass
draw.line([(cx - 5, cy - 50), (cx + 5, cy - 35), (cx - 2, cy - 20), (cx + 8, cy - 5)], fill=(200, 45, 45, 255), width=3)
# "FRAGILE" text banner dots
for bx in range(-45, 50, 15):
    draw.ellipse([cx + bx - 2, cy + 62, cx + bx + 2, cy + 66], fill=(255, 255, 255, 255))

# ----------------------------------------------------
# 6: Airport Luggage Tag "KBP" (Boryspil / Kyiv)
# ----------------------------------------------------
ox, oy = get_tile_origin(6)
draw = ImageDraw.Draw(atlas)
cx, cy = draw_rect_backing(draw, ox, oy, 180, 190, (245, 245, 240, 255), border_color=(200, 200, 190, 255))
# Barcode stripes
bar_y = cy + 25
for bx in [-60, -50, -42, -32, -26, -15, -6, 2, 12, 18, 28, 36, 48, 58]:
    w = 4 if abs(bx) % 3 == 0 else 2
    draw.rectangle([cx + bx, bar_y, cx + bx + w, bar_y + 35], fill=(30, 30, 30, 255))
# Hole for tag string
draw.ellipse([cx - 10, cy - 75, cx + 10, cy - 55], fill=(160, 160, 160, 255), outline=(100, 100, 100, 255), width=2)
# Text "K B P" in simple thick lines
# K
draw.line([(cx - 45, cy - 35), (cx - 45, cy + 5)], fill=(20, 20, 20, 255), width=6)
draw.line([(cx - 25, cy - 35), (cx - 45, cy - 15)], fill=(20, 20, 20, 255), width=6)
draw.line([(cx - 45, cy - 15), (cx - 25, cy + 5)], fill=(20, 20, 20, 255), width=6)
# B
draw.line([(cx - 12, cy - 35), (cx - 12, cy + 5)], fill=(20, 20, 20, 255), width=6)
draw.arc([(cx - 20, cy - 35), (cx + 8, cy - 15)], start=270, end=90, fill=(20, 20, 20, 255), width=6)
draw.arc([(cx - 20, cy - 15), (cx + 8, cy + 5)], start=270, end=90, fill=(20, 20, 20, 255), width=6)
# P
draw.line([(cx + 20, cy - 35), (cx + 20, cy + 5)], fill=(20, 20, 20, 255), width=6)
draw.arc([(cx + 12, cy - 35), (cx + 40, cy - 15)], start=270, end=90, fill=(20, 20, 20, 255), width=6)

# ----------------------------------------------------
# 7: Hazard / Caution Triangle
# ----------------------------------------------------
ox, oy = get_tile_origin(7)
draw = ImageDraw.Draw(atlas)
cx, cy = draw_backing(draw, ox, oy, 100, (235, 175, 30, 255)) # Industrial yellow
# Inner black triangle
draw.polygon([(cx, cy - 55), (cx + 55, cy + 40), (cx - 55, cy + 40)], outline=(30, 30, 30, 255), fill=(235, 175, 30, 255), width=8)
# Exclamation mark
draw.line([(cx, cy - 30), (cx, cy + 12)], fill=(30, 30, 30, 255), width=10)
draw.ellipse([cx - 5, cy + 22, cx + 5, cy + 32], fill=(30, 30, 30, 255))

atlas.save("assets/textures/baggage/sticker_atlas.png")
print("Saved assets/textures/baggage/sticker_atlas.png (1024x512)")
