"""Generate crisp industrial stencil decals and analog gauge dial textures for the Ground Power Unit."""

import math
import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
TEXTURES_DIR = HERE.parent
RESOURCES_DIR = HERE.parents[3] / "resources" / "materials" / "world"


def _load_font(size: int) -> ImageFont.FreeTypeFont:
    for path in (
        r"C:\Windows\Fonts\segoeuib.ttf",
        r"C:\Windows\Fonts\arialbd.ttf",
        r"C:\Windows\Fonts\ARIALNB.TTF",
    ):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def _save_decal_tres(name: str, res_name: str, *, alpha_scissor: bool = True, roughness: float = 0.55,
                     metallic: float = 0.05, clearcoat: bool = False) -> None:
    tres_path = RESOURCES_DIR / f"{name}.tres"
    lines = [
        '[gd_resource type="StandardMaterial3D" format=3]',
        "",
        f'[ext_resource type="Texture2D" path="res://assets/textures/world/{name}.png" id="1_albedo"]',
        "",
        "[resource]",
        f'resource_name = "{res_name}"',
    ]
    if alpha_scissor:
        lines.extend([
            "transparency = 2",
            "alpha_scissor_threshold = 0.5",
            "alpha_antialiasing_mode = 1",
        ])
    lines.extend([
        'albedo_texture = ExtResource("1_albedo")',
        f"metallic = {metallic}",
        f"roughness = {roughness}",
    ])
    if clearcoat:
        lines.extend([
            "clearcoat_enabled = true",
            "clearcoat = 1.0",
            "clearcoat_roughness = 0.05",
        ])
    tres_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def generate_hv_decal() -> None:
    """Yellow-and-black high voltage warning triangle stencil."""
    size = 512
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Outer rounded triangle
    pad = 36
    top = (size // 2, pad)
    bl = (pad, size - pad)
    br = (size - pad, size - pad)
    draw.polygon([top, br, bl], fill=(232, 180, 38, 255))
    # Thick black border
    pts = [top, br, bl, top]
    draw.line(pts, fill=(24, 24, 24, 255), width=28, joint="curve")

    # Inner lightning bolt
    bolt = [
        (274, 152),
        (216, 286),
        (264, 286),
        (232, 412),
        (318, 252),
        (268, 252),
    ]
    draw.polygon(bolt, fill=(24, 24, 24, 255))

    img.save(TEXTURES_DIR / "gpu_decal_hv.png")
    _save_decal_tres("gpu_decal_hv", "GPU High Voltage Decal", alpha_scissor=True, roughness=0.62)


def generate_lf_decal() -> None:
    """Red-orange stamped L&F logo rectangle."""
    w, h = 512, 256
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    color = (168, 66, 38, 235)
    draw.rounded_rectangle([24, 24, w - 24, h - 24], radius=14, outline=color, width=18)
    font = _load_font(124)
    text = "L&F"
    bbox = draw.textbbox((0, 0), text, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    tx = (w - tw) // 2 - bbox[0]
    ty = (h - th) // 2 - bbox[1]
    draw.text((tx, ty), text, fill=color, font=font)

    img.save(TEXTURES_DIR / "gpu_decal_lf.png")
    _save_decal_tres("gpu_decal_lf", "GPU L&F Stamp Decal", alpha_scissor=True, roughness=0.68)


def generate_id_decal() -> None:
    """Dark charcoal stenciled 'GPU-04' unit identifier."""
    w, h = 768, 256
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    color = (34, 34, 32, 242)
    font = _load_font(168)
    text = "GPU-04"
    bbox = draw.textbbox((0, 0), text, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    tx = (w - tw) // 2 - bbox[0]
    ty = (h - th) // 2 - bbox[1]
    draw.text((tx, ty), text, fill=color, font=font)

    img.save(TEXTURES_DIR / "gpu_decal_id.png")
    _save_decal_tres("gpu_decal_id", "GPU-04 Stencil Decal", alpha_scissor=True, roughness=0.65)


def generate_gauge_dial() -> None:
    """Circular analog voltmeter dial face (0..32V DC)."""
    size = 512
    img = Image.new("RGBA", (size, size), (235, 232, 222, 255))
    draw = ImageDraw.Draw(img)

    cx = cy = size // 2
    # Subtle inner dial shading ring
    draw.ellipse([18, 18, size - 18, size - 18], fill=(242, 238, 226, 255), outline=(55, 58, 60, 255), width=10)

    # Colored voltage arc (24-30V green, >30V red)
    draw.arc([72, 72, size - 72, size - 72], start=210, end=300, fill=(45, 130, 68, 255), width=16)
    draw.arc([72, 72, size - 72, size - 72], start=300, end=330, fill=(196, 44, 34, 255), width=16)

    # Tick marks from -135 deg to +135 deg (around top)
    for i in range(17):
        ang_deg = -135 + i * (270.0 / 16.0)
        rad = math.radians(ang_deg - 90.0)
        is_major = (i % 4 == 0)
        r_out = 196
        r_in = 160 if is_major else 176
        w_tick = 7 if is_major else 4
        x0, y0 = cx + r_in * math.cos(rad), cy + r_in * math.sin(rad)
        x1, y1 = cx + r_out * math.cos(rad), cy + r_out * math.sin(rad)
        draw.line([(x0, y0), (x1, y1)], fill=(26, 28, 28, 255), width=w_tick)

    font_small = _load_font(44)
    label = "28V DC"
    bbox = draw.textbbox((0, 0), label, font=font_small)
    draw.text((cx - (bbox[2] - bbox[0]) // 2 - bbox[0], cy + 68), label, fill=(40, 42, 42, 255), font=font_small)

    # Needle resting near 0 (left side, since GPU is parked & unhooked)
    n_rad = math.radians(-122.0 - 90.0)
    nx, ny = cx + 165 * math.cos(n_rad), cy + 165 * math.sin(n_rad)
    draw.line([(cx, cy), (nx, ny)], fill=(195, 38, 28, 255), width=10)
    draw.ellipse([cx - 22, cy - 22, cx + 22, cy + 22], fill=(35, 37, 38, 255))

    img.save(TEXTURES_DIR / "gpu_gauge_dial.png")
    _save_decal_tres("gpu_gauge_dial", "GPU Voltmeter Dial", alpha_scissor=False, roughness=0.08,
                     metallic=0.05, clearcoat=True)


if __name__ == "__main__":
    generate_hv_decal()
    generate_lf_decal()
    generate_id_decal()
    generate_gauge_dial()
    print("Generated GPU decal and gauge textures.")
