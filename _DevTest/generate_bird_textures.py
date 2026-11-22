"""Generate anti-aliased bird shadow textures for Decal projection."""

import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

def create_bird_texture(frame_type: str, out_path: Path, size: int = 512):
    # Render at 4x resolution for super-sampled anti-aliasing
    scale = 4
    w = size * scale
    h = size * scale
    cx = w / 2.0
    cy = h / 2.0
    
    # 1.0 unit = radius in pixels (keep margin)
    u = (w * 0.42)
    
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    
    def pt(x: float, y: float):
        # x: right (+), y: forward (+)
        # In image coords: x -> cx + x*u, y -> cy - y*u (up is -y)
        return (cx + x * u, cy - y * u)
    
    # Body points (symmetric)
    body_pts = [
        pt(0.0, 0.85),       # Beak tip
        pt(0.04, 0.75),      # Beak base
        pt(0.08, 0.60),      # Head
        pt(0.12, 0.40),      # Neck
        pt(0.14, 0.15),      # Chest
        pt(0.12, -0.15),     # Waist
        pt(0.08, -0.40),     # Pelvis
        pt(0.16, -0.75),     # Tail right tip
        pt(0.09, -0.78),     # Tail middle-right
        pt(0.0, -0.72),      # Tail center notch
        pt(-0.09, -0.78),    # Tail middle-left
        pt(-0.16, -0.75),    # Tail left tip
        pt(-0.08, -0.40),    # Pelvis
        pt(-0.12, -0.15),    # Waist
        pt(-0.14, 0.15),     # Chest
        pt(-0.12, 0.40),     # Neck
        pt(-0.08, 0.60),     # Head
        pt(-0.04, 0.75),     # Beak base
    ]
    draw.polygon(body_pts, fill=(10, 12, 16, 255))
    
    # Wings depending on flap pose
    if frame_type == "glide":
        # Broad outstretched wings, slight backward sweep at tips
        right_wing = [
            pt(0.12, 0.32),     # Shoulder front
            pt(0.35, 0.38),     # Elbow leading edge
            pt(0.65, 0.35),     # Forearm
            pt(1.05, 0.22),     # Wrist
            pt(1.30, 0.08),     # Primary tip 1
            pt(1.22, 0.00),     # Primary notch 1
            pt(1.20, -0.06),    # Primary tip 2
            pt(1.10, -0.09),    # Primary notch 2
            pt(0.95, -0.12),    # Outer trailing edge
            pt(0.60, -0.16),    # Mid trailing edge
            pt(0.30, -0.15),    # Inner trailing edge
            pt(0.10, -0.10),    # Wing root rear
        ]
        left_wing = [
            pt(-0.12, 0.32),
            pt(-0.35, 0.38),
            pt(-0.65, 0.35),
            pt(-1.05, 0.22),
            pt(-1.30, 0.08),
            pt(-1.22, 0.00),
            pt(-1.20, -0.06),
            pt(-1.10, -0.09),
            pt(-0.95, -0.12),
            pt(-0.60, -0.16),
            pt(-0.30, -0.15),
            pt(-0.10, -0.10),
        ]
    elif frame_type == "up":
        # Upstroke: wings angled up in 3D -> projected silhouette has shorter span and steeper sweep
        right_wing = [
            pt(0.12, 0.30),
            pt(0.32, 0.33),
            pt(0.55, 0.28),
            pt(0.85, 0.12),
            pt(1.02, -0.04),
            pt(0.96, -0.10),
            pt(0.92, -0.15),
            pt(0.82, -0.17),
            pt(0.70, -0.19),
            pt(0.45, -0.19),
            pt(0.25, -0.16),
            pt(0.10, -0.10),
        ]
        left_wing = [
            pt(-0.12, 0.30),
            pt(-0.32, 0.33),
            pt(-0.55, 0.28),
            pt(-0.85, 0.12),
            pt(-1.02, -0.04),
            pt(-0.96, -0.10),
            pt(-0.92, -0.15),
            pt(-0.82, -0.17),
            pt(-0.70, -0.19),
            pt(-0.45, -0.19),
            pt(-0.25, -0.16),
            pt(-0.10, -0.10),
        ]
    elif frame_type == "down":
        # Downstroke: wings pressed down and curved forward
        right_wing = [
            pt(0.12, 0.32),
            pt(0.38, 0.44),
            pt(0.70, 0.44),
            pt(1.08, 0.32),
            pt(1.24, 0.20),
            pt(1.17, 0.12),
            pt(1.12, 0.05),
            pt(1.00, 0.01),
            pt(0.80, -0.06),
            pt(0.50, -0.10),
            pt(0.25, -0.11),
            pt(0.10, -0.08),
        ]
        left_wing = [
            pt(-0.12, 0.32),
            pt(-0.38, 0.44),
            pt(-0.70, 0.44),
            pt(-1.08, 0.32),
            pt(-1.24, 0.20),
            pt(-1.17, 0.12),
            pt(-1.12, 0.05),
            pt(-1.00, 0.01),
            pt(-0.80, -0.06),
            pt(-0.50, -0.10),
            pt(-0.25, -0.11),
            pt(-0.10, -0.08),
        ]
    else:
        raise ValueError(f"Unknown frame_type: {frame_type}")
        
    draw.polygon(right_wing, fill=(10, 12, 16, 255))
    draw.polygon(left_wing, fill=(10, 12, 16, 255))
    
    # Slight blur on 4x image to simulate realistic shadow penumbra (not razor sharp, natural sunlight softness)
    img = img.filter(ImageFilter.GaussianBlur(radius=scale * 1.2))
    
    # Resample down to target size
    img = img.resize((size, size), Image.Resampling.LANCZOS)
    
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(str(out_path), "PNG")
    print(f"Generated {out_path} ({size}x{size})")

if __name__ == "__main__":
    out_dir = Path("assets/textures/world/bird")
    create_bird_texture("glide", out_dir / "bird_shadow_glide.png", 256)
    create_bird_texture("up", out_dir / "bird_shadow_up.png", 256)
    create_bird_texture("down", out_dir / "bird_shadow_down.png", 256)
