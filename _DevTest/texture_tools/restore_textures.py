"""
Texture import restore script (ROLLBACK).
Restores .import files from _DevTest/backup_imports/
and resets process/size_limit back to 0 (full original quality).
"""

import os
import shutil
import re
import subprocess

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
        # Check PATH
        which = shutil.which(p)
        if which:
            return which
    return None

def restore_from_backup():
    if not os.path.exists(BACKUP_DIR):
        print(f"Backup folder not found: {BACKUP_DIR}")
        return 0

    restored_count = 0
    for root, dirs, files in os.walk(BACKUP_DIR):
        for f in files:
            if f.endswith(".import"):
                src_path = os.path.join(root, f)
                rel_path = os.path.relpath(src_path, BACKUP_DIR)
                dest_path = os.path.join(PROJECT_ROOT, rel_path)

                os.makedirs(os.path.dirname(dest_path), exist_ok=True)
                shutil.copy2(src_path, dest_path)
                restored_count += 1

    print(f"Restored from backup: {restored_count} .import files")
    return restored_count

def reset_all_size_limits():
    """Resets process/size_limit=0 across all texture .import files in case backup is missing."""
    reset_count = 0
    for root, dirs, files in os.walk(TEXTURES_DIR):
        if "\\src" in root or "/src" in root:
            continue
        for f in files:
            if f.endswith(".import"):
                full_path = os.path.join(root, f)
                with open(full_path, "r", encoding="utf-8", errors="ignore") as file:
                    content = file.read()

                new_content = re.sub(r"process/size_limit=\d+", "process/size_limit=0", content)
                if new_content != content:
                    with open(full_path, "w", encoding="utf-8") as file:
                        file.write(new_content)
                    reset_count += 1
    print(f"Reset process/size_limit=0 in: {reset_count} files")
    return reset_count

def trigger_godot_reimport():
    godot = find_godot()
    if godot:
        print(f"\nStarting Godot for automatic reimport ({godot})...")
        try:
            cmd = [godot, "--headless", "--editor", "--quit"]
            subprocess.run(cmd, cwd=PROJECT_ROOT, timeout=120)
            print("Godot reimport completed successfully!")
        except Exception as e:
            print(f"Note: could not launch reimport automatically ({e}).")
            print("Switch to Godot editor window to complete reimport.")
    else:
        print("\nDone! Switch to Godot editor window for automatic reimport.")

def main():
    print("=" * 60)
    print("   ROLLBACK TEXTURE IMPORT SETTINGS TO ORIGINAL (100% QUALITY)")
    print("=" * 60)

    restored = restore_from_backup()
    if restored == 0:
        print("Restoring via direct reset of size_limit parameters...")
        reset_all_size_limits()

    trigger_godot_reimport()
    print("\n[OK] All textures reverted to original settings!")

if __name__ == "__main__":
    main()
