# План новой системы обучения (`LOST&FOUND`)

> **Статус:** План сохранён для последующей реализации (код и ассеты ещё не изменены).

## Цель

Переработать систему обучения (2-слойная архитектура `TutorialNotebook` + `TutorialObjectives` + `TutorialBenchHints`) так, чтобы **любой игрок понял каждую механику по видео и визуальным маркерам, даже не читая текст**:

1. **Устранить софтлок на первом чемодане** (`directives_and_tubes`), из-за которого обучение застревало при ошибке сортировки, выбрасывании предметов или ручном закрытии карточки.
2. **Сделать отдельные туториалы и отдельные видеоклипы для каждого типа замков/препятствий** (защёлки `ToggleLatch`, обычные кодовые замки, УФ-замки с невидимыми чернилами, защитные пломбы `Seal`, навесные замки `Padlock`) вместо общих карточек «2 в 1».
3. **Чётко разжевать `[TAB]` Досье и выбор улучшений**: как открыть `[TAB]`, чем отличаются вкладки `[01] Automation Tree` и `[02] Tools & Amenities`, какую кнопку нажать для покупки, каким слотом (`[1–4]` / `[Q]` / `[V]`) достать инструмент, и **какой апгрейд нужен под каждый замок**.
4. **Добавить уведомление о групповой отправке в архив**: в `ArchiveLiftSystem` (`clip_03_archive` + карточка `archive_lift`) наглядно показать, что в клетку лифта **можно бросать сразу несколько чемоданов за раз**, а не строго по одному.
5. **Добавить туториал «Отложите сложный багаж» (`jit_defer_locked_bag`)**: всплывает ровно тогда, когда игрок берёт или кладёт на верстак багаж с замком, требующим инструмент (`uv_light`, `seal_cutters`, `lockpick`), которого у игрока **нет** и на который **не хватает средств** (или магазин ещё не открылся).
6. **Добавить туториал по штрафам и сериям (`jit_fines_and_streaks`)**: всплывает при первом получении штрафа (ошибочная труба или отправка контрабанды в архив) и наглядно показывает потерю CR, эскалацию штрафа и сброс множителя `Streak`.
7. **Максимум наглядности в видео и на экране**: вшить крупные иконки клавиш/мыши, целевые рамки, галочки/крестики (`✓` / `✗`) и анимированные подсказки прямо внутрь видеоклипов (13 отдельных `.ogv`-роликов), а также улучшить живые 3D-рамки и HUD-подсветки.

---

## Ключевые решения по дизайну

- **Язык внутриигровых карточек и подсказок:** строгий **English** в тон HUD, Досье `[TAB]` и `docs/TUTORIAL_PIPELINE.md`, с максимально простыми фразами и упором на визуальные иконки клавиш (`TutorialKeycaps`) и видеоклипы.
- **Порог срабатывания «Отложить багаж» (`jit_defer_locked_bag`):** карточка срабатывает при взятии/размещении сумки с пломбой, навесным замком или УФ-кодом, если инструмент не куплен **и** (`Directives.balance < product.price` **или** `not Directives.equipment_available` — т.е. магазин ещё заблокирован до прилёта Ан-225).

---

## Root Cause: Баг с зависанием обучения на первом чемодане

В текущей реализации (`scripts/ui/tutorial_coordinator.gd` + `scripts/ui/tutorial_bench_hints.gd` + `scenes/items/sorting_tube.gd`) обнаружены 3 связанные причины софтлока:

1. **Потребление предмета неправильной трубой:** когда игрок отправляет предмет из `StarterCase` в **неправильную** трубу, `SortingTube._finish_suction()` удаляет предмет (`item.queue_free()`) и вызывает `item_sorted.emit(item_id, false)`. В `TutorialCoordinator._on_item_sorted()` ветка `if not correct_tube: return` просто показывает реплику, но счётчики `_legal_sorted` / `_banned_sorted` не доходят до `2/2` и `1/1`.
2. **Блокировка очереди на `archive_lift`:** как только из стартового чемодана вынули последний предмет, `TutorialBenchHints._on_find_moved()` видит `is_empty_for_archive() == true` и шлёт `archive_lift`. Но `TutorialCoordinator._on_bench_step()` перехватывает его: ставит `_archive_ready = true` и **блокирует** показ `archive_lift`, пока не завершится `directives_and_tubes`.
3. **Отсутствие выхода при закрытии карточки или игнорировании сортировки:** если игрок бросил предметы на пол, убрал в лоток, отправил весь чемодан в лифт или **сам нажал `[ENTER]`** на карточке `directives_and_tubes`, `_completed_steps` **не** получает `&"directives_and_tubes"`. В итоге `_archive_ready` никогда не сбрасывается, `archive_lift` не появляется, а 3D-маркер `_show_sorting_focus()` навсегда зависает на пневмотрубах.

### Как исправляем
- Если игрок **вручную закрыл карточку** `directives_and_tubes` (`[ENTER]` / кнопка подтверждения), либо **выполнил 3 сортировки** (включая ошибочные — тогда сразу покажется туториал по штрафам), либо **опустошил `StarterCase` и закрыл крышку / поднял чемодан / отправил его в клетку лифта**, шаг `directives_and_tubes` **безусловно завершается** (`_complete_step(&"directives_and_tubes")`), а ожидающий `_archive_ready` немедленно запускает `archive_lift` (если сам стартовый чемодан ещё не уехал в шахту).
- Если игрок отправил `StarterCase` в архивный лифт досрочно (даже с предметами внутри), `_on_lift_started()` завершает все три базовых шага (`inspection_basics`, `directives_and_tubes`, `archive_lift`), чтобы маркеры никогда не указывали на уже удалённый чемодан.

---

## Сквозная архитектура нового обучения (13 шагов)

```mermaid
flowchart TD
    Start["Старт в ангаре (+1.5s)"] --> S01["01. BAGGAGE INSPECTION\nСиний чемодан → Доска → Верстак → Молния → Крышка"]
    S01 -->|"Крышка открыта"| S02["02. SORTING & CONTRABAND\nЗелёная / Красная труба (без софтлока при ошибках!)"]
    S02 -->|"Сортировка / кейс закрыт / Enter"| S03["03. ARCHIVE LIFT\nЗакрыть → в клетку (можно несколько сразу!) → Кнопка"]
    S03 -->|"Прилёт Ан-225"| S04["04. DOSSIER & SHOP [TAB]\nКак открыть [TAB], вкладка [02] Tools, покупка, слоты [1-4]"]

    S04 -.->|"Первая ошибка сортировки / контрабанда в лифте"| J05["05. FINES & STREAKS\nШтрафы -CR, рост штрафа, сброс Streak ×2"]
    S04 -.->|"Первый Metal Case (защёлки)"| J06["06. TOGGLE LATCHES\nКлик по 2 защёлкам · Апгрейд: Hydraulic Cutters"]
    S04 -.->|"Первый кодовый замок без УФ"| J07["07. COMBINATION LOCKS\nТег / Математика / Стёртые цифры · Апгрейд: Dial Decoder [4] / Laser"]
    S04 -.->|"Первый кодовый замок с УФ"| J08["08. UV INVISIBLE INK\n[TAB] → UV Lamp (160 CR) → [V]/[1] → посветить на код"]
    S04 -.->|"Первая пломба (Seal)"| J09["09. SECURITY SEALS\n[TAB] → Seal Cutters (120 CR) → [2]/[Q] → [LMB]"]
    S04 -.->|"Первый навесной замок (Padlock)"| J10["10. PADLOCKS\n[TAB] → Lockpick (200 CR) → [3]/[Q] → [LMB] → [SPACE] в зоне"]
    S04 -.->|"Нет нужного инструмента И мало CR"| J11["11. SET LOCKED BAG ASIDE\n[RMB]/[E] отложить сумку → заработать CR на простых → вернуться"]
    S04 -.->|"Покупка Turtle / Conveyor"| J12["12. AUTOMATION & ALERTS\nЧерепаха, Конвейер, Вызов [E], Тревога СБ"]
    S04 -.->|"Секретная находка / 3-я сумка"| J13["13. TROPHIES & COMFORT\nВитрина [E], Бестиарий +20 CR, Кофе +30%"]
```

### Полная сводка 13 карточек, триггеров и видеоклипов

| № | `step_id` | Когда всплывает | 3D / HUD-маркеры (куда тыкать) | Видеоклип (`clip_XX_*.ogv`) | Какой апгрейд в `[TAB]` рекомендует |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 01 | `inspection_basics` | Старт (`1.5s`) | `GRAB BLUE CASE [E]` → `READ BOARD` (рамка на портрете) → `DROP ON BENCH [E]` → рамка на бегунке молнии → рамка на крышке | `clip_01_inspection`: 1-е лицо → доска → стол → бегунок + стрелка драга → крышка, иконки `[E]`, `[LMB]+DRAG` | — |
| 02 | `directives_and_tubes` | Открытие крышки 1-го чемодана | Рамка на контрабанде внутри сумки → при взятии вещи рамка на нужной трубе (`RED` / `GREEN`) + счётчик | `clip_02_sorting`: подсветка фото на доске → часы в **Красную** (`✓ +45 CR`), 2 вещи в **Зелёную** (`✓ +CR`), иконка `[E]` | — |
| 03 | `archive_lift` | Опустошение / закрытие 1-го чемодана | `CLOSE LID [LMB]` → `STEP BACK [F]` → `GRAB CASE [E]` → `TOSS IN CAGE [RMB] (CAN STACK MANY!)` → `LAUNCH LIFT [E]` | `clip_03_archive`: закрытие → бросок **3 разных пустых сумок подряд в одну клетку** (`2+ BAGS AT ONCE!`) → красная кнопка → спуск | — |
| 04 | `dossier_and_shop` | `LandingSequence.sequence_finished` (прилёт Ан-225) | Пульсирующий `Spotlight` на кнопке `[TAB] DOSSIER`, внутри `[TAB]` — пошагово вкладка `[02] TOOLS & AMENITIES` → карточка → `ORDER` | `clip_04_dossier`: пульс `[TAB]` → открытие папки → клик на вкладку `[02]` (крупная стрелка!) → клик на инструмент → штамп `ORDER` → выбор `[1–4]`/`[Q]` | `[01] Automation Tree` vs `[02] Tools & Amenities` |
| 05 | `jit_fines_and_streaks` | **Первый штраф** (ошибочная труба или контрабанда в лифте) | Мигающий бейдж ошибки / реплика причины | `clip_05_fines`: контрабанда в **Зелёную** трубу → красный крест `✗ -35 CR FINE!` + тряска баланса + лифт с контрабандой `✗ -40 CR`, затем верная сортировка `✓ ×1.5 STREAK` | — |
| 06 | `jit_latch_cases` | Первая встреча с `MetalCase` (без пломбы/замка) | `DetailFrame` на обеих защёлках `ToggleLatch` (`RELEASE LATCH [LMB]`) | `clip_06_latches`: крупный план — клик `[LMB]` по левой защёлке, клик `[LMB]` по правой защёлке → крышка открывается | `[01] Tree → Hydraulic Cutters (800 CR)` (для авто-пресса) |
| 07 | `jit_dial_locks` | Первая встреча с `CombinationLock` **без УФ** | `DetailFrame` на 3 колёсиках (`SPIN DIAL [LMB]`); при наличии `decoder` — подсветка слота `[4]` | `clip_07_dial_locks`: быстрая склейка подсказок (`GATE TAG`, `MATH 17+25`, стёртые цифры на колесе) → клик `[LMB]` по колёсикам → щелчок; в конце вставка `[4] Dial Decoder (420 CR)` | `[02] Tools → Dial Decoder (420 CR)` / `[01] Tree → Laser Cutter (650 CR)` |
| 08 | `jit_uv_ink` | Первая встреча с `CombinationLock` **с УФ-меткой** (`has_uv_clue()`) | Нет лампы: `Spotlight` на `[TAB]` (`UV LAMP · 160 CR`) → внутри `[TAB]` → после покупки слот `[1]` (`[V]/[1]`) → `DetailFrame` на пятне УФ | `clip_08_uv_ink`: тёмная крышка без тега → `[TAB]` покупка `UV Lamp (160 CR)` → `[V]` фиолетовый луч проявляет код → ввод кода `[LMB]` | `[02] Tools → UV Inspection Lamp (160 CR)` |
| 09 | `jit_security_seal` | Первая встреча с `Attachment.SEAL` | Нет кусачек: `Spotlight` на `[TAB]` (`SEAL CUTTERS · 120 CR`) → после покупки слот `[2]` → `DetailFrame` на пломбе | `clip_09_seal`: крупный план пломбы → `[TAB]` покупка `Seal Cutters (120 CR)` → `[2]` → 1 клик `[LMB]` перекусывает пломбу | `[02] Tools → Seal Cutters (120 CR)` → далее `Bench Opener (950 CR)` |
| 10 | `jit_padlock` | Первая встреча с `Attachment.PADLOCK` | Нет отмычки: `Spotlight` на `[TAB]` (`LOCKPICK · 200 CR`) → после покупки слот `[3]` → `DetailFrame` на замке | `clip_10_padlock`: замок → `[TAB]` покупка `Lockpick (200 CR)` → `[3]` + `[LMB]` → крупный skill check, стрелка входит в светлый сектор → `[SPACE]` → замок отскакивает | `[02] Tools → Lockpick (200 CR)` → далее `Hydraulic Cutters (800 CR)` |
| 11 | `jit_defer_locked_bag` | Взята/положена сумка с замком под инструмент (`uv_light` / `seal_cutters` / `lockpick`), инструмента **нет** и `balance < price` (или магазин закрыт) | HUD-подпись на `[TAB]` показывает `NEED 200 CR (HAVE 40)` вместо призыва купить прямо сейчас | `clip_11_defer`: игрок держит сумку с навесным замком при `40 CR < 200 CR` (красная плашка цены) → кладёт сумку в сторону на пол (`[RMB]`/`[E]`) → берёт простую сумку → зарабатывает `CR` → покупает инструмент → возвращается к отложенной | Показ разницы `Ваши CR` vs `Цена инструмента` |
| 12 | `jit_automation` | Первая покупка `turtle` или `conveyor` | `SUMMON NEXT BAG [E]` на пустом верстаке / тревога `SIR, YOU NEED TO SEE THIS!` | `clip_12_automation`: Черепаха грузит конвейер → Анализатор → кнопка `[E]` вызывает сумку на стол → сирена тревоги | `[01] Tree` (Conveyor, Analyzer, Flipper, Bench Opener) |
| 13 | `jit_shelf_comfort` | Секретная находка или 3-й архивный чемодан | `SHOW OFF ON SHELF [E]` на витрине | `clip_13_comfort`: редкий предмет на полку `[E]` → бестиарий `+20 CR` → кофеварка `[E]` (`+30% SPEED`) + магнитофон | `[02] Tools & Amenities → Coffee Maker / Tape Deck` |

---

## Планируемые изменения по компонентам

### 1. Сигнал штрафов в экономике (`scripts/economy/directives_manager.gd`)
- Добавить сигнал `signal penalty_incurred(reason: StringName, amount: int, was_prohibited: bool)`.
- Испускать его в `record_sorting_error()` (`&"wrong_tube"`) и `record_contraband_archived_penalty()` (`&"contraband_archived"`).

### 2. Детекция замков и нехватки средств (`scripts/ui/tutorial_bench_hints.gd`)
- Разделить детекцию замков на отдельные шаги:
  - `Attachment.SEAL` → `&"jit_security_seal"` (требует `seal_cutters`)
  - `Attachment.PADLOCK` → `&"jit_padlock"` (требует `lockpick`)
  - `not lock.dials.is_empty()` с `puzzle.has_uv_clue()` → `&"jit_uv_ink"` (требует `uv_light`)
  - `not lock.dials.is_empty()` без УФ → `&"jit_dial_locks"` (подсказка про `decoder` / видимые подсказки)
  - `Attachment.STANDARD`, `drag_path == null`, `dials.is_empty()` (`ToggleLatch` на `MetalCase`) → `&"jit_latch_cases"`
- Если замок требует инструмент (`uv_light`, `seal_cutters`, `lockpick`), его нет у игрока И (`not Directives.equipment_available or Directives.balance < product.price`), испускать `step_discovered.emit(&"jit_defer_locked_bag")`.
- Убрать одноразовую блокировку `_hinted_tools`, чтобы подсказки подсвечивались при встрече последующих закрытых сумок, пока инструмент не куплен и замок не снят.
- Добавить `get_active_latch_target()` и `get_active_dial_target()` для 3D-фокуса.

### 3. Координатор обучения и фикс софтлока (`scripts/ui/tutorial_coordinator.gd`)
- **Анти-софтлок `directives_and_tubes`:** отслеживать `_total_starter_sorts`, ручное закрытие карточки игроком, подъём/помещение в клетку/запуск лифта со стартовым чемоданом. В любом из этих случаев завершать `directives_and_tubes` и корректно передавать управление `archive_lift` (или завершать `archive_lift`, если кейс уже уехал в лифте).
- Подключить `Directives.penalty_incurred` → `discover(&"jit_fines_and_streaks")`.
- Улучшить `_update_hud_spotlight`:
  - На `[TAB]` при нехватке средств показывать `NEED %s (%d CR · HAVE %d)` вместо ложного призыва купить.
  - Внутри открытого `[TAB]` поэтапно подсвечивать: вкладка `[02] TOOLS & AMENITIES` → карточка инструмента → кнопка `ORDER` (только если хватает CR и магазин открыт).
  - При купленном инструменте подсвечивать конкретный слот `[1]`–`[4]` и клавишу активации.
- В 3D-маркере лифта (`archive_lift`) явно указывать возможность отправки нескольких сумок (`TOSS IN CAGE [RMB] (1+ BAGS)` / `LAUNCH [E] (OR ADD MORE BAGS)`).

### 4. Досье, HUD, кейкапы и ресурсы
- `scripts/ui/tech_tree_overlay.gd` и `scenes/ui/hud.gd`: скорректировать `get_tutorial_product_target()` (не подсвечивать `BuyButton`, если инструмент недоступен или не хватает CR) и добавить `get_active_tab()`.
- `scripts/ui/tutorial_keycaps.gd`: при необходимости добавить токены `[H]` / `[ESC]` и их SVG в `assets/textures/ui/tutorial/keys/`.
- `resources/ui/tutorial_pages_en.tres`: пересобрать 13 страниц (`TutorialPageData`), соблюдая строгий бюджет строк (ровно 3 строки в `instructions_bbcode`, без переполнения) и привязку к 13 клипам/постерам.

### 5. Видеопродакшн и оверлеи (`_DevTest/capture_tutorial_clips.gd` + `_DevTest/tutorial_capture_cues.tscn`)
- Расширить `tutorial_capture_cues.tscn` крупными экранными бейджами исходов (`✓ +45 CR`, `✗ -35 CR FINE!`, `2+ BAGS AT ONCE!`, `NEED 200 CR · HAVE 40 CR`) и пульсирующей рамкой цели, читаемой даже при даунскейле в `300×158`.
- Реализовать сценарии записи для всех 13 клипов в `capture_tutorial_clips.gd` и перерендерить `.ogv` + `.webp` постеры в `assets/video/tutorial/` и `assets/textures/ui/tutorial/`.

### 6. Документация и автотесты
- Обновить `docs/TUTORIAL_PIPELINE.md` под 13 шагов.
- Обновить `_DevTest/test_tutorial_pipeline.gd` (покрыть анти-софтлок первого чемодана, штрафы, раздельные замки, отложенный багаж при нехватке CR, подсказки в `[TAB]`, наличие всех 13 клипов и постеров).
- Обновить `_DevTest/verify_tutorial_pages.gd` для визуальной проверки всех 13 страниц блокнота.

---

## План верификации (когда будешь готов реализовывать)
1. Запись 13 `.ogv` клипов и `.webp` постеров через `Godot_v4.8-stable_win64_console.exe --write-movie` + `ffmpeg` с отдельным `APPDATA`.
2. Прогон `res://_DevTest/test_tutorial_pipeline.gd` через `--headless --script`.
3. Прогон `res://_DevTest/verify_tutorial_pages.gd` и визуальная проверка PNG-скринов в `_DevTest/screenshots/`.
4. Ручной прогон в `main.tscn`: ошибка сортировки на 1-м чемодане, несколько сумок в лифте, защёлки/УФ/пломба/навесной замок при нехватке CR, пошаговая покупка в `[TAB]`.
