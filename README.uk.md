<div align="center">
  <img src=".github/assets/github_banner.png" width="100%" alt="LOST&amp;FOUND — Банер робочого простору розробника">
  <h1>Робочий простір розробника (<code>dev</code>)</h1>
  <p>
    <strong>Архітектура, правила Godot-first, пайплайни ассетів та CI-синхронізація гілок для LOST&amp;FOUND.</strong>
  </p>
  <p>
    <a href="README.md">English</a> | <strong>Українська</strong>
  </p>
  <p>
    <img src="https://img.shields.io/badge/Версія-0.9.0-D99B26" alt="Version 0.9.0">
    <img src="https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.8">
    <img src="https://img.shields.io/badge/Рендерер-Forward%2B-orange" alt="Forward Plus">
    <img src="https://img.shields.io/badge/Фізика-Jolt%20Physics-blue" alt="Jolt Physics">
    <img src="https://img.shields.io/badge/Гілка-dev-yellow" alt="Branch dev">
  </p>
</div>

> **Зверніть увагу на гілку:** Ви переглядаєте **`dev`** — повний репозиторій розробки (сцени Godot, пісочниця `_DevTest/`, вихідники Blender / Material Maker / аудіо, дизайн-документи та GitHub Actions).  
> Для чистого рантайм-проєкту Godot та вітрини для гравців перейдіть на **[`main`](../../tree/main)**.

---

## 1. Технічний стек і конфігурація рушія

| Компонент | Конфігурація / Інструментарій |
| :--- | :--- |
| **Рушій** | Godot `4.8` (`application/config/version = "0.9.0"` у `project.godot`) |
| **Стартова сцена** | `res://scenes/ui/dossier_menu.tscn` (інтерактивна папка-досьє з 3D-вихором) |
| **Рендерер** | `Forward Plus` (`AgX`, контактні тіні, `8192` directional shadow, `screen_space_aa=2`, occlusion culling) |
| **Візуальний стиль** | Пост-обробка `warehouse_style.tres` (`1 px` темно-коричнева обводка + 6-ступеневий м'який toon PBR) + `visual_style_catalog.tres` |
| **Фізика** | `Jolt Physics` в окремому потоці; 5 іменованих 3D-шарів (`World`, `Luggage`, `Player`, `BaggageHardware`, `PileDecor`) |
| **Autoload-синглтони** | `Settings` (`scripts/settings/game_settings.gd`), `Directives` (`scripts/economy/directives_manager.gd`) |
| **Глобальні шейдери** | `uv_beam_pos`, `uv_beam_dir`, `uv_beam_params`, `uv_beam_energy` (промінь УФ-ліхтарика) |
| **3D / Текстури / Аудіо** | Blender `.py` → `.blend` → `.glb`; Material Maker (`.ptex`) / Python; `lostwave` + `ffmpeg` / `numpy` |

---

## 2. Структура репозиторію

```text
res://
├── project.godot                  # Єдине джерело версії, InputMap, шарів фізики, шейдерів
├── export_presets.cfg             # Конфіг релізного експорту (виключає *_DevTest/*)
├── AGENTS.md                      # Обов'язкові правила архітектури й пайплайну для ШІ та розробників
├── README.md / README.uk.md       # Документація розробника (тільки у гілці dev)
├── AUTOMATION_AND_SHOP_GDD.md     # Основний GDD: прогресія, замки, модульна автоматизація, економіка
├── CREDITS.md                     # Ліцензії та подяки за сторонні аудіоассети
├── lost_and_found_lf.svg / .png   # Векторна/растрова емблема та екран запуску
├── icon.ico                       # Іконка виконуваного файлу Windows
│
├── .github/
│   ├── README.main.md / .uk.md    # README для гравців, що підставляються в main при синхронізації
│   ├── assets/                    # Банер GitHub та скріншоти вітрини (вирізається з main)
│   └── workflows/
│       └── sync-dev-to-main.yml   # Автоматичний пайплайн очищення та синхронізації dev -> main
│
├── _DevTest/                      # Тестові сцени, пісочниці й скріншоти (вирізається з main)
│   └── screenshots/               # Містить .gdignore (Godot не імпортує папку)
│
├── assets/
│   ├── 3d/<category>/<asset>/
│   │   ├── <asset>.glb            # Ігровий glTF-бінарник для сцен Godot
│   │   └── src/                   # .gdignore + Blender <asset>.py та <asset>.blend (вирізається з main)
│   │   # Категорії: aircraft/, archive/, automation/, baggage/, environment/, equipment/, finds/, locks/, props/, ui/
│   ├── textures/                  # UI, курсори, бестіарій, постери навчання, декалі, PBR (src/ ігнорується)
│   ├── audio/                     # 48kHz WAV / OGG SFX та касетні петлі (src/ і minenoedit/ вирізаються з main)
│   ├── fonts/                     # Шрифти заголовків та друкарської машинки
│   └── video/tutorial/            # Відеокліпи .ogv у парі з постерами .webp
│
├── docs/                          # Документація стилю, GDD та пайплайнів (вирізається з main)
│   ├── STYLE.md                   # Канонічний візуальний стиль, палітра та освітлення
│   ├── GDD_CONTRABAND_LOOP.md     # Специфікація директив СБ, ClaimsBoard та пневмотруб
│   ├── TUTORIAL_PIPELINE.md       # Бюджет тексту блокнота навчання, кліпи та захоплення відео
│   ├── assets/                    # 3D_MODELS.md, TEXTURES_AND_MATERIALS.md, AUDIO.md
│   └── website/                   # Окремий сайт та промо-матеріали itch-io/ (itch_cover_icon.png, itch_header_banner.png)
│
├── resources/                     # Ресурси .tres: матеріали, пресети стилю, теми, каталоги
│   ├── audio/                     # AudioStreamRandomizer та звукові ресурси
│   ├── baggage/                   # Палітри багажу та розподіл вмісту
│   ├── economy/                   # Каталог обладнання (23 позиції), директиви, досягнення
│   ├── finds/                     # FindItemRegistry (26 звичайних + 9 секретних знахідок)
│   ├── materials/                 # warehouse_style.tres, шейдери, PBR-матеріали
│   ├── style_presets/             # Каталог перемиканих візуальних пресетів шейдера
│   ├── ui/                        # hud_theme.tres, main_menu_theme.tres, pause_folder_theme.tres, tech_tree_theme.tres
│   └── world/                     # hangar_environment.tres
│
├── scenes/                        # Сцени .tscn, згруповані за доменами
│   ├── automation/                # baggage_turtle, sorting_conveyor, conveyor_analyzer, ground_vacuum, bench_opener тощо
│   ├── baggage/                   # spinner_suitcase, leather_trunk, metal_case, duck_bag, travel_duffel
│   ├── effects/                   # Ефекти пилу, потоків повітря та ударів
│   ├── items/                     # Фізичний багаж у світі та sorting_tube (Зелена/Червона)
│   ├── player/                    # player.tscn (First-Person CharacterBody3D + дочірні компоненти)
│   ├── ui/                        # dossier_menu.tscn, main_menu.tscn, hud.tscn, tech_tree_overlay.tscn, tutorial_layer.tscn
│   └── world/                     # main.tscn, hangar.tscn, hangar_yard.tscn, an225_mriya.tscn, terminal_pc.tscn
│
└── scripts/                       # Перевикористовувані GDScript-модулі та класи Resource
    ├── automation/                # Логіка автономної техніки й маршрутизації конвейєра
    ├── baggage/                   # Замки, коліщатка, засувки, блискавки та збірка валіз
    ├── economy/                   # DirectivesManager, прогресія та логіка магазину
    ├── import/                    # Хелпери імпорту ассетів
    ├── items/                     # Інтерактивні об'єкти, труби та знахідки
    ├── resources/                 # Кастомні класи Resource (FindItemData, EquipmentProduct, TutorialPageData тощо)
    ├── settings/                  # Збереження налаштувань GameSettings і біндинги графіки/аудіо
    ├── ui/                        # Тонкі UI-скрипти, підписані на сигнали
    └── world/                     # Інтро прибуття, ClaimsBoard, постановка літака
```

> **Примітка про локальний редакторний плагін:** опціональний плагін `addons/lost_found_studio/` додано до `.gitignore` і розповсюджується окремим релізним архівом поза репозиторієм.

---

## 3. Організація гілок та автосинхронізація (`dev` → `main`)

- **`dev` — єдина основна гілка розробки.** Усі коміти, експерименти, створення ассетів та PR спрямовуються у `dev` (або в feature-гілки з подальшим злиттям у `dev`).
- **Прямі коміти та push у `main` заборонені**, так само як і локальне перемикання робочої копії на `main` (`git checkout main`) задля ручного очищення.
- При кожному push у `dev` workflow [`.github/workflows/sync-dev-to-main.yml`](.github/workflows/sync-dev-to-main.yml) автоматично збирає чистий проєкт для `main`:
  1. Видаляє `_DevTest/`, `.github/`, `docs/`, `AGENTS.md`, `*.docx` та будь-які `*.py` / `*.blend*`.
  2. Видаляє всі папки вихідників `assets/**/src/`.
  3. Підставляє [`.github/README.main.md`](.github/README.main.md) → `README.md` та [`.github/README.main.uk.md`](.github/README.main.uk.md) → `README.uk.md`.
  4. Завантажує очищене рантайм-дерево в гілку `main`.

### Версіонування (`project.godot`)

- Єдине джерело номера версії — `application/config/version` у [`project.godot`](project.godot) (формат `MAJOR.MINOR.PATCH` без префікса `v`).
- Інтерфейс зчитує версію динамічно через `ProjectSettings.get_setting("application/config/version")` — заборонено дублювати версію вручну у сценах, скриптах або перекладах.

---

## 4. Правила розробки та архітектура

Перед зміною коду, сцен чи ассетів обов'язково прочитайте [`AGENTS.md`](AGENTS.md) і [`docs/STYLE.md`](docs/STYLE.md).

1. **Godot-first (мінімум `.gd` коду):**
   - Надавайте перевагу композиції нод у `.tscn`, інспектору, класам `Resource` (`.tres`), `InputMap`, `Timer`, `Tween` та `AnimationPlayer` / `AnimationTree`.
   - Заборонено процедурно будувати дерево сцен або UI через `.new()` у `_ready()`.
   - Скрипти мають бути компактними (~150–250 рядків), зі строгою статичною типізацією, `@export`-групами/обмеженнями, `##`-документацією та `%SceneUniqueName`.
2. **Виклики вниз, сигнали наверх (Call down, signal up):**
   - Батьківська нода може викликати методи дочірніх компонентів; дочірні компоненти лише випромінюють сигнали вгору і ніколи не викликають `get_parent()`.
   - Уникайте жорстких `preload()`-залежностей між чужими сутностями — використовуйте групи або перевірку `has_method`.
3. **Стандарти UI:**
   - Оформлення налаштовується візуально через `Theme` (`.tres` у `resources/ui/`) і контейнерну верстку (`MarginContainer`, `VBoxContainer`, `GridContainer`) без ручних піксельних координат у скриптах.
4. **Сувора ізоляція `_DevTest/`:**
   - Заборонено створювати оригінальні ігрові ассети чи дублікати сцен усередині `_DevTest/`. Усі тестові сцени мають посилатися напряму на реальні `res://scenes/...`, `res://assets/...` і `res://resources/...`.
   - Основні ігрові сцени та скрипти **ніколи** не повинні посилатися на що-небудь у `res://_DevTest/`.

---

## 5. Пайплайни ассетів і верифікація

| Напрямок | Пайплайн та стандарти | Гайд |
| :--- | :--- | :--- |
| **3D-моделі** | Blender `.py` → `.blend` в `assets/3d/.../src/` (`.gdignore`) → `.glb` (`1 unit = 1 m`, `-Z` вперед, `+Y` вгору) | [`docs/assets/3D_MODELS.md`](docs/assets/3D_MODELS.md) |
| **Текстури і PBR** | Material Maker `.ptex` або Python `build_*.py` у `src/` → `.png`/`.webp`/`.svg` + `.tres` | [`docs/assets/TEXTURES_AND_MATERIALS.md`](docs/assets/TEXTURES_AND_MATERIALS.md) |
| **Аудіо та музика** | Синтез `lostwave` (`48 кГц`, `-18..-24 LUFS`) або обробка `ffmpeg`/`numpy` у `assets/audio/**/src/` | [`docs/assets/AUDIO.md`](docs/assets/AUDIO.md) |
| **Навчання** | Кліпи `.ogv` + постери `.webp` + ліміти верстки `TutorialPageData` | [`docs/TUTORIAL_PIPELINE.md`](docs/TUTORIAL_PIPELINE.md) |
| **Візуальний стиль** | Semi-stylized Industrial / Comic-Ink PBR (`preset_00_original`, яскравий багаж на тлі ангара) | [`docs/STYLE.md`](docs/STYLE.md) |

### Запуск тестів і візуальна перевірка

Скрипти автоматичної перевірки й тестові сцени зберігаються у `_DevTest/` (`test_*.gd`, `verify_*.gd`), а скріншоти прогонів — у `_DevTest/screenshots/` (ігнорується рушієм через `.gdignore`):

```powershell
# Запуск headless-перевірки або тестової сцени у Godot 4.8
E:\Godot\Godot_v4.8-stable_win64_console.exe --path . --headless -s res://_DevTest/verify_dossier_menu.gd
```

### Чек-лист перед комітом у `dev`

- [ ] У `_DevTest/` немає оригінальних ігрових ресурсів; основні файли не посилаються на `res://_DevTest/`.
- [ ] Нові 3D-моделі експортовані у `.glb`, а `.py` та `.blend` лежать у `src/` із файлом `.gdignore`.
- [ ] Параметри та ноди налаштовані в `.tscn` / `.tres` (без зайвої процедурної ініціалізації в `.gd`).
- [ ] Додано статичну типізацію, коментарі `##`, `%UniqueName` та сигнали.
- [ ] Коміт і пуш виконуються виключно у гілку **`dev`** (не в `main`).
