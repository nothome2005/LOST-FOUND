# Пайплайн навчання гравця LOST&FOUND

Навчання складається з блокнота `TutorialNotebook` та підказок в ангарі й Досьє. Блокнот показує одну картку при першому знайомстві з механікою. Маркери виділяють найближчу дію. `[H]` або `[F1]` відкриває вже знайдені сторінки, `[A]` і `[D]` гортають їх. `[ENTER]` і кнопка підтвердження закривають картку. Налаштування **Show Tutorial Hints** вимикає автоматичні картки та маркери, зберігаючи доступ до довідника.

Навчання підключено в `scenes/ui/tutorial_layer.tscn`. Текст і посилання на медіа знаходяться в `resources/ui/tutorial_pages_en.tres`. Переглянуті сторінки та налаштування підказок зберігаються в секції `tutorial` файлу `user://settings.cfg`. Через 1,5 секунди після передачі керування маркер веде до синьої валізи. Після підбирання він вказує на дошку заборон. Блокнот відкривається, коли гравець дивиться на дошку з близької відстані протягом 0,65 секунди.

## 1. Текст і верстка

Текст карток і маркерів пишеться англійською. Для кожного `TutorialPageData` використовуй такий бюджет.

| Поле | Бюджет |
| :--- | :--- |
| `step_id` | Стабільний ID ігрової події та запису в профілі |
| `step_title` | 2–3 слова у верхньому регістрі, до 22 символів |
| `step_subtitle` | 3–5 слів, до 34 символів |
| `section_tag` | Номер і одне слово, до 14 символів |
| `instructions_heading` | 2–3 слова і двокрапка |
| `instructions_bbcode` | **Рівно 3 рядки**, до 52 видимих символів у кожному, без перенесення |
| `tip_text` | Одна коротка фраза, до 65 видимих символів |

`TutorialKeycaps` замінює токени клавіш і миші на зображення. Під час перевірки довжини враховуй ширину кейкапів і жирного тексту в реальному шрифті. Перевірка в рушії обов'язкова навіть для рядків у межах 52 символів.

| Призначення | BBCode |
| :--- | :--- |
| Клавіші та кнопки | `[b][E][/b]`, `[b][TAB][/b]`, `[LMB]` |
| Контрабанда та небезпека | `[color=#b3261e][b]RED TUBE[/b][/color]` |
| Дозволені речі та успіх | `[color=#1e7a3c][b]GREEN TUBE[/b][/color]` |
| Гроші, інструменти, умови | `[color=#9e6300][b]160 CR[/b][/color]` |

## 2. Картки, тригери та кадри

Кожен рядок таблиці пов'язує картку з однойменними `.ogv` і `.webp`. Відео зберігається в `assets/video/tutorial/`, постер — у `assets/textures/ui/tutorial/`.

| № кліпу | `step_id` | Контекст і дія |
| :--- | :--- | :--- |
| 01 | `inspection_basics` | Гравець із синьою валізою прочитав дошку. Поставити валізу на верстак. |
| 17 | `unzip_case` | На верстаку видно закритий бігунок. Провести бігунком по шву. |
| 18 | `open_case` | Замки вже відкриті. Підняти кришку. |
| 02 | `directives_and_tubes` | Відкрито стартову валізу. Звірити знахідку з дошкою та обрати трубу. |
| 14 | `close_case` | Відкрита кришка порожньої стартової валізи. Закрити кришку. |
| 15 | `leave_bench` | Порожня валіза закрита, гравець ще в режимі огляду. Повернутися до звичайного вигляду. |
| 03 | `archive_lift` | Валіза готова до перенесення. Покласти очищений багаж у клітку. |
| 16 | `launch_lift` | Стартова валіза в клітці. Запустити ліфт червоною кнопкою. |
| 04 | `dossier_and_shop` | Відкриття Досьє додає сторінку в довідник. Обрати товар і натиснути Install. |
| 05 | `jit_fines_and_streaks` | Отримано штраф. Якщо відкрита інша картка, сторінка про штрафи додається в довідник. |
| 06 | `jit_latch_cases` | Доступні засувки. Відкрити засувки по черзі. |
| 07 | `jit_dial_locks` | Код можна прочитати на багажі або УФ-мітка вже проявлена. Ввести цифри на коліщатках. |
| 08 | `jit_uv_ink` | Прихована УФ-мітка та встановлена лампа. Проявити мітку. |
| 19 | `jit_dial_decoder` | Декодер обрано для кодового замка або встановлено й він підходить для прихованого коду. Застосувати декодер до коліщаток. |
| 09 | `jit_security_seal` | Пломба та встановлені кусачки. Перекусити пломбу. |
| 10 | `jit_padlock` | Навісний замок і встановлена відмичка. Пройти перевірку реакції. |
| 11 | `jit_defer_locked_bag` | Поточний замок потребує інструмент, на який не вистачає CR. Відкласти багаж. |
| 12 | `jit_automation` | Поруч із порожнім верстаком можна викликати сумку з конвеєра. Викликати її. |
| 20 | `jit_manual_review` | Позначений багаж чекає на ручну перевірку. Оглянути його на верстаку. |
| 13 | `jit_shelf_comfort` | Гравець несе рідкісну знахідку. Поставити її на вітрину. |

Картки замків прив'язані до поточного багажу на верстаку. Блокнот чекає 0,65 секунди, поки дія актуальна. Для відсутнього інструмента Досьє підсвічує потрібний товар і ціну. Після покупки підказка вказує на відповідний слот.

## 3. Захоплення відео та постерів

Захоплення працює в справжньому ангарі. `_DevTest/capture_tutorial_clips.gd` приймає номер від 1 до 20 після `--`. `_DevTest/tutorial_capture_cues.tscn` додає клавіші, пульсуючу рамку та великі бейджі результату. Оригінальний рендер знімається в 1280×800, результат кодується в **600×316, 30 fps, 4,5 сек, Theora без звуку**. Чотири уроки від закриття кришки до запуску ліфта тривають по 6 секунд. Огляд магазину триває 7,5 секунди. Для кадрів із Досьє застосовується вписування з бічними полями, щоб зберегти весь інтерфейс. Для решти використовується центральне обрізання.

Запускай із кореня проєкту. Команди використовують окремий тимчасовий профіль і зберігають вихідні AVI поруч із ним.

```powershell
$recordingProfile = Join-Path $env:TEMP ('lost_found_tutorial_recording_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $recordingProfile | Out-Null
$godot = 'E:\Godot\Godot_v4.8-stable_win64_console.exe'
$names = @(
	'inspection', 'sorting', 'archive', 'dossier', 'fines', 'latches',
	'dial_locks', 'uv_ink', 'seal', 'padlock', 'defer', 'automation', 'comfort',
	'close_case', 'leave_bench', 'launch_lift', 'unzip_case', 'open_case', 'dial_decoder', 'manual_review'
)
$posterSeconds = @(1.0, 1.82, 2.74, 1.45, 1.45, 1.45, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.55)
$previousAppData = $env:APPDATA
try {
	$env:APPDATA = $recordingProfile
	for ($clip = 1; $clip -le $names.Count; $clip++) {
		$name = 'clip_{0:00}_{1}' -f $clip, $names[$clip - 1]
		$raw = Join-Path $recordingProfile "$name.avi"
		& $godot --path . --resolution 1280x800 --fixed-fps 30 --write-movie $raw --script res://_DevTest/capture_tutorial_clips.gd -- $clip
		if ($LASTEXITCODE) { throw "Godot capture failed for $name" }
		$frame = if ($clip -in 4, 5, 10, 11) {
            'scale=600:316:force_original_aspect_ratio=decrease,pad=600:316:(ow-iw)/2:(oh-ih)/2:color=0x201713'
		} else {
            'scale=600:316:force_original_aspect_ratio=increase,crop=600:316'
		}
		$duration = if ($clip -eq 4) { 7.5 } elseif ($clip -in 3, 14, 15, 16) { 6.0 } else { 4.5 }
		$seek = if ($clip -eq 15) { 1.20 } else { 0.23 }
		$video = "assets/video/tutorial/$name.ogv"
		& ffmpeg -y -ss $seek -i $raw -an -vf "$frame,tpad=stop_mode=clone:stop_duration=4,fps=30,setsar=1" -t $duration -pix_fmt yuv420p -c:v libtheora -q:v 8 $video
		if ($LASTEXITCODE) { throw "Video encoding failed for $name" }
		& ffmpeg -y -ss $posterSeconds[$clip - 1] -i $video -frames:v 1 -c:v libwebp -quality 91 "assets/textures/ui/tutorial/$name.webp"
		if ($LASTEXITCODE) { throw "Poster encoding failed for $name" }
	}
} finally {
	$env:APPDATA = $previousAppData
}
```

Признач `preview_video_path`, `preview_texture` та фактичну тривалість у `preview_duration` у ресурсі сторінки. Перевір, що дію видно в першу секунду, курсор і результат читаються при розмірі прев'ю 300×158, а останній кадр затримується перед повтором. Постер має показувати центральну дію або її мету.

## 4. Перевірка

Підготуй імпорт із редактора Godot або через `--headless --editor --import`. Запускай тести з новими окремими профілями. Для скріншотів потрібен графічний режим.

```powershell
$godot = 'E:\Godot\Godot_v4.8-stable_win64_console.exe'
$previousAppData = $env:APPDATA
try {
	$env:APPDATA = Join-Path $env:TEMP ('lost_found_tutorial_test_' + [guid]::NewGuid().ToString('N'))
	New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
	& $godot --headless --path . --script res://_DevTest/test_tutorial_pipeline.gd
	if ($LASTEXITCODE) { throw 'Tutorial gameplay test failed' }

	$env:APPDATA = Join-Path $env:TEMP ('lost_found_tutorial_layout_' + [guid]::NewGuid().ToString('N'))
	New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
	& $godot --path . --resolution 1280x800 --script res://_DevTest/verify_tutorial_pages.gd
	if ($LASTEXITCODE) { throw 'Tutorial layout test failed' }
} finally {
	$env:APPDATA = $previousAppData
}
```

Перший тест завантажує `main.tscn` і перевіряє проходження стартового маршруту, помилкові сортування, груповий ліфт, окремі замки, умови відкладення та послідовність Досьє. Другий перевіряє відтворення й видимі три рядки кожної з 20 сторінок. Для візуального контролю відкрий свіжі PNG `verify_page_*` у `_DevTest/screenshots/` і перевір заголовки, підказки, постери та поля картки.
