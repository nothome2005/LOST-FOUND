# Пайплайн текстур и материалов (Material Maker / Python → PNG/WebP/TRES)

## Инструменты
- **Material Maker:** `G:\_Programs\material_maker_1_8_windows\material_maker.exe` — для процедурных PBR-материалов и текстур (`.ptex`).
- **Python (Pillow / NumPy и др.):** для генерации UI-элементов, штампов, досье и запекания/сборки текстур (`build_*.py`, `bake_*.py`).

## Структура и правила
1. **Исходники в `src/`:** файлы `.ptex` и скрипты генерации (`build_*.py`, `bake_*.py`) хранятся в `assets/textures/<category>/src/` (с обязательным `.gdignore`, вырезается из ветки `main`).
2. **Экспорт для Godot:** готовые текстуры (`.png`, `.webp`, `.svg`) сохраняются в `assets/textures/<category>/`, а настроенные материалы (`StandardMaterial3D` / `ShaderMaterial`) — в `resources/`.
3. **Стилистика:** придерживайся палитры и PBR-требований из [`docs/STYLE.md`](../STYLE.md) (приглушённый фон и акценты для интерактивных объектов).
