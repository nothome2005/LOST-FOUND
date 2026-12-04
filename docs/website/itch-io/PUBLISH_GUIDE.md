# Публикация сайта LOST&FOUND на itch.io и Game Jolt

---

## 1. Можно ли загрузить полностью свою HTML-страницу?

| Платформа | Своя HTML-страница целиком? | Что именно поддерживается |
| :--- | :--- | :--- |
| **Game Jolt** | **Да** (через **Game Jolt Sites**) | Полноценный сайт из `.zip` (`index.html`, `styles.css`, `app.js`, `assets/`) или встроенный HTML/CSS-редактор + виджеты `{% game-packages dark %}` и свой домен. |
| **itch.io** | **Частично** | Нельзя заменить всю страницу целиком, но можно вставить **HTML в описание (Description)**, загрузить **GIF до 3 МБ**, настроить цвета в **Edit Theme** и подключить **Custom CSS** (по запросу в поддержку). |

---

## 2. Как оформить страницу на itch.io

### Шаг А — Базовая палитра (работает сразу, без одобрения CSS)
Откройте страницу игры на itch.io → **Edit Theme** и задайте точные цвета игры:

- **Background (фон страницы):** `#16120E`
- **BG2 (фон центральной колонки):** `#211B16`
- **Text (основной текст):** `#F2E9D8`
- **Link (ссылки и акценты):** `#D99B26`
- **Button (кнопки Download/Buy):** `#D94E28`
- **Banner (шапка):** загрузите `docs/website/itch-io/images/hero_hangar.png` (или `hero_mriya.png`) — itch.io принимает только **PNG / JPG / GIF** (не WebP)

### Шаг Б — Вставка описания и GIF (< 3 МБ)
Все 4 гифки в `docs/website/assets/gifs/` уже оптимизированы строго **ниже лимита itch.io в 3 МБ**:
- `mriya_ramp.gif` — **0.25 МБ**
- `automation_line.gif` — **1.42 МБ**
- `workbench_tour.gif` — **2.13 МБ**
- `vortex_menu.gif` — **2.43 МБ**

1. В редактировании игры в поле **Description** нажмите кнопку `</>` (Edit HTML).
2. Вставьте содержимое `docs/website/itch-io/itch_description.html`.
3. Загрузите 4 GIF-файла кнопкой **Insert Image** в редакторе itch.io и подставьте полученные ссылки вместо `REPLACE_WITH_ITCH_UPLOAD_URL_*.gif`.
4. В правую колонку **Screenshots** загрузите PNG-кадры из `docs/website/itch-io/images/` (все они < 1.4 МБ).

### Шаг В — Подключение Custom CSS (опционально)
1. Напишите короткое письмо на `support@itch.io` с просьбой включить Custom CSS для вашей страницы игры (подтвердите, что стили не будут скрывать элементы itch.io и сохранят читаемость).
2. После одобрения откройте **Edit Theme → Custom CSS** и вставьте содержимое `docs/website/itch-io/itch_custom.css` (размер < 3.5 КБ, безопасно ограничено внутри `.wrapper`).

---

## 3. Как загрузить полноценный сайт на Game Jolt (Game Jolt Sites)

1. Упакуйте в `.zip` содержимое папки `docs/website/` (`index.html`, `styles.css`, `app.js`, `assets/` — папку `itch-io/` и `.gdignore` можно не включать).
2. В панели разработчика Game Jolt откройте **Manage Game → Sites** (или **Portfolio / Site**).
3. Выберите загрузку кастомного сайта из `.zip` (или скопируйте HTML/CSS в редактор).
4. При желании в `index.html` в блоке `#download` уже оставлен готовый маркер:
   ```html
   <!-- Game Jolt Sites widget: {% game-packages dark %} -->
   ```
   Раскомментируйте `{% game-packages dark %}`, чтобы прямо внутри страницы автоматически выводилась кнопка скачивания билда с Game Jolt.

---

## 4. Если захотите подправить гифки вручную в ScreenToGif

Гифки были сняты покадрово напрямую из Godot 4.8 и закодированы через FFmpeg (так как `ScreenToGif.exe` — десктопное WPF-приложение и не умеет сохранять файлы в фоновом CLI-режиме без ручного клика «Сохранить»).

Любую готовую гифку из `docs/website/assets/gifs/` можно открыть в `G:\_Programs\_Tools\Screen2Gif\ScreenToGif.exe` (**Editor → Open**), чтобы обрезать кадры, добавить стрелки/подписи или сохранить в другом разрешении.
