#!/usr/bin/env python3
"""
LOST&FOUND — 1080p Gameplay Trailer Builder
Generates QA contact sheet, on-brand dossier/stamp RGBA overlays,
per-clip 1080p intermediates, beat-synced audio mix, and final H.264 master.
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
TRAILER_DIR = ROOT / "_DevTest" / "trailer"
FRAMES_DIR = TRAILER_DIR / "frames"
OVERLAYS_DIR = TRAILER_DIR / "overlays"
CLIPS_DIR = TRAILER_DIR / "clips"
AUDIO_DIR = ROOT / "assets" / "audio"
FONT_DISPLAY = ROOT / "assets" / "fonts" / "death_subway.ttf"
LOGO_PNG = ROOT / "lost_and_found_lf.png"
FINAL_MP4 = TRAILER_DIR / "lost_and_found_trailer_1080p.mp4"

FPS = 30
W, H = 1920, 1080

# Exact clip order, frame counts, overlay specs, and transition into the NEXT clip.
SHOTS = [
    {
        "name": "shot01_mriya",
        "frames": 135,
        "overlay": {
            "style": "dossier",
            "pos": "bottom_left",
            "title": "FLIGHT AN-225",
            "sub": "UNCLAIMED CARGO DELIVERY",
            "in": 1.1,
            "out": 4.0,
        },
        "xfade_next": ("fade", 0.06),
    },
    {
        "name": "shot02_hangar",
        "frames": 135,
        "overlay": {
            "style": "dossier",
            "pos": "bottom_left",
            "title": "TERMINAL 04",
            "sub": "YOUR SHIFT STARTS BY HAND",
            "in": 0.4,
            "out": 4.0,
        },
        "xfade_next": ("fade", 0.06),
    },
    {
        "name": "shot03_uv_lock",
        "frames": 165,
        "overlay": {
            "style": "dossier",
            "pos": "bottom_left",
            "title": "CRACK THE LOCKS",
            "sub": "UV INK  ·  COMBINATION DIALS  ·  CLUES",
            "in": 0.4,
            "out": 4.9,
        },
        "xfade_next": ("fade", 0.06),
    },
    {
        "name": "shot04_unzip_finds",
        "frames": 135,
        "overlay": {
            "style": "dossier",
            "pos": "bottom_left",
            "title": "UNZIP & DISCOVER",
            "sub": "EVERY SUITCASE HAS A STORY",
            "in": 0.4,
            "out": 4.0,
        },
        "xfade_next": ("fade", 0.06),
    },
    {
        "name": "shot05_contraband",
        "frames": 120,
        "overlay": {
            "style": "stamp",
            "pos": "bottom_left",
            "title": "CONFISCATE!",
            "sub": "PNEUMATIC TUBES  ·  SECURITY DIRECTIVES",
            "in": 0.35,
            "out": 3.55,
        },
        "xfade_next": ("fadeblack", 0.22),
    },
    {
        "name": "shot06_tech_tree",
        "frames": 105,
        "overlay": {
            "style": "dossier",
            "pos": "bottom_left",
            "title": "UPGRADE & CATALOG",
            "sub": "AUTOMATION TREE  ·  TOOLS  ·  BESTIARY",
            "in": 0.3,
            "out": 3.1,
        },
        "xfade_next": ("fadeblack", 0.22),
    },
    {
        "name": "shot07_turtle",
        "frames": 135,
        "overlay": {
            "style": "dossier",
            "pos": "bottom_left",
            "title": "DEPLOY ROBOTS",
            "sub": "AUTONOMOUS BAGGAGE TURTLE",
            "in": 0.4,
            "out": 4.0,
        },
        "xfade_next": ("fade", 0.06),
    },
    {
        "name": "shot08_factory",
        "frames": 195,
        "overlay": {
            "style": "dossier",
            "pos": "bottom_left",
            "title": "AUTOMATE THE LINE",
            "sub": "VACUUM  ·  X-RAY  ·  FLIPPER  ·  BENCH PRESS",
            "in": 0.45,
            "out": 5.9,
        },
        "xfade_next": ("fade", 0.06),
    },
    {
        "name": "shot09_archive_and_shelf",
        "frames": 150,
        "overlay": {
            "style": "dossier",
            "pos": "bottom_left",
            "title": "ARCHIVE & COLLECT",
            "sub": "DEEP SHAFT LIFT  ·  RARE FINDS & SECRETS",
            "in": 0.4,
            "out": 4.5,
        },
        "xfade_next": ("fadeblack", 0.24),
    },
    {
        "name": "shot10_vortex_outro",
        "frames": 180,
        "overlay": {
            "style": "outro",
            "title": "LOST & FOUND",
            "sub": "CRACK OPEN  ·  SORT OUT  ·  AUTOMATE",
            "pill": "BUILT WITH GODOT 4  ·  PC",
            "in": 0.35,
            "out": 5.95,
        },
        "xfade_next": None,
    },
]


def load_mono_font(size: int) -> ImageFont.FreeTypeFont:
    candidates = [
        Path("C:/Windows/Fonts/consolab.ttf"),
        Path("C:/Windows/Fonts/lucon.ttf"),
        Path("C:/Windows/Fonts/arialbd.ttf"),
        ROOT / "assets" / "fonts" / "chalk_board.ttf",
    ]
    for p in candidates:
        if p.exists():
            return ImageFont.truetype(str(p), size)
    return ImageFont.load_default()


def load_display_font(size: int) -> ImageFont.FreeTypeFont:
    if FONT_DISPLAY.exists():
        return ImageFont.truetype(str(FONT_DISPLAY), size)
    return load_mono_font(size)


def run_cmd(cmd: list[str], desc: str) -> None:
    print(f"[RUN] {desc}")
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        print(f"ERROR in {desc}:\n{res.stderr[-2000:]}")
        sys.exit(res.returncode)


def make_qa_sheet() -> None:
    cols = 3
    rows = len(SHOTS)
    tw, th = 640, 360
    sheet = Image.new("RGB", (cols * tw, rows * th), (18, 16, 14))
    draw = ImageDraw.Draw(sheet)
    font = load_mono_font(20)

    for r, shot in enumerate(SHOTS):
        clip_dir = FRAMES_DIR / shot["name"]
        jpgs = sorted(clip_dir.glob("frame_*.jpg"))
        if not jpgs:
            draw.rectangle([0, r * th, cols * tw, (r + 1) * th], fill=(60, 20, 20))
            draw.text((20, r * th + 20), f"MISSING: {shot['name']}", fill=(255, 180, 180), font=font)
            continue
        idxs = [
            min(len(jpgs) - 1, max(0, int(len(jpgs) * 0.12))),
            min(len(jpgs) - 1, int(len(jpgs) * 0.50)),
            min(len(jpgs) - 1, int(len(jpgs) * 0.88)),
        ]
        for c, idx in enumerate(idxs):
            im = Image.open(jpgs[idx]).resize((tw, th), Image.Resampling.LANCZOS)
            sheet.paste(im, (c * tw, r * th))
            label = f"{shot['name']} [{idx}/{len(jpgs)}]"
            draw.rectangle([c * tw + 8, r * th + 8, c * tw + 360, r * th + 38], fill=(20, 16, 12))
            draw.text((c * tw + 14, r * th + 12), label, fill=(245, 232, 200), font=font)

    out_path = TRAILER_DIR / "qa_contact_sheet.jpg"
    sheet.save(out_path, quality=90)
    print(f"SAVED QA CONTACT SHEET: {out_path}")


def draw_dossier_overlay(title: str, sub: str, out_path: Path) -> None:
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    f_title = load_display_font(60)
    f_sub = load_mono_font(23)

    tmp_draw = ImageDraw.Draw(canvas)
    tb = tmp_draw.textbbox((0, 0), title, font=f_title)
    sb = tmp_draw.textbbox((0, 0), sub, font=f_sub)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    sw, sh = sb[2] - sb[0], sb[3] - sb[1]

    pad_x, pad_y = 32, 20
    accent_w = 14
    box_w = max(tw, sw) + pad_x * 2 + accent_w + 12
    box_h = th + sh + pad_y * 2 + 16
    x0, y0 = 72, H - box_h - 68

    # Soft drop shadow
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    sdraw.rounded_rectangle(
        [x0 + 8, y0 + 10, x0 + box_w + 8, y0 + box_h + 10],
        radius=6,
        fill=(12, 8, 5, 165),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(10))
    canvas.alpha_composite(shadow)

    draw = ImageDraw.Draw(canvas)
    # Warm manila dossier plate
    draw.rounded_rectangle(
        [x0, y0, x0 + box_w, y0 + box_h],
        radius=6,
        fill=(239, 226, 198, 240),
        outline=(34, 25, 18, 255),
        width=4,
    )
    # Burnt-orange industrial accent bar
    draw.rectangle(
        [x0 + 4, y0 + 4, x0 + 4 + accent_w, y0 + box_h - 4],
        fill=(217, 78, 40, 255),
    )
    # Thin inner rule between title and sub
    tx = x0 + accent_w + pad_x
    ty = y0 + pad_y - tb[1]
    draw.text((tx, ty), title, font=f_title, fill=(30, 22, 16, 255))

    sy = y0 + pad_y + th + 14 - sb[1]
    draw.text((tx, sy), sub, font=f_sub, fill=(102, 68, 44, 255))

    canvas.save(out_path)


def draw_stamp_overlay(title: str, sub: str, out_path: Path) -> None:
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    f_title = load_display_font(68)
    f_sub = load_mono_font(23)

    stamp_w, stamp_h = 640, 175
    stamp = Image.new("RGBA", (stamp_w, stamp_h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(stamp)

    # Cream backing so crimson stamp pops cleanly over any 3D background
    sd.rounded_rectangle(
        [10, 10, stamp_w - 10, stamp_h - 10],
        radius=8,
        fill=(245, 232, 206, 236),
        outline=(198, 36, 28, 255),
        width=6,
    )
    sd.rounded_rectangle(
        [20, 20, stamp_w - 20, stamp_h - 20],
        radius=4,
        outline=(198, 36, 28, 210),
        width=2,
    )

    tb = sd.textbbox((0, 0), title, font=f_title)
    sb = sd.textbbox((0, 0), sub, font=f_sub)
    tx = (stamp_w - (tb[2] - tb[0])) // 2 - tb[0]
    ty = 30 - tb[1]
    sd.text((tx, ty), title, font=f_title, fill=(198, 36, 28, 255))

    sx = (stamp_w - (sb[2] - sb[0])) // 2 - sb[0]
    sy = 118 - sb[1]
    sd.text((sx, sy), sub, font=f_sub, fill=(52, 24, 18, 255))

    rotated = stamp.rotate(5.0, resample=Image.Resampling.BICUBIC, expand=True)

    # Shadow under rotated stamp
    sh_alpha = rotated.getchannel("A").point(lambda a: int(a * 0.55))
    sh_img = Image.new("RGBA", rotated.size, (12, 8, 5, 0))
    sh_img.putalpha(sh_alpha)
    sh_img = sh_img.filter(ImageFilter.GaussianBlur(9))

    px, py = 72, H - rotated.height - 64
    canvas.alpha_composite(sh_img, (px + 8, py + 10))
    canvas.alpha_composite(rotated, (px, py))
    canvas.save(out_path)


def draw_outro_overlay(title: str, sub: str, pill: str, out_path: Path) -> None:
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    # Subtle radial dark scrim behind center logo lockup
    scrim = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(scrim)
    sdraw.ellipse([W // 2 - 560, H // 2 - 360, W // 2 + 560, H // 2 + 360], fill=(18, 12, 8, 145))
    scrim = scrim.filter(ImageFilter.GaussianBlur(90))
    canvas.alpha_composite(scrim)

    # Game emblem
    if LOGO_PNG.exists():
        logo = Image.open(LOGO_PNG).convert("RGBA")
        logo.thumbnail((220, 220), Image.Resampling.LANCZOS)
        lx = (W - logo.width) // 2
        ly = 185
        # Drop shadow for emblem
        l_alpha = logo.getchannel("A").point(lambda a: int(a * 0.6))
        l_sh = Image.new("RGBA", logo.size, (10, 6, 4, 0))
        l_sh.putalpha(l_alpha)
        l_sh = l_sh.filter(ImageFilter.GaussianBlur(10))
        canvas.alpha_composite(l_sh, (lx + 6, ly + 8))
        canvas.alpha_composite(logo, (lx, ly))

    draw = ImageDraw.Draw(canvas)
    f_title = load_display_font(134)
    f_sub = load_mono_font(32)
    f_pill = load_mono_font(22)

    tb = draw.textbbox((0, 0), title, font=f_title)
    tx = (W - (tb[2] - tb[0])) // 2 - tb[0]
    ty = 435 - tb[1]

    # Drop shadow + crisp dark outline + warm cream fill
    draw.text((tx + 6, ty + 8), title, font=f_title, fill=(14, 9, 6, 200))
    draw.text(
        (tx, ty),
        title,
        font=f_title,
        fill=(255, 243, 218, 255),
        stroke_width=7,
        stroke_fill=(29, 20, 14, 255),
    )

    # Tagline banner
    sb = draw.textbbox((0, 0), sub, font=f_sub)
    sw, sh = sb[2] - sb[0], sb[3] - sb[1]
    bx0 = (W - (sw + 64)) // 2
    by0 = 605
    draw.rounded_rectangle(
        [bx0, by0, bx0 + sw + 64, by0 + sh + 30],
        radius=6,
        fill=(34, 25, 18, 238),
        outline=(217, 78, 40, 255),
        width=3,
    )
    draw.text((bx0 + 32 - sb[0], by0 + 15 - sb[1]), sub, font=f_sub, fill=(239, 226, 198, 255))

    # Bottom engine/platform pill
    pb = draw.textbbox((0, 0), pill, font=f_pill)
    pw, ph = pb[2] - pb[0], pb[3] - pb[1]
    px0 = (W - (pw + 44)) // 2
    py0 = 715
    draw.rounded_rectangle(
        [px0, py0, px0 + pw + 44, py0 + ph + 20],
        radius=16,
        fill=(239, 226, 198, 225),
        outline=(34, 25, 18, 255),
        width=2,
    )
    draw.text((px0 + 22 - pb[0], py0 + 10 - pb[1]), pill, font=f_pill, fill=(34, 25, 18, 255))

    canvas.save(out_path)


def generate_overlays() -> dict[str, Path]:
    OVERLAYS_DIR.mkdir(parents=True, exist_ok=True)
    paths: dict[str, Path] = {}
    for shot in SHOTS:
        ov = shot["overlay"]
        out_path = OVERLAYS_DIR / f"{shot['name']}.png"
        if ov["style"] == "dossier":
            draw_dossier_overlay(ov["title"], ov["sub"], out_path)
        elif ov["style"] == "stamp":
            draw_stamp_overlay(ov["title"], ov["sub"], out_path)
        elif ov["style"] == "outro":
            draw_outro_overlay(ov["title"], ov["sub"], ov["pill"], out_path)
        paths[shot["name"]] = out_path
    print(f"Generated {len(paths)} RGBA overlays.")
    return paths


def render_clip_intermediates(overlays: dict[str, Path]) -> list[tuple[Path, float]]:
    CLIPS_DIR.mkdir(parents=True, exist_ok=True)
    rendered: list[tuple[Path, float]] = []

    for shot in SHOTS:
        name = shot["name"]
        clip_dir = FRAMES_DIR / name
        jpgs = sorted(clip_dir.glob("frame_*.jpg"))
        if not jpgs:
            print(f"ERROR: No frames found in {clip_dir}")
            sys.exit(1)

        dur = len(jpgs) / FPS
        ov = shot["overlay"]
        ov_png = overlays[name]
        out_mp4 = CLIPS_DIR / f"{name}.mp4"

        fade_in_st = ov["in"]
        fade_out_st = max(fade_in_st + 0.3, ov["out"] - 0.18)

        base_v = f"[0:v]scale={W}:{H}:flags=lanczos,eq=contrast=1.03:saturation=1.06,vignette=PI/8,format=rgba[bg]"
        ov_v = (
            f"[1:v]format=rgba,"
            f"fade=t=in:st={fade_in_st:.3f}:d=0.18:alpha=1,"
            f"fade=t=out:st={fade_out_st:.3f}:d=0.18:alpha=1[ov]"
        )
        comp = "[bg][ov]overlay=0:0:shortest=1"
        if name == "shot10_vortex_outro":
            comp += f",fade=t=out:st={max(0.0, dur - 0.7):.3f}:d=0.7"
        comp += ",format=yuv420p[vout]"

        filter_complex = f"{base_v};{ov_v};{comp}"

        cmd = [
            "ffmpeg", "-y",
            "-framerate", str(FPS),
            "-i", str(clip_dir / "frame_%04d.jpg"),
            "-loop", "1", "-t", f"{dur:.4f}", "-framerate", str(FPS),
            "-i", str(ov_png),
            "-filter_complex", filter_complex,
            "-map", "[vout]",
            "-c:v", "libx264", "-preset", "fast", "-crf", "14",
            "-pix_fmt", "yuv420p",
            str(out_mp4),
        ]
        run_cmd(cmd, f"Render clip {name} ({len(jpgs)}f / {dur:.2f}s)")
        rendered.append((out_mp4, dur))

    return rendered


def stitch_video(rendered: list[tuple[Path, float]]) -> tuple[Path, list[float], float]:
    stitched_mp4 = TRAILER_DIR / "trailer_video_only.mp4"
    cmd = ["ffmpeg", "-y"]
    for p, _ in rendered:
        cmd += ["-i", str(p)]

    # Compute exact timeline start of each shot after xfade overlaps.
    starts: list[float] = [0.0]
    filters: list[str] = []
    cur_label = "[0:v]"
    cum_dur = rendered[0][1]

    for i in range(len(rendered) - 1):
        xf_type, xf_dur = SHOTS[i]["xfade_next"]
        offset = cum_dur - xf_dur
        next_start = offset
        starts.append(next_start)
        out_label = f"[v{i + 1}]"
        filters.append(
            f"{cur_label}[{i + 1}:v]xfade=transition={xf_type}:duration={xf_dur:.3f}:offset={offset:.3f}{out_label}"
        )
        cur_label = out_label
        cum_dur = offset + rendered[i + 1][1]

    total_dur = cum_dur
    filter_complex = ";".join(filters)

    cmd += [
        "-filter_complex", filter_complex,
        "-map", cur_label,
        "-c:v", "libx264", "-preset", "slow", "-crf", "17",
        "-pix_fmt", "yuv420p",
        str(stitched_mp4),
    ]
    run_cmd(cmd, f"Stitch {len(rendered)} clips -> {total_dur:.2f}s")
    return stitched_mp4, starts, total_dur


def build_audio_mix(starts: list[float], total_dur: float) -> Path:
    audio_wav = TRAILER_DIR / "trailer_audio_mix.wav"

    # Act 1-2 ends at shot06 end (starts[6] = start of shot07_turtle).
    act3_start = starts[6]

    # Map real in-game SFX to exact shot-relative offsets (shot_index, local_sec, rel_path, vol, trim_dur_or_None)
    sfx_events = [
        # Shot 01: Mriya Arrival & Ramp Drop
        (0, 0.00, "landing_thud.wav", 0.85, None),
        (0, 0.05, "aircraft_rumble.wav", 0.55, 4.4),
        (0, 0.70, "ramp_hydraulic.wav", 0.65, 3.6),
        # Shot 02: Hangar interior & pile
        (1, 0.15, "door_hinge_1.wav", 0.55, None),
        (1, 1.80, "bag_drop_1.wav", 0.65, None),
        # Shot 03: UV ink & combination dial clicks + unlock
        (2, 0.50, "latch_click_1.wav", 0.65, None),
        (2, 2.75, "lock_dial_1.wav", 0.80, None),
        (2, 2.95, "lock_dial_2.wav", 0.80, None),
        (2, 3.15, "lock_dial_3.wav", 0.80, None),
        (2, 3.50, "lock_dial_4.wav", 0.80, None),
        (2, 3.80, "lock_dial_1.wav", 0.80, None),
        (2, 4.10, "lock_dial_2.wav", 0.80, None),
        (2, 4.55, "lock_unlock_1.wav", 0.90, None),
        # Shot 04: Unzip & pop open finds
        (3, 0.25, "zipper_pull_1.wav", 0.75, None),
        (3, 0.95, "zipper_pull_4.wav", 0.75, None),
        (3, 1.90, "bag_open_2.wav", 0.85, None),
        (3, 2.30, "cloth_rustle_1.wav", 0.65, None),
        # Shot 05: Contraband alert & stamp slam
        (4, 0.35, "automation/scanner_hold.wav", 0.75, None),
        (4, 0.40, "bag_hit_2.wav", 0.80, None),
        # Shot 06: Tech Tree upgrades installing
        (5, 0.55, "latch_click_2.wav", 0.75, None),
        (5, 1.02, "latch_click_1.wav", 0.75, None),
        (5, 1.48, "latch_click_2.wav", 0.75, None),
        (5, 1.95, "lock_unlock_2.wav", 0.85, None),
        (5, 2.42, "latch_click_2.wav", 0.75, None),
        (5, 2.88, "lock_unlock_1.wav", 0.90, None),
        # Shot 07: Baggage Turtle rolling
        (6, 0.30, "bag_drop_2.wav", 0.65, None),
        (6, 0.60, "crane_motor_loop.wav", 0.28, 3.4),
        # Shot 08: Full Automation Factory
        (7, 0.25, "automation/vacuum_intake.wav", 0.65, None),
        (7, 1.55, "automation/scanner_clear.wav", 0.75, None),
        (7, 2.85, "automation/scanner_hold.wav", 0.75, None),
        (7, 3.65, "automation/pneumatic_cycle.wav", 0.75, None),
        (7, 5.05, "automation/pneumatic_cycle.wav", 0.70, None),
        # Shot 09: Archive Lift & Display Shelf
        (8, 0.15, "hatch_slide.wav", 0.70, 2.2),
        (8, 0.95, "crane_motor_loop.wav", 0.38, 1.8),
        (8, 2.85, "844296__funkelfang__open-vault.wav", 0.55, 2.0),
        # Shot 10: Vortex Finale
        (9, 0.15, "bag_open_4.wav", 0.75, None),
        (9, 5.10, "lock_unlock_1.wav", 0.75, None),
    ]

    music1 = AUDIO_DIR / "main_menu_theme.ogg"
    music2 = AUDIO_DIR / "automation" / "cassette_02_jazz.wav"

    cmd = [
        "ffmpeg", "-y",
        "-i", str(music1),
        "-stream_loop", "-1", "-i", str(music2),
    ]

    valid_sfx = []
    for shot_idx, local_s, rel_path, vol, trim_s in sfx_events:
        p = AUDIO_DIR / rel_path
        if p.exists():
            cmd += ["-i", str(p)]
            valid_sfx.append((starts[shot_idx] + local_s, vol, trim_s))
        else:
            print(f"[WARN] Missing SFX skipped: {p}")

    filters: list[str] = []
    mix_labels: list[str] = []

    # Music Track 1: 0.0 -> act3_start + 0.5
    m1_end = act3_start + 0.5
    filters.append(
        f"[0:a]aformat=sample_fmts=fltp:sample_rates=48000:channel_layouts=stereo,"
        f"atrim=0:{m1_end:.3f},asetpts=PTS-STARTPTS,"
        f"volume=0.56,"
        f"afade=t=in:st=0:d=0.4,"
        f"afade=t=out:st={max(0.0, act3_start - 0.8):.3f}:d=1.3[m1]"
    )
    mix_labels.append("[m1]")

    # Music Track 2: act3_start - 0.4 -> total_dur
    m2_start = max(0.0, act3_start - 0.4)
    m2_dur = max(1.0, total_dur - m2_start)
    m2_delay_ms = int(round(m2_start * 1000))
    filters.append(
        f"[1:a]aformat=sample_fmts=fltp:sample_rates=48000:channel_layouts=stereo,"
        f"atrim=0:{m2_dur:.3f},asetpts=PTS-STARTPTS,"
        f"volume=0.62,"
        f"afade=t=in:st=0:d=0.7,"
        f"afade=t=out:st={max(0.0, m2_dur - 1.3):.3f}:d=1.3,"
        f"adelay={m2_delay_ms}|{m2_delay_ms}[m2]"
    )
    mix_labels.append("[m2]")

    # Layered SFX
    for idx, (abs_s, vol, trim_s) in enumerate(valid_sfx):
        in_idx = idx + 2
        delay_ms = max(0, int(round(abs_s * 1000)))
        chain = f"[{in_idx}:a]aformat=sample_fmts=fltp:sample_rates=48000:channel_layouts=stereo"
        if trim_s is not None:
            chain += f",atrim=0:{trim_s:.3f},asetpts=PTS-STARTPTS,afade=t=out:st={max(0.0, trim_s - 0.35):.3f}:d=0.35"
        chain += f",volume={vol:.2f},adelay={delay_ms}|{delay_ms}[sfx{idx}]"
        filters.append(chain)
        mix_labels.append(f"[sfx{idx}]")

    # Mix all tracks & broadcast-normalize
    filters.append(
        f"{''.join(mix_labels)}amix=inputs={len(mix_labels)}:normalize=0:duration=longest,"
        f"atrim=0:{total_dur:.3f},asetpts=PTS-STARTPTS,"
        f"loudnorm=I=-14:TP=-1.5:LRA=11[aout]"
    )

    cmd += [
        "-filter_complex", ";".join(filters),
        "-map", "[aout]",
        "-c:a", "pcm_s16le", "-ar", "48000", "-ac", "2",
        str(audio_wav),
    ]
    run_cmd(cmd, f"Mix music + {len(valid_sfx)} real in-game SFX")
    return audio_wav


def mux_master(video_mp4: Path, audio_wav: Path) -> None:
    cmd = [
        "ffmpeg", "-y",
        "-i", str(video_mp4),
        "-i", str(audio_wav),
        "-map", "0:v:0", "-map", "1:a:0",
        "-c:v", "copy",
        "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2",
        "-movflags", "+faststart",
        "-shortest",
        str(FINAL_MP4),
    ]
    run_cmd(cmd, f"Mux final master -> {FINAL_MP4.name}")


def make_verify_grid() -> None:
    if not FINAL_MP4.exists():
        print(f"ERROR: Final video not found: {FINAL_MP4}")
        sys.exit(1)
    # Probe duration
    res = subprocess.run(
        [
            "ffprobe", "-v", "error", "-show_entries", "format=duration",
            "-of", "default=noprint_wrappers=1:nokey=1", str(FINAL_MP4),
        ],
        capture_output=True, text=True, check=True,
    )
    dur = float(res.stdout.strip())
    tmp_dir = TRAILER_DIR / "verify_frames"
    tmp_dir.mkdir(parents=True, exist_ok=True)
    for old in tmp_dir.glob("*.jpg"):
        old.unlink()

    n_samples = 12
    cols, rows = 3, 4
    tw, th = 640, 360
    grid = Image.new("RGB", (cols * tw, rows * th), (15, 13, 12))
    draw = ImageDraw.Draw(grid)
    font = load_mono_font(22)

    for i in range(n_samples):
        ts = (i + 0.5) * (dur / n_samples)
        frame_out = tmp_dir / f"sample_{i:02d}.jpg"
        subprocess.run(
            ["ffmpeg", "-y", "-ss", f"{ts:.2f}", "-i", str(FINAL_MP4), "-frames:v", "1", "-q:v", "2", str(frame_out)],
            capture_output=True, check=True,
        )
        im = Image.open(frame_out).resize((tw, th), Image.Resampling.LANCZOS)
        r, c = divmod(i, cols)
        grid.paste(im, (c * tw, r * th))
        draw.rectangle([c * tw + 8, r * th + 8, c * tw + 150, r * th + 40], fill=(20, 16, 12))
        draw.text((c * tw + 16, r * th + 12), f"t = {ts:05.2f}s", fill=(245, 232, 200), font=font)

    out_path = TRAILER_DIR / "final_preview_grid.jpg"
    grid.save(out_path, quality=90)
    print(f"SAVED FINAL PREVIEW GRID: {out_path}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--qa-sheet", action="store_true")
    parser.add_argument("--build", action="store_true")
    parser.add_argument("--verify-grid", action="store_true")
    args = parser.parse_args()

    if args.qa_sheet:
        make_qa_sheet()
    if args.build:
        overlays = generate_overlays()
        rendered = render_clip_intermediates(overlays)
        stitched, starts, total_dur = stitch_video(rendered)
        audio_wav = build_audio_mix(starts, total_dur)
        mux_master(stitched, audio_wav)
        print(f"DONE! Final trailer: {FINAL_MP4} ({total_dur:.2f}s)")
    if args.verify_grid:
        make_verify_grid()


if __name__ == "__main__":
    main()
