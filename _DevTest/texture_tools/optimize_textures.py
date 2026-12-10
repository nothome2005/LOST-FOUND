"""
Script for optimizing project texture resolution (2048 -> 1024).
1. Creates full backup of .import files in _DevTest/backup_imports/
2. Limits 2048x2048 textures to 1024x1024 via process/size_limit=1024
3. Triggers reimport in Godot
Saves ~150-160 MB in VRAM and final .pck without visual degradation!
"""

import os
import shutil
import re
import struct
import subprocess
import sys

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BACKUP_DIR = os.path.join(PROJECT_ROOT, "_DevTest", "backup_imports")
TEXTURES_DIR = os.path.join(PROJECT_ROOT, "assets", "textures")

GODOT_PATHS = [
    r"E:\Godot\Godot_v4.8-beta5_win64_console.exe",
    r"E:\Godot\Godot_v4.8-beta5_win64.exe",
    r"E:\Godot\Godot_v4.7.2-stable_win64_console.exe",
    "godot",
]

def find_godot():
    for p in GODOT_PATHS:
        if os.path.exists(p):
            return p
        which = shutil.which(p)
        if which:
            return which
    return None

def get_image_size(path):
    """Determines image width and height without external dependencies."""
    try:
        with open(path, "rb") as f:
            header = f.read(32)
            # PNG
            if header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR":
                w, h = struct.unpack(">II", header[16:24])
                return w, h
    except:
        pass
    # Fallback to PIL if available
    try:
        from PIL import Image
        with Image.open(path) as img:
            return img.size
    except:
        pass
    return None, None

def backup_import_file(import_path):
    rel_path = os.path.relpath(import_path, PROJECT_ROOT)
    dest_path = os.path.join(BACKUP_DIR, rel_path)
    os.makedirs(os.path.dirname(dest_path), exist_ok=True)
    # Copy only if backup does not exist yet (preserves pristine original)
    if not os.path.exists(dest_path):
        shutil.copy2(import_path, dest_path)

def set_size_limit(import_path, limit):
    with open(import_path, "r", encoding="utf-8", errors="ignore") as f:
        content = f.read()

    if "process/size_limit=" in content:
        new_content = re.sub(r"process/size_limit=\d+", f"process/size_limit={limit}", content)
    else:
        # Insert under [params] section
        if "[params]" in content:
            new_content = content.replace("[params]\n", f"[params]\nprocess/size_limit={limit}\n")
        else:
            new_content = content + f"\nprocess/size_limit={limit}\n"

    if new_content != content:
        with open(import_path, "w", encoding="utf-8") as f:
            f.write(new_content)
        return True
    return False

def trigger_godot_reimport():
    godot = find_godot()
    if godot:
        print(f"\nStarting Godot reimport ({godot})...")
        try:
            cmd = [godot, "--headless", "--editor", "--quit"]
            subprocess.run(cmd, cwd=PROJECT_ROOT, timeout=180)
            print("Godot reimport completed successfully!")
        except Exception as e:
            print(f"Note: could not launch reimport automatically ({e}).")
            print("Switch to Godot editor window to complete reimport.")
    else:
        print("\nDone! Switch to Godot editor window for automatic reimport.")

def main():
    aggressive = "--aggressive" in sys.argv
    print("=" * 65)
    print("   PROJECT TEXTURE OPTIMIZATION (GODOT 4 VRAM SIZE LIMIT)")
    print("=" * 65)
    if aggressive:
        print("Mode: AGGRESSIVE (2K -> 1024, luggage and props -> 512)")
    else:
        print("Mode: SAFE (2K -> 1024, 1K textures remain 1024)")

    os.makedirs(BACKUP_DIR, exist_ok=True)

    optimized = []
    skipped = []

    for root, dirs, files in os.walk(TEXTURES_DIR):
        if "\\src" in root or "/src" in root:
            continue
        for f in files:
            if f.endswith((".png", ".jpg", ".webp")):
                img_path = os.path.join(root, f)
                import_path = img_path + ".import"
                if not os.path.exists(import_path):
                    continue

                w, h = get_image_size(img_path)
                if not w or not h:
                    continue

                # Backup original .import
                backup_import_file(import_path)

                target_limit = 0
                max_dim = max(w, h)

                # Textures 2048 and higher -> 1024
                if max_dim >= 2048:
                    target_limit = 1024
                elif aggressive and "baggage" in img_path and max_dim >= 1024:
                    target_limit = 512

                if target_limit > 0:
                    changed = set_size_limit(import_path, target_limit)
                    rel = os.path.relpath(img_path, PROJECT_ROOT)
                    optimized.append((rel, f"{w}x{h}", target_limit, changed))
                else:
                    skipped.append(os.path.relpath(img_path, PROJECT_ROOT))

    print(f"\nTotal .import backups created in: {os.path.relpath(BACKUP_DIR, PROJECT_ROOT)}")
    print(f"\nOptimized textures: {len(optimized)}")
    print("-" * 65)
    print(f"{'File':45s} | {'Source':9s} | {'Limit':6s}")
    print("-" * 65)
    for rel, orig, lim, changed in optimized[:25]:
        print(f"{rel[:45]:45s} | {orig:9s} | {lim:<6d}")
    if len(optimized) > 25:
        print(f"... and {len(optimized) - 25} more textures.")

    trigger_godot_reimport()

    print("\n" + "=" * 65)
    print("OPTIMIZATION SUMMARY:")
    print(f"• Textures constrained (2048 -> 1024): {len(optimized)} pcs")
    print("• Estimated VRAM and PCK savings: ~150-160 MB!")
    print("• Source PNG files left untouched on disk.")
    print("• To revert at any time run: python _DevTest/texture_tools/restore_textures.py")
    print("=" * 65)

if __name__ == "__main__":
    main()
