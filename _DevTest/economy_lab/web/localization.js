'use strict';

const englishLabels = {
  title: 'Shift balance · LOST&FOUND',
  sections: 'Sections',
  language: 'Language',
  forecast: 'Forecast',
  ledger: 'Log',
  catalog: 'Catalog',
  heading: 'Shift balance',
  subtitle: 'See how much a shift earns and when you can afford new equipment.',
  starting: 'Starting credits',
  archiveRate: 'Per bag',
  penaltyRate: 'Max penalty',
  scenario: 'Scenario',
  reset: 'Reset',
  shifts: 'Shifts',
  firstShiftBags: 'Bags on first shift',
  bagGrowth: 'Bag growth, %/shift',
  mistakes: 'Mistakes per shift',
  recycled: 'Finds per shift',
  extraCost: 'Expenses per shift, CR',
  recycleItem: 'Find to recycle',
  completeCircular: 'Complete the first circular',
  purchaseGoal: 'Target purchase',
  routeTotal: 'Total with prerequisites',
  finalBalance: 'Final balance',
  income: 'Income',
  expenses: 'Expenses',
  goal: 'Goal',
  chartTitle: 'Balance by shift',
  withPurchases: 'With purchases',
  noPurchases: 'No purchases',
  purchase: 'Purchase',
  chartDescription: 'Balance chart. See the shift log for exact amounts.',
  shiftLedger: 'Shift log',
  forecastTable: 'Forecast by shift',
  shift: 'Shift',
  bags: 'Bags',
  balance: 'Balance',
  purchases: 'Purchases',
  equipmentCatalog: 'Equipment catalog',
  search: 'Search',
  searchPlaceholder: 'Name or category',
  equipmentTable: 'Equipment table',
  equipment: 'Equipment',
  price: 'Price',
  requires: 'Requires',
  plan: 'Plan',
  forecastSources: 'How the forecast works and where its data comes from',
  forecastSteps: 'Each shift, the calculator adds archive, recycling, and first circular payouts, then deducts penalties and entered expenses. It uses the remaining credits to buy available equipment, starting with its prerequisites.',
  forecastScope: 'Set the processing rate manually. The forecast covers the selected operations, and income growth excludes the one-time first circular payout.',
  equipmentSource: 'Equipment prices',
  findsSource: 'Base values for finds',
  recyclingSource: 'The game economy calculates the recycling payout.',
  startingSource: 'Starting balance and first circular',
  arrivalsSource: 'Later arrivals use a separate resource',
  sceneSource: 'The archive and sorting tube scenes define archive payouts and penalties.',
  refreshInstruction: 'To refresh the data, run',
  refreshButton: 'with F6 and choose the button that updates the data and opens HTML.',
};

const dashboardMessages = {
  uk: {
    missingData: 'Дані гри не знайдено. Запусти test_economy_lab.tscn і натисни «Оновити дані й відкрити HTML».',
    forecastError: 'Не вдалося побудувати прогноз. Перевір вимоги до обладнання в каталозі Godot.',
    circularBreakdown: (items, bonus) => `Перший циркуляр охоплює ${items} і дає ${bonus} за виконання.`,
    noPurchases: 'Без покупок',
    netChange: value => `${value} від старту`,
    incomeGrowth: value => `Приріст доходу ${value}`,
    expenseBreakdown: (purchases, penalties) => `Покупки ${purchases} · штрафи ${penalties}`,
    goalShift: shift => `Зміна ${shift}`,
    goalUnreached: 'За цей час кредитів не вистачить',
    unpaid: amount => `На інші витрати забракло ${amount}.`,
    select: 'Обрати',
    selectGoal: name => `Запланувати покупку ${name}`,
    noResults: 'За цим запитом нічого не знайдено.',
  },
  en: {
    missingData: 'Game data is missing. Run test_economy_lab.tscn and choose the button that updates the data and opens HTML.',
    forecastError: 'Could not calculate the forecast. Check the equipment prerequisites in the Godot catalog.',
    circularBreakdown: (items, bonus) => `The first circular covers ${items} and pays a ${bonus} completion bonus.`,
    noPurchases: 'No purchases',
    netChange: value => `${value} from start`,
    incomeGrowth: value => `Income growth ${value}`,
    expenseBreakdown: (purchases, penalties) => `Purchases ${purchases} · penalties ${penalties}`,
    goalShift: shift => `Shift ${shift}`,
    goalUnreached: 'Not enough credits in this period',
    unpaid: amount => `Other expenses left unpaid: ${amount}.`,
    select: 'Select',
    selectGoal: name => `Set ${name} as the purchase goal`,
    noResults: 'No matching equipment.',
  },
};

function createDashboardLocalizer() {
  const entries = [
    ...Array.from(document.querySelectorAll('[data-text]'), node => ({
      node, key: node.dataset.text, ukrainian: node.textContent,
    })),
    ...Array.from(document.querySelectorAll('[data-label]'), node => ({
      node, key: node.dataset.label, ukrainian: node.getAttribute('aria-label'), attribute: 'aria-label',
    })),
    ...Array.from(document.querySelectorAll('[data-placeholder]'), node => ({
      node, key: node.dataset.placeholder, ukrainian: node.placeholder, attribute: 'placeholder',
    })),
  ];

  return language => {
    document.documentElement.lang = language;
    for (const { node, key, ukrainian, attribute } of entries) {
      const value = language === 'en' ? englishLabels[key] : ukrainian;
      if (attribute) node.setAttribute(attribute, value);
      else node.textContent = value;
    }
    return dashboardMessages[language];
  };
}
