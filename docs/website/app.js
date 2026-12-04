(() => {
  'use strict';

  const I18N = {
    ru: {
      skip: 'Перейти к основному содержанию',
      nav_clips: 'Гифки',
      nav_progression: 'Автоматизация',
      nav_inspection: 'Замки и досмотр',
      nav_gallery: 'Скриншоты',
      nav_specs: 'Управление',
      btn_uv: 'УФ-лампа',
      btn_pause_gif: 'Пауза GIF',
      btn_play_gif: 'Вкл. GIF',
      hero_eyebrow: 'ТЕРМИНАЛ 04 // СЛУЖБА ЗАБЫТЫХ ВЕЩЕЙ',
      hero_lead:
        'Взламывайте невостребованные чемоданы, выявляйте контрабанду по директивам СБ и превратите ручной пост досмотра в автономную сортировочную линию под крылом гиганта Ан-225 «Мрія».',
      meta_flight: 'БОРТ',
      meta_engine: 'ДВИЖОК',
      meta_platforms: 'ПЛАТФОРМЫ',
      cta_play: 'Страницы itch.io / Game Jolt',
      cta_github: 'Репозиторий GitHub',
      btn_zoom: 'Увеличить',
      sw_hangar: 'Ангар',
      sw_mriya: 'Ан-225 «Мрія»',
      sw_conveyor: 'Конвейер GIF',
      sw_menu: 'Меню GIF',
      clips_title: 'Геймплей в движении',
      clips_desc:
        'Живые GIF-фрагменты, записанные напрямую из Godot 4.8 и оптимизированные под лимит 3 МБ для itch.io и Game Jolt.',
      gif1_title: 'Конвейер и сканер СБ',
      gif1_desc:
        'Рентген-анализатор на лету сверяет багаж с директивами Службы Безопасности и зажигает тревожный сигнал для пневмоштовхача.',
      gif2_title: 'Прибытие Ан-225 «Мрія»',
      gif2_desc:
        'Никаких таймеров смены: вся игра — одна непрерывная операция по разгрузке гигантского грузового борта у ворот вашего ангара.',
      gif3_title: 'Уютный ретро-пост',
      gif3_desc:
        'Верстак с зелёной и красной пневмотрубами, доска ориентировок, ЭПТ-терминал, кассетный магнитофон и кофе для ускорения смены.',
      gif4_title: 'Воронка потерянных вещей',
      gif4_desc:
        'Фирменное 3D-меню с физическим пролётом камеры в воронку забытого багажа и секретной кнопкой пасхалок.',
      prog_title: 'От ручного досмотра до автономного цеха',
      prog_stamp: 'МОДУЛЬНАЯ СХЕМА',
      tab_1: '[01] Ручной досмотр',
      tab_2: '[02] Помощь автоматики',
      tab_3: '[03] Полная линия',
      p1_title: 'Тактильная работа руками',
      p1_desc:
        'Вы начинаете как рядовой инспектор: носите чемоданы из кучи на верстак, подбираете коды на колёсиках, вскрываете навесные замки отмычкой, срезаете пломбы и распределяете находки по пневмотрубам.',
      p2_title: 'Каждый модуль снимает ровно одну рутину',
      p2_desc:
        'Все устройства работают автономно — покупайте апгрейды на ЭПТ-терминале в любом порядке, под свой стиль игры.',
      p3_title: 'Конвейер перемалывает 90% рутины',
      p3_desc:
        'Наземный вакуум у трапа Ан-225 затягивает багаж на магистральный конвейер, где сканер, пневмоштовхач, автовідкривач с лазером и магнитная клешня делают свою работу.',
      insp_title: 'Замки, шифры и бестиарий находок',
      insp_desc:
        'Каждый чемодан — маленькая тактильная головоломка с физикой Jolt, подсказками прямо на корпусе и редкими коллекционными предметами.',
      f1_title: 'Кодовые замки 0-0-0',
      f1_desc:
        'Ищите шифр в багажных бирках (номер рейса или места), нацарапанных математических примерах или по потёртостям на колёсиках.',
      f2_title: 'УФ-лампа и невидимые чернила',
      f2_desc:
        'Нажмите V, чтобы подсветить люминесцентные метки контрабандистов, скрытые в обычном освещении.',
      f3_title: 'Отмычка и скилл-чек',
      f3_desc:
        'Миниатюрные навесные замки взламываются отмычкой в напряжённой проверке реакции в духе Dead by Daylight, а пломбы срезаются кусачками.',
      f4_title: 'Бестиарий и пасхалки',
      f4_desc:
        '29 уникальных предметов — от будильников и резиновых уточек до легендарных артефактов для вашей личной полки трофеев.',
      gal_title: 'Скриншоты из игры',
      gal_desc:
        'Нажмите на любой кадр, чтобы открыть его в полноразмерном просмотрщике (клавиши ← / → и Esc).',
      g1_cap: 'Ангар — полная автоматизация',
      g2_cap: 'Борт Ан-225 «Мрія» на перроне',
      g3_cap: 'Верстак и пневмо-пресс',
      g4_cap: 'ЭПТ-терминал и зона отдыха',
      g5_cap: 'Дерево технологий и магазин',
      g6_cap: 'Бестиарий находок (29 шт.)',
      ctrl_title: 'Управление',
      c_move: 'Передвижение по ангару и перрону',
      c_sprint: 'Бег',
      c_interact: 'Взаимодействие, перенос и работа с замками',
      c_tools: 'Переключение инструментов досмотра',
      c_uv: 'Включить / выключить УФ-лампу',
      c_tech: 'Дерево технологий и бестиарий',
      c_pause: 'Пауза / Служебная папка',
      dl_title: 'Скачать и системные требования',
      sp_os_k: 'ОС',
      sp_gpu_k: 'Графика',
      sp_eng_k: 'Движок',
      btn_itch: 'Открыть на itch.io',
      btn_gj: 'Открыть на Game Jolt',
      dl_note:
        'Готово к публикации: этот сайт можно загрузить ZIP-архивом в Game Jolt Sites, а в папке itch-io/ лежит готовый HTML, CSS и все 4 GIF до 3 МБ для itch.io.',
      footer_meta:
        'Создано на Godot 4.8 (Forward Plus + Jolt Physics) · Нажмите V на клавиатуре для проверки УФ-лампы'
    },
    en: {
      skip: 'Skip to main content',
      nav_clips: 'GIFs',
      nav_progression: 'Automation',
      nav_inspection: 'Inspection',
      nav_gallery: 'Screenshots',
      nav_specs: 'Controls',
      btn_uv: 'UV Lamp',
      btn_pause_gif: 'Pause GIFs',
      btn_play_gif: 'Play GIFs',
      hero_eyebrow: 'TERMINAL 04 // LOST & FOUND SERVICE',
      hero_lead:
        'Crack open unclaimed luggage, hunt down contraband against Security Directives, and transform a manual customs desk into an automated sorting line beneath the giant An-225 Mriya.',
      meta_flight: 'AIRCRAFT',
      meta_engine: 'ENGINE',
      meta_platforms: 'PLATFORMS',
      cta_play: 'itch.io / Game Jolt Pages',
      cta_github: 'GitHub Repository',
      btn_zoom: 'Zoom',
      sw_hangar: 'Hangar',
      sw_mriya: 'An-225 Mriya',
      sw_conveyor: 'Conveyor GIF',
      sw_menu: 'Menu GIF',
      clips_title: 'Gameplay in Motion',
      clips_desc:
        'Real animated GIFs captured directly from Godot 4.8 and tuned under itch.io’s 3 MB upload cap.',
      gif1_title: 'Conveyor & Security Scanner',
      gif1_desc:
        'The X-ray analyzer checks luggage on the belt against active Security Service directives and triggers the alert lamp for the pneumatic flipper.',
      gif2_title: 'An-225 Mriya Arrival',
      gif2_desc:
        'No shift timers or day resets: the entire game is one continuous unloading operation of a colossal cargo aircraft outside your hangar.',
      gif3_title: 'Cozy Retro Workstation',
      gif3_desc:
        'Inspection bench with green & red pneumatic chutes, claims board, green-phosphor CRT terminal, cassette deck, and coffee boost station.',
      gif4_title: 'The Lost-Luggage Vortex',
      gif4_desc:
        'Signature 3D main menu with a swirling luggage vortex, tactile dossier UI, and a hidden secrets button.',
      prog_title: 'From Manual Inspection to Full Factory',
      prog_stamp: 'MODULAR LINE',
      tab_1: '[01] Manual Inspection',
      tab_2: '[02] Assisted Automation',
      tab_3: '[03] Full Factory Line',
      p1_title: 'Hands-On Tactile Work',
      p1_desc:
        'Start as a solo inspector: haul suitcases to the bench, crack 3-digit dials, pick padlocks with a reaction skill check, snip security seals, and sort items into pneumatic chutes.',
      p2_title: 'Every Module Solves One Bottleneck',
      p2_desc:
        'Every machine operates independently — buy upgrades on the CRT terminal in any order to match your workflow.',
      p3_title: 'Automation Handles 90% of Routine',
      p3_desc:
        'The Ground Vacuum Hopper pulls bags straight from the An-225 ramp onto the conveyor, where the scanner, flipper, bench opener, and magnetic confiscator arm take over.',
      insp_title: 'Locks, Codes & Item Bestiary',
      insp_desc:
        'Every suitcase is a tactile physics puzzle powered by Jolt, with visual clues on the bag itself and rare collectibles to discover.',
      f1_title: '3-Digit Combination Locks',
      f1_desc:
        'Deduce codes from flight baggage tags, scribbled math clues near the handle, or worn patina on frequently dialed numbers.',
      f2_title: 'UV Lamp & Invisible Ink',
      f2_desc:
        'Press V to sweep your UV flashlight and reveal glowing smuggler codes invisible under normal hangar lighting.',
      f3_title: 'Lockpick Skill Check',
      f3_desc:
        'Crack miniature padlocks with a Dead by Daylight-style timing needle, and snip numbered security zip-ties with cutters.',
      f4_title: 'Bestiary & Easter Eggs',
      f4_desc:
        'Catalog 29 distinct finds — from alarm clocks and rubber ducks to secret Easter eggs for your personal display shelf.',
      gal_title: 'In-Game Screenshots',
      gal_desc:
        'Click any frame to open the full-resolution viewer (← / → keys and Esc supported).',
      g1_cap: 'Hangar — Full Automation',
      g2_cap: 'An-225 Mriya on the Apron',
      g3_cap: 'Workbench & Pneumatic Press',
      g4_cap: 'CRT Terminal & Break Corner',
      g5_cap: 'Tech Tree & Equipment Shop',
      g6_cap: 'Item Bestiary (29 Finds)',
      ctrl_title: 'Controls',
      c_move: 'Move around hangar and apron',
      c_sprint: 'Sprint',
      c_interact: 'Interact, carry luggage & operate locks',
      c_tools: 'Cycle / equip inspection tools',
      c_uv: 'Toggle UV flashlight',
      c_tech: 'Tech tree & item bestiary',
      c_pause: 'Pause / Service dossier',
      dl_title: 'Download & System Specs',
      sp_os_k: 'OS',
      sp_gpu_k: 'Graphics',
      sp_eng_k: 'Engine',
      btn_itch: 'View on itch.io',
      btn_gj: 'View on Game Jolt',
      dl_note:
        'Deployment-ready: zip this folder for Game Jolt Sites, or use the paste-ready HTML, Custom CSS, and <3 MB GIFs in itch-io/ for your itch.io page.',
      footer_meta:
        'Built with Godot 4.8 (Forward Plus + Jolt Physics) · Press V on your keyboard to toggle the UV lamp'
    }
  };

  const LIGHTBOX_ITEMS = [
    { src: 'assets/gifs/automation_line.gif', poster: 'assets/posters/automation_line.webp', titleRu: 'Конвейер и сканер СБ (GIF · 1.42 MB)', titleEn: 'Sorting Conveyor & Scanner (GIF · 1.42 MB)' },
    { src: 'assets/gifs/mriya_ramp.gif', poster: 'assets/posters/mriya_ramp.webp', titleRu: 'Прибытие Ан-225 «Мрія» (GIF · 0.25 MB)', titleEn: 'An-225 Mriya Ramp Lowering (GIF · 0.25 MB)' },
    { src: 'assets/gifs/workbench_tour.gif', poster: 'assets/posters/workbench_tour.webp', titleRu: 'Уютный ретро-пост (GIF · 2.13 MB)', titleEn: 'Cozy Retro Workstation (GIF · 2.13 MB)' },
    { src: 'assets/gifs/vortex_menu.gif', poster: 'assets/posters/vortex_menu.webp', titleRu: '3D-меню: Воронка вещей (GIF · 2.43 MB)', titleEn: '3D Menu: Lost-Luggage Vortex (GIF · 2.43 MB)' },
    { src: 'assets/images/gallery_overview.webp', titleRu: 'Ангар Терминала 04 — полная автоматизация', titleEn: 'Terminal 04 Hangar — Full Automation' },
    { src: 'assets/images/hero_mriya.webp', titleRu: 'Борт Ан-225 «Мрія» на перроне', titleEn: 'An-225 Mriya on the Apron' },
    { src: 'assets/images/gallery_workbench.webp', titleRu: 'Верстак досмотра и пневмо-пресс', titleEn: 'Inspection Workbench & Pneumatic Press' },
    { src: 'assets/images/gallery_terminal.webp', titleRu: 'ЭПТ-терминал, доска розыска и кофеварка', titleEn: 'CRT Terminal, Claims Board & Coffee Station' },
    { src: 'assets/images/gallery_tech_tree.webp', titleRu: 'Дерево технологий и модулей автоматизации', titleEn: 'Automation Tech Tree & Shop' },
    { src: 'assets/images/gallery_bestiary.webp', titleRu: 'Бестиарий находок (29 предметов)', titleEn: 'Item Bestiary (29 Finds)' }
  ];

  let currentLang = 'ru';
  let motionPaused = false;
  let lightboxIndex = 0;

  const root = document.documentElement;
  const langToggle = document.getElementById('lang-toggle');
  const uvToggle = document.getElementById('uv-toggle');
  const motionToggle = document.getElementById('motion-toggle');
  const heroStageImg = document.getElementById('hero-stage-img');
  const heroZoomBtn = document.getElementById('hero-zoom-btn');
  const dialog = document.getElementById('media-lightbox');
  const lightboxImg = document.getElementById('lightbox-img');
  const lightboxTitle = document.getElementById('lightbox-title');
  const lightboxPrev = document.getElementById('lightbox-prev');
  const lightboxNext = document.getElementById('lightbox-next');

  function applyLanguage(lang) {
    currentLang = lang;
    root.lang = lang;
    const dict = I18N[lang];
    document.querySelectorAll('[data-i18n]').forEach((el) => {
      const key = el.getAttribute('data-i18n');
      if (key === 'btn_pause_gif' && motionPaused) {
        el.textContent = dict.btn_play_gif;
        return;
      }
      if (dict[key]) {
        el.textContent = dict[key];
      }
    });
    langToggle.textContent = lang === 'ru' ? 'EN' : 'RU';
    if (dialog.open) {
      renderLightbox();
    }
  }

  function toggleUV() {
    const isOn = root.getAttribute('data-uv') === 'on';
    const next = !isOn;
    root.setAttribute('data-uv', next ? 'on' : 'off');
    uvToggle.setAttribute('aria-pressed', String(next));
  }

  function applyMotionState(paused) {
    motionPaused = paused;
    root.setAttribute('data-motion', paused ? 'paused' : 'play');
    document.querySelectorAll('img.gif-media').forEach((img) => {
      img.src = paused ? img.dataset.poster : img.dataset.gif;
    });
    const activePill = document.querySelector('.switch-pill.is-active');
    if (activePill && activePill.dataset.poster) {
      heroStageImg.src = paused ? activePill.dataset.poster : activePill.dataset.src;
    }
    const labelSpan = motionToggle.querySelector('[data-i18n]');
    if (labelSpan) {
      labelSpan.textContent = paused ? I18N[currentLang].btn_play_gif : I18N[currentLang].btn_pause_gif;
    }
  }

  function renderLightbox() {
    const item = LIGHTBOX_ITEMS[lightboxIndex];
    if (!item) return;
    const useSrc = motionPaused && item.poster ? item.poster : item.src;
    lightboxImg.src = useSrc;
    lightboxImg.alt = currentLang === 'ru' ? item.titleRu : item.titleEn;
    lightboxTitle.textContent = currentLang === 'ru' ? item.titleRu : item.titleEn;
  }

  function openLightbox(index) {
    lightboxIndex = (index + LIGHTBOX_ITEMS.length) % LIGHTBOX_ITEMS.length;
    renderLightbox();
    dialog.showModal();
  }

  // Event bindings
  langToggle.addEventListener('click', () => {
    applyLanguage(currentLang === 'ru' ? 'en' : 'ru');
  });

  uvToggle.addEventListener('click', toggleUV);

  motionToggle.addEventListener('click', () => {
    applyMotionState(!motionPaused);
  });

  // Keyboard shortcut: V toggles UV lamp just like in-game
  document.addEventListener('keydown', (event) => {
    if (event.target instanceof HTMLInputElement || event.target instanceof HTMLTextAreaElement) {
      return;
    }
    if (event.key.toLowerCase() === 'v' && !event.ctrlKey && !event.metaKey && !event.altKey) {
      toggleUV();
    }
    if (dialog.open) {
      if (event.key === 'ArrowLeft') {
        openLightbox(lightboxIndex - 1);
      } else if (event.key === 'ArrowRight') {
        openLightbox(lightboxIndex + 1);
      }
    }
  });

  // Hero stage switcher
  document.querySelectorAll('.switch-pill').forEach((pill) => {
    pill.addEventListener('click', () => {
      document.querySelectorAll('.switch-pill').forEach((p) => p.classList.remove('is-active'));
      pill.classList.add('is-active');
      heroStageImg.src = motionPaused && pill.dataset.poster ? pill.dataset.poster : pill.dataset.src;
      heroStageImg.alt = pill.dataset.alt || '';
    });
  });

  heroZoomBtn.addEventListener('click', () => {
    const activeSrc = document.querySelector('.switch-pill.is-active')?.dataset.src || '';
    if (activeSrc.includes('mriya')) {
      openLightbox(5);
    } else if (activeSrc.includes('automation_line')) {
      openLightbox(0);
    } else if (activeSrc.includes('vortex_menu')) {
      openLightbox(3);
    } else {
      openLightbox(4);
    }
  });

  // Manila folder tabs
  const tabs = Array.from(document.querySelectorAll('.folder-tab'));
  tabs.forEach((tab) => {
    tab.addEventListener('click', () => {
      const targetId = tab.getAttribute('aria-controls');
      tabs.forEach((t) => {
        const selected = t === tab;
        t.classList.toggle('is-active', selected);
        t.setAttribute('aria-selected', String(selected));
      });
      document.querySelectorAll('.folder-panel').forEach((panel) => {
        const active = panel.id === targetId;
        panel.hidden = !active;
        panel.classList.toggle('is-active', active);
      });
    });
  });

  // Lightbox triggers
  document.querySelectorAll('[data-lightbox-index]').forEach((btn) => {
    btn.addEventListener('click', () => {
      openLightbox(Number(btn.getAttribute('data-lightbox-index')));
    });
  });

  lightboxPrev.addEventListener('click', () => openLightbox(lightboxIndex - 1));
  lightboxNext.addEventListener('click', () => openLightbox(lightboxIndex + 1));

  // Mandatory Safari fallback for <dialog closedby="any">
  if (!('closedBy' in HTMLDialogElement.prototype)) {
    dialog.addEventListener('click', (event) => {
      if (event.target !== dialog) return;
      const rect = dialog.getBoundingClientRect();
      const inside =
        rect.top <= event.clientY &&
        event.clientY <= rect.top + rect.height &&
        rect.left <= event.clientX &&
        event.clientX <= rect.left + rect.width;
      if (!inside) {
        dialog.close();
      }
    });
  }

  // Fallback scroll reveal for browsers without native CSS scroll-driven animations
  if (
    !CSS.supports('(animation-timeline: view()) and (animation-range: entry)') &&
    window.matchMedia('(prefers-reduced-motion: no-preference)').matches
  ) {
    const blocks = document.querySelectorAll('.reveal-block');
    const observer = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          if (entry.isIntersecting) {
            entry.target.classList.add('js-reveal-visible');
            observer.unobserve(entry.target);
          }
        }
      },
      { threshold: 0.12 }
    );
    blocks.forEach((el) => {
      el.classList.add('js-reveal-init');
      observer.observe(el);
    });
  }

  // Respect prefers-reduced-motion by pausing GIFs initially for users who prefer reduced motion
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    applyMotionState(true);
  }
})();
