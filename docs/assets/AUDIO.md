# Пайплайн аудио и музыки (`lostwave` + `ffmpeg` / `numpy`)

## Инструменты
- **`lostwave` (`import lostwave as lw`):** основной инструмент для процедурного синтеза SFX и генерации кассетной музыки.
- **`numpy` + `ffmpeg` (`wave`):** для нарезки, фильтрации (highpass/lowpass), кроссфейд-лупинга и нормализации реальных аудиозаписей.

## Где лежат исходники и скрипты
- `assets/audio/src/` (`.gdignore`) — обработка исходников из `assets/audio/src/source/` (`process_gameplay_audio.py`, `process_minenoedit_audio.py`) и синтез звуков самолёта (`generate_aircraft_audio.py`).
- `assets/audio/automation/src/` (`.gdignore`) — генерация кассет и звуков автоматизации (`render_equipment_audio.py`).
- `assets/audio/minenoedit/` (`.gdignore`) — сырые скачанные записи, которые не редактируются напрямую.

## Правила создания новых звуков через `lostwave`
1. **Скрипт-генератор в `src/`:** пиши/обновляй Python-скрипт в соответствующей папке `assets/audio/**/src/` (с `.gdignore`).
2. **Синтез:**
   - SFX собираются декларативно через `lw.design(spec, seed=...)` (слои `preset`, `hit`, `noise`, `tone`, фильтры и `reverb`).
   - Музыка/эмбиент генерируется через `lw.compose(..., loop=True)` и при необходимости обрабатывается `lw.fx.tape(...)` с бесшовным кроссфейдом границ петли.
3. **Формат и громкость:**
   - Частота дискретизации: `48000 Hz` (для `lostwave`) или `44100 Hz` (для нарезки записей), 16-bit PCM `.wav` (или `.ogg` через `ffmpeg libvorbis` для длинных эмбиент-лупов).
   - Нормализация через `lw.loudness.normalize(mono, target=..., ceil_db=-1.0, loop=is_loop)` (ориентиры: музыка/кассеты `-18.0..-18.5 LUFS`, UI/оборудование `-21.5..-24.0 LUFS`, крупные события вроде посадки/гидравлики `-15.0..-16.0 LUFS`).
   - Короткие `lw.fade(...)` на концах не-лупов во избежание щелчков.
4. **Использование в Godot:** в сценах `.tscn` и ресурсах `.tres` ссылайся только на готовые `.wav` / `.ogg` в `assets/audio/`.
