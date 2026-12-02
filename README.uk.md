<div align="center">
  <img src="lost_and_found_lf.svg" width="112" alt="LOST&amp;FOUND icon">
  <h1>LOST&amp;FOUND — Робочий простір розробника (<code>dev</code>)</h1>
  <p>
    <strong>Тактильний симулятор огляду втраченого багажу та модульної автоматизації від першої особи</strong><br>
    Створено на <strong>Godot 4.8</strong> · <strong>Forward Plus</strong> · <strong>Jolt Physics</strong>
  </p>
  <p>
    <a href="README.md">English</a> | <strong>Українська</strong>
  </p>
  <p>
    <img src="https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.8">
    <img src="https://img.shields.io/badge/Renderer-Forward%2B-orange" alt="Forward Plus">
    <img src="https://img.shields.io/badge/Physics-Jolt-blue" alt="Jolt Physics">
    <img src="https://img.shields.io/badge/Branch-dev-yellow" alt="Branch dev">
  </p>
</div>

> **Зверніть увагу на гілку:** Ви переглядаєте **`dev`** — повний репозиторій розробки (сцени Godot, пісочниця `_DevTest/`, вихідники Blender та CI).  
> Для чистого, готового до запуску проєкту перейдіть на гілку **[`main`](../../tree/main)**.

---

## Про проєкт

У **LOST&FOUND** гравець працює в ретро-індустріальному ангарі-терміналі аеропорту, куди прибувають вантажі з борту гіганта **Ан-225 «Мрія»**:
- **Тактильний огляд:** носіть валізи на верстак, зламуйте 3-значні кодові замки (за підказками на багажних бирках, арифметикою чи невидимим чорнилом під **УФ-лампою**), зламуйте навісні замки **відмичкою** через перевірку реакції, перекушуйте пломби-стяжки та розстібайте блискавки.
- **Директиви СБ:** звіряйте знахідки з орієнтуваннями служби безпеки та сортуйте їх у пневмо-труби чи шахту архіву.
- **Модульна автоматизація:** купуйте на терміналі автономних **роботів-«Черепах»**, **наземний вакуумний всмоктувач**, **сортувальний конвейєр** із **сканером-аналізатором** та **пневмо-штовхачем**, а також авто-відкривачі на верстак.
- **Колекція та секрети:** знаходьте рідкісні речі й приховані пасхалки для виставкової полиці.

---

## Технічний стек

| Компонент | Технологія |
| :--- | :--- |
| **Рушій** | Godot `4.8` |
| **Рендерер** | `Forward Plus` (`d3d12` на Windows) |
| **Фізика** | `Jolt Physics` |
| **3D пайплайн** | Blender Python (`.py`) → `.blend` → `.glb` |
| **Матеріали** | Material Maker (`.ptex` → PBR-текстури / `.tres`) |

---

## Організація репозиторію та гілок

- **`dev`** — основна гілка активної розробки: сцени й скрипти Godot, пісочниця `_DevTest/`, вихідні файли Blender/Material Maker, `AGENTS.md` та CI workflows. Усі коміти та PR спрямовуються сюди.
- **`main`** — чиста рантайм-гілка Godot, яка автоматично збирається з `dev` через [`.github/workflows/sync-dev-to-main.yml`](.github/workflows/sync-dev-to-main.yml). Прямі коміти в `main` заборонені.
  - При кожному push у `dev` GitHub Actions видаляє `_DevTest/`, `.github/`, `docs/`, `AGENTS.md`, `assets/**/src/` та всі файли `*.blend*` / `*.py`, а також підставляє замість `README.md` і `README.uk.md` файли [`.github/README.main.md`](.github/README.main.md) та [`.github/README.main.uk.md`](.github/README.main.uk.md).

---

## Структура проєкту

```text
res://
├── project.godot              # Конфігурація проєкту Godot 4.8
├── lost_and_found_lf.svg      # Іконка гри (вектор) та екран запуску
├── icon.ico                   # Мультирозмірна іконка для Windows .exe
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

---

## Ключові правила розробки

1. **Прочитайте [`AGENTS.md`](AGENTS.md) перед внесенням змін.**
2. **Godot-first (мінімум `.gd`):** надавайте перевагу вбудованим нодам, композиції `.tscn`, конфігураціям `Resource` (`.tres`), `InputMap`, сигналам та `AnimationPlayer` / `AnimationTree` замість ручного GDScript коду.
3. **Сувора ізоляція `_DevTest/`:** заборонено створювати оригінальні ассети чи дублікати сцен усередині `_DevTest/`. Тести посилаються на реальні `res://` сцени.
4. **3D пайплайн:** генерація через Blender `.py` → збереження `.blend` в `assets/3d/.../src/` → експорт у `.glb` для Godot.
5. **Роздільні README:** технічна документація знаходиться в `README.md` / `README.uk.md`, а вітрина для гравців — у [`.github/README.main.md`](.github/README.main.md) / [`.github/README.main.uk.md`](.github/README.main.uk.md).
