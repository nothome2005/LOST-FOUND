# LOST&FOUND — Робочий простір розробника (`dev`)

[English](README.md) | **Українська**

> **Зверніть увагу на гілку:** Ви переглядаєте гілку **`dev`** (повний репозиторій розробки).  
> Для чистого, готового до запуску проєкту Godot без інструментів розробки та вихідних ассетів перейдіть на гілку **[`main`](../../tree/main)**.

## Технічний стек
- **Рушій:** Godot `4.8`
- **Рендерер:** `Forward Plus` (`d3d12` на Windows)
- **Фізика:** `Jolt Physics`
- **Створення 3D:** Blender Python (`.py`) → `.blend` → `.glb` / `.gltf`

## Організація репозиторію та гілок
- **`dev`** — основна гілка активної розробки: сцени й скрипти Godot, пісочниця `_DevTest/`, вихідні файли Blender (`.py`, `.blend`), `AGENTS.md` та CI workflows. Усі коміти та PR спрямовуються сюди.
- **`main`** — чиста рантайм-гілка Godot, яка автоматично збирається з `dev` через [`.github/workflows/sync-dev-to-main.yml`](.github/workflows/sync-dev-to-main.yml). Прямі коміти в `main` заборонені.
  - При кожному push у `dev` GitHub Actions видаляє `_DevTest/`, `.github/`, `docs/`, `AGENTS.md`, `assets/**/src/` та всі файли `*.blend*` / `*.py`, а також підставляє замість `README.md` та `README.uk.md` файли [`.github/README.main.md`](.github/README.main.md) та [`.github/README.main.uk.md`](.github/README.main.uk.md).

## Структура проєкту
```text
res://
├── project.godot              # Конфігурація проєкту Godot 4.8
├── AGENTS.md                  # Обов'язкові правила для ШІ-агентів та розробників
├── _DevTest/                  # Тестові сцени та скриншоти (виключається з main)
│   └── screenshots/           # Містить .gdignore
├── assets/
│   ├── 3d/<category>/<name>/
│   │   ├── <name>.glb         # Ігрова 3D-модель для Godot
│   │   └── src/               # .gdignore + <name>.py + <name>.blend (виключається з main)
│   ├── textures/
│   ├── audio/
│   └── fonts/
├── resources/                 # Ресурси .tres (матеріали, конфіги, теми)
├── scenes/                    # Сцени (.tscn) за доменами
└── scripts/                   # Загальні скрипти .gd та кастомні Resource класи
```

## Ключові правила розробки
1. **Прочитайте [`AGENTS.md`](AGENTS.md) перед внесенням змін.**
2. **Godot-first (мінімум `.gd`):** надавайте перевагу вбудованим нодам, композиції `.tscn`, конфігураціям `Resource` (`.tres`), `InputMap`, сигналам та `AnimationPlayer` / `AnimationTree` замість ручного GDScript коду.
3. **Сувора ізоляція `_DevTest/`:** заборонено створювати оригінальні ассети чи дублікати сцен усередині `_DevTest/`. Тести посилаються на реальні `res://` сцени.
4. **3D пайплайн:** генерація через Blender `.py` → збереження `.blend` в `assets/3d/.../src/` → експорт у `.glb` для Godot.
5. **Роздільні README:** технічна документація знаходиться в `README.md` / `README.uk.md`, а сторінка-вітрина для гравців — у `.github/README.main.md` / `.github/README.main.uk.md`.
