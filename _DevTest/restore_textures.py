"""
Скрипт восстановления исходных настроек импорта текстур (ОТКАТ).
Восстанавливает файлы .import из резервной копии _DevTest/backup_imports/
и сбрасывает все process/size_limit обратно в 0 (полное исходное качество).
"""

import os
import shutil
import re
import subprocess

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BACKUP_DIR = os.path.join(PROJECT_ROOT, "_DevTest", "backup_imports")
TEXTURES_DIR = os.path.join(PROJECT_ROOT, "assets", "textures")

GODOT_PATHS = [
    r"E:\Godot\Godot_v4.8-beta4_win64_console.exe",
    r"E:\Godot\Godot_v4.8-beta4_win64.exe",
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
        print(f"Папка бэкапа не найдена: {BACKUP_DIR}")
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

    print(f"Восстановлено из бэкапа: {restored_count} файлов .import")
    return restored_count

def reset_all_size_limits():
    """Сбрасывает process/size_limit=0 во всех .import файлах текстур на случай отсутствия бэкапа."""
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
    print(f"Сброшен process/size_limit=0 в: {reset_count} файлах")
    return reset_count

def trigger_godot_reimport():
    godot = find_godot()
    if godot:
        print(f"\nЗапуск Godot для автоматического реимпорта ({godot})...")
        try:
            cmd = [godot, "--headless", "--editor", "--quit"]
            subprocess.run(cmd, cwd=PROJECT_ROOT, timeout=120)
            print("Реимпорт в Godot успешно завершён!")
        except Exception as e:
            print(f"Примечание: не удалось запустить реимпорт автоматически ({e}).")
            print("Просто откройте или переключитесь в окно редактора Godot — он реимпортирует ассеты сам.")
    else:
        print("\nГотово! Переключитесь в открытый редактор Godot для автоматического реимпорта.")

def main():
    print("=" * 60)
    print("   ОТКАТ НАСТРОЕК ИМПОРТА ТЕКСТУР К ИСХОДНЫМ (100% КАЧЕСТВО)")
    print("=" * 60)

    restored = restore_from_backup()
    if restored == 0:
        print("Восстановление через прямой сброс параметров size_limit...")
        reset_all_size_limits()

    trigger_godot_reimport()
    print("\n[OK] Все текстуры возвращены к исходным параметрам!")

if __name__ == "__main__":
    main()
