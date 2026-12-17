# План нової системи навчання (`LOST&FOUND`)

> **Статус:** План збережено для подальшої реалізації (код і асети ще не змінені).

## Мета

Переробити систему навчання (2-шарова архітектура `TutorialNotebook` + `TutorialObjectives` + `TutorialBenchHints`) так, щоб **будь-який гравець зрозумів кожну механіку за відео та візуальними маркерами, навіть не читаючи текст**:

1. **Усунути софтлок на першій валізі** (`directives_and_tubes`), через який навчання застрягало при помилці сортування, викиданні предметів або ручному закритті картки.
2. **Зробити окремі туторіали та окремі відеокліпи для кожного типу замків/перешкод** (засувки `ToggleLatch`, звичайні кодові замки, УФ-замки з невидимим чорнилом, захисні пломби `Seal`, навісні замки `Padlock`) замість спільних карток «2 в 1».
3. **Чітко пояснити `[TAB]` Досьє та вибір покращень**: як відкрити `[TAB]`, чим відрізняються вкладки `[01] Automation Tree` і `[02] Tools & Amenities`, яку кнопку натиснути для покупки, яким слотом (`[1–4]` / `[Q]` / `[V]`) дістати інструмент, і **який апгрейд потрібен під кожен замок**.
4. **Додати сповіщення про групове відправлення в архів**: у `ArchiveLiftSystem` (`clip_03_archive` + картка `archive_lift`) наочно показати, що в клітку ліфта **можна кидати одразу кілька валіз за раз**, а не суворо по одній.
5. **Додати туторіал «Відкладіть складний багаж» (`jit_defer_locked_bag`)**: з'являється саме тоді, коли гравець бере або кладе на верстак багаж із замком, що потребує інструмент (`uv_light`, `seal_cutters`, `lockpick`), якого в гравця **немає** і на який **не вистачає коштів** (або магазин ще не відкрився).
6. **Додати туторіал щодо штрафів і серій (`jit_fines_and_streaks`)**: з'являється при першому отриманні штрафу (помилкова труба або відправлення контрабанди в архів) і наочно показує втрату CR, ескалацію штрафу та скидання множника `Streak`.
7. **Максимум наочності у відео та на екрані**: вшити великі іконки клавіш/миші, цільові рамки, галочки/хрестики (`✓` / `✗`) і анімовані підказки прямо всередину відеокліпів (13 окремих `.ogv`-роликів), а також покращити живі 3D-рамки та HUD-підсвічування.

---

## Ключові рішення щодо дизайну

- **Мова внутрішньоігрових карток і підказок:** суворий **English** у тон HUD, Досьє `[TAB]` і `docs/TUTORIAL_PIPELINE.md`, із максимально простими фразами та акцентом на візуальні іконки клавіш (`TutorialKeycaps`) і відеокліпи.
- **Поріг спрацьовування «Відкласти багаж» (`jit_defer_locked_bag`):** картка спрацьовує при взятті/розміщенні сумки з пломбою, навісним замком або УФ-кодом, якщо інструмент не куплено **і** (`Directives.balance < product.price` **або** `not Directives.equipment_available` — тобто магазин ще заблокований до прильоту Ан-225).

---

## Root Cause: Баг із зависанням навчання на першій валізі

У поточній реалізації (`scripts/ui/tutorial_coordinator.gd` + `scripts/ui/tutorial_bench_hints.gd` + `scenes/items/sorting_tube.gd`) виявлено 3 пов'язані причини софтлоку:

1. **Споживання предмета неправильною трубою:** коли гравець відправляє предмет зі `StarterCase` у **неправильну** трубу, `SortingTube._finish_suction()` видаляє предмет (`item.queue_free()`) і викликає `item_sorted.emit(item_id, false)`. У `TutorialCoordinator._on_item_sorted()` гілка `if not correct_tube: return` просто показує репліку, але лічильники `_legal_sorted` / `_banned_sorted` не доходять до `2/2` і `1/1`.
2. **Блокування черги на `archive_lift`:** щойно зі стартової валізи вийняли останній предмет, `TutorialBenchHints._on_find_moved()` бачить `is_empty_for_archive() == true` і надсилає `archive_lift`. Але `TutorialCoordinator._on_bench_step()` перехоплює його: ставить `_archive_ready = true` і **блокує** показ `archive_lift`, доки не завершиться `directives_and_tubes`.
3. **Відсутність виходу при закритті картки або ігноруванні сортування:** якщо гравець кинув предмети на підлогу, прибрав у лоток, відправив усю валізу в ліфт або **сам натиснув `[ENTER]`** на картці `directives_and_tubes`, `_completed_steps` **не** отримує `&"directives_and_tubes"`. У підсумку `_archive_ready` ніколи не скидається, `archive_lift` не з'являється, а 3D-маркер `_show_sorting_focus()` назавжди зависає на пневмотрубах.

### Як виправляємо
- Якщо гравець **вручну закрив картку** `directives_and_tubes` (`[ENTER]` / кнопка підтвердження), або **виконав 3 сортування** (включно з помилковими — тоді одразу покажеться туторіал про штрафи), або **спорожнив `StarterCase` і закрив кришку / підняв валізу / відправив її в клітку ліфта**, крок `directives_and_tubes` **безумовно завершується** (`_complete_step(&"directives_and_tubes")`), а очікуючий `_archive_ready` негайно запускає `archive_lift` (якщо сама стартова валіза ще не поїхала в шахту).
- Якщо гравець відправив `StarterCase` в архівний ліфт достроково (навіть із предметами всередині), `_on_lift_started()` завершує всі три базові кроки (`inspection_basics`, `directives_and_tubes`, `archive_lift`), щоб маркери ніколи не вказували на вже видалену валізу.

---

## Наскрізна архітектура нового навчання (13 кроків)

```mermaid
flowchart TD
	Start["Старт в ангарі (+1.5s)"] --> S01["01. BAGGAGE INSPECTION\nСиня валіза → Дошка → Верстак → Блискавка → Кришка"]
	S01 -->|"Кришка відкрита"| S02["02. SORTING & CONTRABAND\nЗелена / Червона труба (без софтлоку при помилках!)"]
	S02 -->|"Сортування / кейс закритий / Enter"| S03["03. ARCHIVE LIFT\nЗакрити → у клітку (можна кілька одразу!) → Кнопка"]
	S03 -->|"Приліт Ан-225"| S04["04. DOSSIER & SHOP [TAB]\nЯк відкрити [TAB], вкладка [02] Tools, покупка, слоти [1-4]"]

	S04 -.->|"Перша помилка сортування / контрабанда в ліфті"| J05["05. FINES & STREAKS\nШтрафи -CR, зростання штрафу, скидання Streak ×2"]
	S04 -.->|"Перший Metal Case (засувки)"| J06["06. TOGGLE LATCHES\nКлік по 2 засувках · Апгрейд: Hydraulic Cutters"]
	S04 -.->|"Перший кодовий замок без УФ"| J07["07. COMBINATION LOCKS\nТег / Математика / Стерті цифри · Апгрейд: Dial Decoder [4] / Laser"]
	S04 -.->|"Перший кодовий замок з УФ"| J08["08. UV INVISIBLE INK\n[TAB] → UV Lamp (160 CR) → [V]/[1] → посвітити на код"]
	S04 -.->|"Перша пломба (Seal)"| J09["09. SECURITY SEALS\n[TAB] → Seal Cutters (120 CR) → [2]/[Q] → [LMB]"]
	S04 -.->|"Перший навісний замок (Padlock)"| J10["10. PADLOCKS\n[TAB] → Lockpick (200 CR) → [3]/[Q] → [LMB] → [SPACE] у зоні"]
	S04 -.->|"Немає потрібного інструмента І мало CR"| J11["11. SET LOCKED BAG ASIDE\n[RMB]/[E] відкласти сумку → заробити CR на простих → повернутися"]
	S04 -.->|"Покупка Turtle / Conveyor"| J12["12. AUTOMATION & ALERTS\nЧерепаха, Конвеєр, Виклик [E], Тривога СБ"]
	S04 -.->|"Секретна знахідка / 3-тя сумка"| J13["13. TROPHIES & COMFORT\nВітрина [E], Бестіарій +20 CR, Кава +30%"]
```

### Повне зведення 13 карток, тригерів і відеокліпів

| № | `step_id` | Коли з'являється | 3D / HUD-маркери (куди натискати) | Відеокліп (`clip_XX_*.ogv`) | Який апгрейд у `[TAB]` рекомендує |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 01 | `inspection_basics` | Старт (`1.5s`) | `GRAB BLUE CASE [E]` → `READ BOARD` (рамка на портреті) → `DROP ON BENCH [E]` → рамка на бігунку блискавки → рамка на кришці | `clip_01_inspection`: 1-е обличчя → дошка → стіл → бігунок + стрілка перетягування → кришка, іконки `[E]`, `[LMB]+DRAG` | — |
| 02 | `directives_and_tubes` | Відкриття кришки 1-ї валізи | Рамка на контрабанді всередині сумки → при взятті речі рамка на потрібній трубі (`RED` / `GREEN`) + лічильник | `clip_02_sorting`: підсвітка фото на дошці → годинник у **Червону** (`✓ +45 CR`), 2 речі в **Зелену** (`✓ +CR`), іконка `[E]` | — |
| 03 | `archive_lift` | Спорожнення / закриття 1-ї валізи | `CLOSE LID [LMB]` → `STEP BACK [F]` → `GRAB CASE [E]` → `TOSS IN CAGE [RMB] (CAN STACK MANY!)` → `LAUNCH LIFT [E]` | `clip_03_archive`: закриття → кидок **3 різних порожніх сумок поспіль в одну клітку** (`2+ BAGS AT ONCE!`) → червона кнопка → спуск | — |
| 04 | `dossier_and_shop` | `LandingSequence.sequence_finished` (приліт Ан-225) | Пульсуючий `Spotlight` на кнопці `[TAB] DOSSIER`, усередині `[TAB]` — покроково вкладка `[02] TOOLS & AMENITIES` → картка → `ORDER` | `clip_04_dossier`: пульс `[TAB]` → відкриття папки → клік на вкладку `[02]` (велика стрілка!) → клік на інструмент → штамп `ORDER` → вибір `[1–4]`/`[Q]` | `[01] Automation Tree` vs `[02] Tools & Amenities` |
| 05 | `jit_fines_and_streaks` | **Перший штраф** (помилкова труба або контрабанда в ліфті) | Миготливий бейдж помилки / репліка причини | `clip_05_fines`: контрабанда в **Зелену** трубу → червоний хрест `✗ -35 CR FINE!` + тремтіння балансу + ліфт із контрабандою `✗ -40 CR`, потім правильне сортування `✓ ×1.5 STREAK` | — |
| 06 | `jit_latch_cases` | Перша зустріч із `MetalCase` (без пломби/замка) | `DetailFrame` на обох засувках `ToggleLatch` (`RELEASE LATCH [LMB]`) | `clip_06_latches`: великий план — клік `[LMB]` по лівій засувці, клік `[LMB]` по правій засувці → кришка відкривається | `[01] Tree → Hydraulic Cutters (800 CR)` (для автопреса) |
| 07 | `jit_dial_locks` | Перша зустріч із `CombinationLock` **без УФ** | `DetailFrame` на 3 коліщатках (`SPIN DIAL [LMB]`); за наявності `decoder` — підсвітка слота `[4]` | `clip_07_dial_locks`: швидке склеювання підказок (`GATE TAG`, `MATH 17+25`, стерті цифри на колесі) → клік `[LMB]` по коліщатках → клацання; наприкінці вставка `[4] Dial Decoder (420 CR)` | `[02] Tools → Dial Decoder (420 CR)` / `[01] Tree → Laser Cutter (650 CR)` |
| 08 | `jit_uv_ink` | Перша зустріч із `CombinationLock` **з УФ-міткою** (`has_uv_clue()`) | Немає лампи: `Spotlight` на `[TAB]` (`UV LAMP · 160 CR`) → всередині `[TAB]` → після покупки слот `[1]` (`[V]/[1]`) → `DetailFrame` на плямі УФ | `clip_08_uv_ink`: темна кришка без тегу → `[TAB]` покупка `UV Lamp (160 CR)` → `[V]` фіолетовий промінь проявляє код → введення коду `[LMB]` | `[02] Tools → UV Inspection Lamp (160 CR)` |
| 09 | `jit_security_seal` | Перша зустріч із `Attachment.SEAL` | Немає кусачок: `Spotlight` на `[TAB]` (`SEAL CUTTERS · 120 CR`) → після покупки слот `[2]` → `DetailFrame` на пломбі | `clip_09_seal`: великий план пломби → `[TAB]` покупка `Seal Cutters (120 CR)` → `[2]` → 1 клік `[LMB]` перекушує пломбу | `[02] Tools → Seal Cutters (120 CR)` → далі `Bench Opener (950 CR)` |
| 10 | `jit_padlock` | Перша зустріч із `Attachment.PADLOCK` | Немає відмички: `Spotlight` на `[TAB]` (`LOCKPICK · 200 CR`) → після покупки слот `[3]` → `DetailFrame` на замку | `clip_10_padlock`: замок → `[TAB]` покупка `Lockpick (200 CR)` → `[3]` + `[LMB]` → великий skill check, стрілка входить у світлий сектор → `[SPACE]` → замок відскакує | `[02] Tools → Lockpick (200 CR)` → далі `Hydraulic Cutters (800 CR)` |
| 11 | `jit_defer_locked_bag` | Взято/покладено сумку із замком під інструмент (`uv_light` / `seal_cutters` / `lockpick`), інструмента **немає** і `balance < price` (або магазин закритий) | HUD-підпис на `[TAB]` показує `NEED 200 CR (HAVE 40)` замість заклику купити просто зараз | `clip_11_defer`: гравець тримає сумку з навісним замком при `40 CR < 200 CR` (червона плашка ціни) → кладе сумку вбік на підлогу (`[RMB]`/`[E]`) → бере просту сумку → заробляє `CR` → купує інструмент → повертається до відкладеної | Показ різниці `Ваші CR` vs `Ціна інструмента` |
| 12 | `jit_automation` | Перша покупка `turtle` або `conveyor` | `SUMMON NEXT BAG [E]` на порожньому верстаку / тривога `SIR, YOU NEED TO SEE THIS!` | `clip_12_automation`: Черепаха вантажить конвеєр → Аналізатор → кнопка `[E]` викликає сумку на стіл → сирена тривоги | `[01] Tree` (Conveyor, Analyzer, Flipper, Bench Opener) |
| 13 | `jit_shelf_comfort` | Секретна знахідка або 3-тя архівна валіза | `SHOW OFF ON SHELF [E]` на вітрині | `clip_13_comfort`: рідкісний предмет на полицю `[E]` → бестіарій `+20 CR` → кавоварка `[E]` (`+30% SPEED`) + магнітофон | `[02] Tools & Amenities → Coffee Maker / Tape Deck` |

---

## Заплановані зміни за компонентами

### 1. Сигнал штрафів в економіці (`scripts/economy/directives_manager.gd`)
- Додати сигнал `signal penalty_incurred(reason: StringName, amount: int, was_prohibited: bool)`.
- Випромінювати його в `record_sorting_error()` (`&"wrong_tube"`) та `record_contraband_archived_penalty()` (`&"contraband_archived"`).

### 2. Детекція замків і нестачі коштів (`scripts/ui/tutorial_bench_hints.gd`)
- Розділити детекцію замків на окремі кроки:
  - `Attachment.SEAL` → `&"jit_security_seal"` (потребує `seal_cutters`)
  - `Attachment.PADLOCK` → `&"jit_padlock"` (потребує `lockpick`)
  - `not lock.dials.is_empty()` із `puzzle.has_uv_clue()` → `&"jit_uv_ink"` (потребує `uv_light`)
  - `not lock.dials.is_empty()` без УФ → `&"jit_dial_locks"` (підказка про `decoder` / видимі підказки)
  - `Attachment.STANDARD`, `drag_path == null`, `dials.is_empty()` (`ToggleLatch` на `MetalCase`) → `&"jit_latch_cases"`
- Якщо замок потребує інструмент (`uv_light`, `seal_cutters`, `lockpick`), його немає у гравця І (`not Directives.equipment_available or Directives.balance < product.price`), випромінювати `step_discovered.emit(&"jit_defer_locked_bag")`.
- Прибрати одноразове блокування `_hinted_tools`, щоб підказки підсвічувалися при зустрічі наступних закритих сумок, доки інструмент не куплено і замок не знято.
- Додати `get_active_latch_target()` і `get_active_dial_target()` для 3D-фокуса.

### 3. Координатор навчання та фікс софтлоку (`scripts/ui/tutorial_coordinator.gd`)
- **Анти-софтлок `directives_and_tubes`:** відстежувати `_total_starter_sorts`, ручне закриття картки гравцем, підняття/поміщення в клітку/запуск ліфта зі стартовою валізою. У будь-якому з цих випадків завершувати `directives_and_tubes` і коректно передавати керування `archive_lift` (або завершувати `archive_lift`, якщо кейс уже поїхав у ліфті).
- Підключити `Directives.penalty_incurred` → `discover(&"jit_fines_and_streaks")`.
- Покращити `_update_hud_spotlight`:
  - На `[TAB]` при нестачі коштів показувати `NEED %s (%d CR · HAVE %d)` замість хибного заклику купити.
  - Усередині відкритого `[TAB]` поетапно підсвічувати: вкладка `[02] TOOLS & AMENITIES` → картка інструмента → кнопка `ORDER` (лише якщо вистачає CR і магазин відкрито).
  - При купленому інструменті підсвічувати конкретний слот `[1]`–`[4]` і клавішу активації.
- У 3D-маркері ліфта (`archive_lift`) явно вказувати можливість відправлення кількох сумок (`TOSS IN CAGE [RMB] (1+ BAGS)` / `LAUNCH [E] (OR ADD MORE BAGS)`).

### 4. Досьє, HUD, кейкапи та ресурси
- `scripts/ui/tech_tree_overlay.gd` і `scenes/ui/hud.gd`: скоригувати `get_tutorial_product_target()` (не підсвічувати `BuyButton`, якщо інструмент недоступний або не вистачає CR) і додати `get_active_tab()`.
- `scripts/ui/tutorial_keycaps.gd`: за потреби додати токени `[H]` / `[ESC]` та їх SVG у `assets/textures/ui/tutorial/keys/`.
- `resources/ui/tutorial_pages_en.tres`: перезібрати 13 сторінок (`TutorialPageData`), дотримуючись суворого бюджету рядків (рівно 3 рядки в `instructions_bbcode`, без переповнення) та прив'язки до 13 кліпів/постерів.

### 5. Відеопродакшн і оверлеї (`_DevTest/capture_tutorial_clips.gd` + `_DevTest/tutorial_capture_cues.tscn`)
- Розширити `tutorial_capture_cues.tscn` великими екранними бейджами результатів (`✓ +45 CR`, `✗ -35 CR FINE!`, `2+ BAGS AT ONCE!`, `NEED 200 CR · HAVE 40 CR`) і пульсуючою рамкою цілі, читабельною навіть при даунскейлі в `300×158`.
- Реалізувати сценарії запису для всіх 13 кліпів у `capture_tutorial_clips.gd` і перерендерити `.ogv` + `.webp` постери в `assets/video/tutorial/` та `assets/textures/ui/tutorial/`.

### 6. Документація та автотести
- Оновити `docs/TUTORIAL_PIPELINE.md` під 13 кроків.
- Оновити `_DevTest/test_tutorial_pipeline.gd` (покрити анти-софтлок першої валізи, штрафи, окремі замки, відкладений багаж при нестачі CR, підказки в `[TAB]`, наявність усіх 13 кліпів і постерів).
- Оновити `_DevTest/verify_tutorial_pages.gd` для візуальної перевірки всіх 13 сторінок блокнота.

---

## План верифікації (коли будеш готовий реалізовувати)
1. Запис 13 `.ogv` кліпів і `.webp` постерів через `Godot_v4.8-stable_win64_console.exe --write-movie` + `ffmpeg` з окремим `APPDATA`.
2. Прогін `res://_DevTest/test_tutorial_pipeline.gd` через `--headless --script`.
3. Прогін `res://_DevTest/verify_tutorial_pages.gd` і візуальна перевірка PNG-скрінів у `_DevTest/screenshots/`.
4. Ручний прогін у `main.tscn`: помилка сортування на 1-й валізі, кілька сумок у ліфті, засувки/УФ/пломба/навісний замок при нестачі CR, покрокова покупка в `[TAB]`.
