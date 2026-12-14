# Пайплайн 3D-моделей (Blender `.py` → `.blend` → `.glb`)

Все 3D-модели в игре используются **ТОЛЬКО в формате `.glb` (или `.gltf`)**.

## Инструменты
- **Blender:** использовать самую новую версию из `G:\_Programs\Blender\stable`.

## Порядок создания новой 3D-модели
1. **Скрипт генерации (`.py`):** создаётся Python-скрипт для Blender в `assets/3d/<category>/<asset_name>/src/<asset_name>.py`.
2. **Исходник Blender (`.blend`):** скрипт запускается в Blender, при необходимости геометрия/материалы/UV дорабатываются, сцена сохраняется в `assets/3d/<category>/<asset_name>/src/<asset_name>.blend`.
   - Резервные копии Blender (`*.blend1`, `*.blend2`) игнорируются через `.gitignore`.
3. **Экспорт для Godot (`.glb`):** модель экспортируется в `assets/3d/<category>/<asset_name>/<asset_name>.glb`:
   - масштаб `1 unit = 1 meter`;
   - применённые трансформации (`Ctrl+A`);
   - корректный pivot/origin;
   - оси glTF: `-Z` вперёд, `+Y` вверх.
4. **Использование в Godot:** все сцены `.tscn` и ресурсы `.tres` ссылаются **только на `.glb`**.
5. **Изоляция исходников:** папка `src/` внутри каждого 3D-ассета обязана содержать `.gdignore`, чтобы Godot Editor не импортировал `.blend`/`.py`, а GitHub Actions автоматически удалял их при сборке ветки `main`.
