# Пайплайн обучения игрока LOST&FOUND

Обучение состоит из блокнота `TutorialNotebook` и подсказок в ангаре и Досье. Блокнот показывает одну карточку на первое знакомство с механикой. Маркеры выделяют ближайшее действие. `[H]` или `[F1]` открывает уже найденные страницы, `[A]` и `[D]` листают их. `[ENTER]` и кнопка подтверждения закрывают карточку. Настройка **Show Tutorial Hints** отключает автоматические карточки и маркеры, сохраняя доступ к справочнику.

Обучение подключено в `scenes/ui/tutorial_layer.tscn`. Текст и ссылки на медиа находятся в `resources/ui/tutorial_pages_en.tres`. Просмотренные страницы и настройка подсказок сохраняются в секции `tutorial` файла `user://settings.cfg`. Через 1,5 секунды после передачи управления маркер ведёт к синему чемодану. После подбора он указывает на доску запретов. Блокнот открывается, когда игрок смотрит на доску с близкого расстояния в течение 0,65 секунды.

## 1. Текст и вёрстка

Текст карточек и маркеров пишется на английском. Для каждого `TutorialPageData` используй следующий бюджет.

| Поле | Бюджет |
| :--- | :--- |
| `step_id` | Стабильный ID игрового события и записи в профиле |
| `step_title` | 2–3 слова в верхнем регистре, до 22 символов |
| `step_subtitle` | 3–5 слов, до 34 символов |
| `section_tag` | Номер и одно слово, до 14 символов |
| `instructions_heading` | 2–3 слова и двоеточие |
| `instructions_bbcode` | **Ровно 3 строки**, до 52 видимых символов в каждой, без переноса |
| `tip_text` | Одна короткая фраза, до 65 видимых символов |

`TutorialKeycaps` заменяет токены клавиш и мыши на изображения. При проверке длины учитывай ширину кейкапов и жирного текста в реальном шрифте. Проверка в движке обязательна даже для строк в пределах 52 символов.

| Назначение | BBCode |
| :--- | :--- |
| Клавиши и кнопки | `[b][E][/b]`, `[b][TAB][/b]`, `[LMB]` |
| Контрабанда и опасность | `[color=#b3261e][b]RED TUBE[/b][/color]` |
| Разрешённые вещи и успех | `[color=#1e7a3c][b]GREEN TUBE[/b][/color]` |
| Деньги, инструменты, условия | `[color=#9e6300][b]160 CR[/b][/color]` |

## 2. Карточки, триггеры и кадры

Каждая строка таблицы связывает карточку с одноимёнными `.ogv` и `.webp`. Видео хранится в `assets/video/tutorial/`, постер в `assets/textures/ui/tutorial/`.

| № клипа | `step_id` | Контекст и действие |
| :--- | :--- | :--- |
| 01 | `inspection_basics` | Игрок с синим чемоданом прочитал доску. Поставить чемодан на верстак. |
| 17 | `unzip_case` | На верстаке виден закрытый бегунок. Пройти бегунком по шву. |
| 18 | `open_case` | Замки уже открыты. Поднять крышку. |
| 02 | `directives_and_tubes` | Открыт стартовый чемодан. Сверить находку с доской и выбрать трубу. |
| 14 | `close_case` | Открыта крышка пустого стартового чемодана. Закрыть крышку. |
| 15 | `leave_bench` | Пустой чемодан закрыт, игрок ещё в осмотре. Вернуться к обычному виду. |
| 03 | `archive_lift` | Чемодан готов к переноске. Положить очищенный багаж в клетку. |
| 16 | `launch_lift` | Стартовый чемодан в клетке. Запустить лифт красной кнопкой. |
| 04 | `dossier_and_shop` | Открытие Досье добавляет страницу в справочник. Выбрать товар и нажать Install. |
| 05 | `jit_fines_and_streaks` | Получен штраф. Если открыта другая карточка, страница о штрафах добавляется в справочник. |
| 06 | `jit_latch_cases` | Доступны защёлки. Открыть защёлки по очереди. |
| 07 | `jit_dial_locks` | Код можно прочесть на багаже или УФ-метка уже проявлена. Ввести цифры на колёсиках. |
| 08 | `jit_uv_ink` | Скрытая УФ-метка и установленная лампа. Проявить метку. |
| 19 | `jit_dial_decoder` | Декодер выбран для кодового замка либо установлен и подходит для скрытого кода. Применить декодер к колёсикам. |
| 09 | `jit_security_seal` | Пломба и установленные кусачки. Перекусить пломбу. |
| 10 | `jit_padlock` | Навесной замок и установленная отмычка. Пройти проверку реакции. |
| 11 | `jit_defer_locked_bag` | Текущий замок требует инструмент, на который не хватает CR. Отложить багаж. |
| 12 | `jit_automation` | Рядом с пустым верстаком можно вызвать сумку с конвейера. Вызвать её. |
| 20 | `jit_manual_review` | Отмеченный багаж ждёт ручной проверки. Осмотреть его на верстаке. |
| 13 | `jit_shelf_comfort` | Игрок несёт редкую находку. Поставить её на витрину. |

Карточки замков привязаны к текущему багажу на верстаке. Блокнот ждёт 0,65 секунды, пока действие актуально. Для отсутствующего инструмента Досье подсвечивает нужный товар и цену. После покупки подсказка указывает на соответствующий слот.

## 3. Захват видео и постеров

Захват работает в настоящем ангаре. `_DevTest/capture_tutorial_clips.gd` принимает номер от 1 до 20 после `--`. `_DevTest/tutorial_capture_cues.tscn` добавляет клавиши, пульсирующую рамку и крупные бейджи результата. Оригинальный рендер снимается в 1280×800, результат кодируется в **600×316, 30 fps, 4,5 сек, Theora без звука**. Четыре урока от закрытия крышки до запуска лифта длятся по 6 секунд. Обзор магазина длится 7,5 секунды. Для кадров с Досье применяется вписывание с боковыми полями, чтобы сохранить весь интерфейс. Для остальных используется центральная обрезка.

Запускай из корня проекта. Команды используют отдельный временный профиль и сохраняют исходные AVI рядом с ним.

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

Назначь `preview_video_path`, `preview_texture` и фактическую длительность в `preview_duration` в ресурсе страницы. Проверь, что действие видно в первую секунду, курсор и результат читаются при размере превью 300×158, а последний кадр задерживается перед повтором. Постер должен показать центральное действие или его цель.

## 4. Проверка

Подготовь импорт из редактора Godot или через `--headless --editor --import`. Запускай тесты с новыми отдельными профилями. Для скриншотов нужен графический режим.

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

Первый тест загружает `main.tscn` и проверяет прохождение стартового маршрута, ошибочные сортировки, групповой лифт, отдельные замки, условия отсрочки и последовательность Досье. Второй проверяет воспроизведение и видимые три строки каждой из 20 страниц. Для визуального контроля открой свежие PNG `verify_page_*` в `_DevTest/screenshots/` и проверь заголовки, подсказки, постеры и поля карточки.
