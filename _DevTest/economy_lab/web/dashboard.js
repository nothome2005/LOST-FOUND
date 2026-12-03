'use strict';

const byId = id => document.getElementById(id);
let integer;
let compact;
let percent;
let timeUnits;
let copy;
const credit = value => `${integer.format(value)} CR`;
const data = window.BALANCE_DATA;
const language = byId('language');
const applyLanguage = createDashboardLocalizer();
const refreshDashboard = data ? startDashboard(data) : showMissingData;

language.addEventListener('change', refreshLanguage);
refreshLanguage();

function refreshLanguage() {
  copy = applyLanguage(language.value);
  const locale = language.value === 'en' ? 'en-US' : 'uk-UA';
  integer = new Intl.NumberFormat(locale);
  compact = new Intl.NumberFormat(locale, { notation: 'compact', maximumFractionDigits: 1 });
  percent = new Intl.NumberFormat(locale, { style: 'percent', maximumFractionDigits: 2 });
  timeUnits = ['hour', 'minute', 'second'].map(unit => new Intl.NumberFormat(locale, { style: 'unit', unit }));
  refreshDashboard();
}

function showMissingData() {
  byId('error').textContent = copy.missingData;
  byId('error').hidden = false;
  for (const button of document.querySelectorAll('[data-panel]')) {
    if (button.dataset.panel !== 'model') {
      button.disabled = true;
      byId(button.dataset.panel).hidden = true;
    }
  }
}

const panelButtons = document.querySelectorAll('[data-panel]');
for (const button of panelButtons) button.addEventListener('click', () => showPanel(button.dataset.panel));

function showPanel(id) {
  for (const button of panelButtons) {
    const active = button.dataset.panel === id;
    button.setAttribute('aria-pressed', String(active));
    byId(button.dataset.panel).hidden = !active;
  }
}

function startDashboard(snapshot) {
  const form = byId('scenario');
  const fields = form.elements;
  const goal = fields.namedItem('goal');
  const recycleItem = fields.namedItem('recycleItem');
  const catalog = new Map(snapshot.equipment.map(item => [item.id, item]));
  const finds = new Map(snapshot.items.map(item => [item.id, item]));
  const canvas = byId('chart');
  const circular = snapshot.starterCircular;
  const directiveTarget = circular.items.reduce((sum, item) => sum + item.count, 0);
  let chart;

  const defaults = {
    archiveCredit: snapshot.archiveCredit,
    confiscationCredit: directiveTarget ? Math.round((circular.total - circular.bonus) / directiveTarget) : 0,
    directiveBonus: circular.bonus,
    directiveTarget: Math.max(1, directiveTarget),
  };
  for (const [name, value] of Object.entries(defaults)) fields.namedItem(name).defaultValue = String(value);

  goal.add(new Option('', ''));
  for (const item of snapshot.equipment) {
    const defaultGoal = item.id === 'vacuum';
    goal.add(new Option(item.name, item.id, defaultGoal, defaultGoal));
  }
  for (const item of snapshot.items) {
    const defaultFind = item.id === 'water_bottle';
    recycleItem.add(new Option(item.name, item.id, defaultFind, defaultFind));
  }

  function update() {
    const number = name => readNumber(fields.namedItem(name));
    const scenario = {
      hangarBags: number('hangarBags'),
      planeBags: number('planeBags'),
      hangarSeconds: number('hangarSeconds'),
      rampSeconds: number('rampSeconds'),
      manualSeconds: number('manualSeconds'),
      equippedSeconds: number('equippedSeconds'),
      archiveCredit: number('archiveCredit'),
      step: number('step'),
      rateWindow: number('rateWindow'),
      mistakes: number('mistakes'),
      recycled: number('recycled'),
      confiscated: number('confiscated'),
      confiscationCredit: number('confiscationCredit'),
      directiveTarget: number('directiveTarget'),
      directiveBonus: number('directiveBonus'),
      recycleCredit: finds.get(recycleItem.value)?.credit ?? 0,
      goals: goal.value ? [goal.value] : [],
    };

    let result;
    try {
      result = economySimulation.simulate(snapshot, scenario);
    } catch (error) {
      console.error(error);
      byId('error').textContent = copy.forecastError;
      byId('error').hidden = false;
      return;
    }
    byId('error').hidden = true;
    const baseline = economySimulation.simulate(snapshot, { ...scenario, goals: [] });
    const timing = economySimulation.estimateTiming(result, scenario);
    const saved = timing.manualFinish - timing.finish;
    byId('finish-time').textContent = duration(timing.finish);
    byId('manual-time').textContent = duration(timing.manualFinish);
    byId('time-delta').textContent = duration(Math.abs(saved));
    byId('time-delta-label').textContent = saved === 0 ? copy.sameTime : saved > 0 ? copy.timeSaved : copy.extraTime;
    byId('ramp-time').textContent = duration(timing.ramp);
    byId('goal-time').textContent = timing.goal === null ? '—' : duration(timing.goal);
    byId('throughput').textContent = copy.bagsPerHour(integer.format(Math.round(scenario.planeBags * 3600 / (timing.finish - timing.ramp))));
    const net = result.balance - snapshot.startingBalance;
    const { goalBag } = result;

    showCredit('balance', result.balance);
    showCredit('earned', result.earned);
    showCredit('spent', result.purchaseCost + result.penalties);
    byId('net').textContent = copy.netChange(`${net >= 0 ? '+' : '−'}${credit(Math.abs(net))}`);
    byId('volume').textContent = copy.volume(integer.format(result.total));
    byId('purchases').textContent = copy.expenseBreakdown(credit(result.purchaseCost), credit(result.penalties));
    byId('goal-bag').textContent = goalBag === null ? '—' : goalBag === 0 ? copy.goalAtRamp : copy.goalBag(integer.format(goalBag));
    if (goalBag === null) {
      byId('goal-status').textContent = goal.value ? copy.goalUnreached : copy.noPurchases;
    } else {
      const completion = (goalBag - scenario.hangarBags) / scenario.planeBags;
      byId('goal-status').textContent = copy.planeProgress(percent.format(completion));
    }
    byId('route-cost').textContent = goal.value ? credit(result.routeCost) : '—';
    byId('route').replaceChildren(...result.route.map(item => element('li', '', element('span', item.name), element('span', credit(item.price)))));
    byId('ramp-mark').textContent = copy.rampMark(integer.format(scenario.hangarBags));
    byId('final-mark').textContent = copy.finalMark(percent.format(1));
    byId('ledger-rows').replaceChildren(...result.stages.map(stage => stageRow(stage, scenario.planeBags, timing, catalog)));

    for (const button of byId('catalog-rows').querySelectorAll('button')) {
      button.setAttribute('aria-pressed', String(button.value === goal.value));
    }
    chart = { ramp: scenario.hangarBags, result, baseline };
    drawChart(canvas, chart);
  }

  function renderCatalog() {
    const query = byId('catalog-search').value.trim().toLowerCase();
    const products = snapshot.equipment.filter(item => `${item.name} ${item.category}`.toLowerCase().includes(query));
    const rows = products.map(item => {
      const button = element('button', copy.select);
      button.type = 'button';
      button.value = item.id;
      button.className = 'choose';
      button.setAttribute('aria-label', copy.selectGoal(item.name));
      button.setAttribute('aria-pressed', String(item.id === goal.value));
      const prerequisites = item.requires.map(id => catalog.get(id)?.name ?? id).join(', ');
      const price = element('td', credit(item.price));
      price.className = 'number';
      return element('tr', '', element('td', item.name), price, element('td', prerequisites || '—'), element('td', '', button));
    });
    if (!rows.length) {
      const cell = element('td', copy.noResults);
      cell.colSpan = 4;
      rows.push(element('tr', '', cell));
    }
    byId('catalog-rows').replaceChildren(...rows);
  }

  form.addEventListener('input', update);
  form.addEventListener('change', event => {
    if (event.target.type === 'number') event.target.value = readNumber(event.target);
  });
  form.addEventListener('submit', event => event.preventDefault());
  form.addEventListener('reset', () => requestAnimationFrame(update));
  byId('catalog-search').addEventListener('input', renderCatalog);
  byId('catalog-rows').addEventListener('click', event => {
    const button = event.target.closest('button');
    if (!button) return;
    goal.value = button.value;
    update();
    showPanel('workspace');
    goal.focus();
  });
  new ResizeObserver(() => drawChart(canvas, chart)).observe(canvas);

  return () => {
    byId('start-rate').textContent = credit(snapshot.startingBalance);
    byId('archive-rate').textContent = credit(snapshot.archiveCredit);
    byId('penalty-rate').textContent = credit(snapshot.sortingPenalty);
    const circularItems = circular.items.map(item => `${item.name} (${integer.format(item.count)} × ${credit(item.credit)})`);
    byId('circular-breakdown').textContent = copy.circularBreakdown(circularItems.join(', '), credit(circular.bonus));
    byId('circular-breakdown').hidden = false;

    goal.options[0].text = copy.noPurchases;
    for (const option of recycleItem.options) {
      const item = finds.get(option.value);
      option.text = `${item.name} · ${credit(item.credit)}`;
    }
    renderCatalog();
    update();
  };
}

function readNumber(input) {
  const value = Number.isFinite(input.valueAsNumber) ? input.valueAsNumber : Number(input.defaultValue);
  return Math.max(Number(input.min), Math.min(Number(input.max), Math.round(value)));
}

function showCredit(id, value) {
  const node = byId(id);
  node.textContent = value >= 100000 ? `${compact.format(value)} CR` : credit(value);
  node.title = credit(value);
}

function element(tag, content, ...children) {
  const node = document.createElement(tag);
  if (content) node.textContent = content;
  node.append(...children);
  return node;
}

function duration(seconds) {
  const values = [Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60, seconds % 60];
  return values.flatMap((value, index) => value > 0 ? [timeUnits[index].format(value)] : []).join(' ')
    || timeUnits[2].format(0);
}

function stageRow(stage, planeBags, timing, catalog) {
  const processed = element('td', integer.format(stage.processed));
  const milestone = stage.ramp ? copy.ramp : stage.final ? copy.final : '';
  if (milestone) processed.append(element('small', milestone));
  const unloaded = element('td', `${integer.format(stage.unloaded)} · ${percent.format(stage.unloaded / planeBags)}`);
  const remaining = element('td', integer.format(stage.remaining));
  const income = element('td', credit(stage.income));
  const penalties = element('td', credit(stage.penalties));
  const orders = element('td', stage.purchases.map(id => catalog.get(id).name).join(', ') || '—');
  const balance = element('td', credit(stage.balance));
  const elapsed = element('td', duration(timing.atBag(stage.processed)));
  for (const cell of [processed, elapsed, unloaded, remaining, income, penalties, balance]) cell.classList.add('number');
  if (stage.purchases.length) orders.classList.add('purchase');
  balance.classList.add('positive');
  const row = element('tr', '', processed, elapsed, unloaded, remaining, income, penalties, orders, balance);
  if (milestone) row.classList.add('milestone-row');
  return row;
}

function drawChart(canvas, chart) {
  if (!chart) return;
  const { width, height } = canvas.getBoundingClientRect();
  if (!width || !height) return;
  const dpi = window.devicePixelRatio || 1;
  canvas.width = Math.round(width * dpi);
  canvas.height = Math.round(height * dpi);
  const ctx = canvas.getContext('2d');
  ctx.scale(dpi, dpi);

  const { ramp, result, baseline } = chart;
  const actual = result.points.map(point => point.balance);
  const reference = baseline.points.map(point => point.balance);
  const peak = Math.max(4, ...actual, ...reference);
  const unit = 10 ** Math.floor(Math.log10(peak / 4));
  const step = Math.ceil(peak / (4 * unit)) * unit;
  const styles = getComputedStyle(canvas);
  const color = property => styles.getPropertyValue(property).trim();
  const left = 66;
  const top = 26;
  const right = width - 12;
  const bottom = height - 31;
  const x = index => left + (right - left) * index / result.total;
  const y = value => bottom - (bottom - top) * value / (step * 4);

  ctx.font = `12px ${color('--mono')}`;
  ctx.fillStyle = color('--muted');
  ctx.strokeStyle = color('--line');
  ctx.textAlign = 'right';
  ctx.textBaseline = 'middle';
  for (let tick = 0; tick <= 4; tick++) {
    const value = tick * step;
    ctx.fillText(compact.format(value), left - 9, y(value), left - 10);
    ctx.beginPath();
    ctx.moveTo(left, y(value));
    ctx.lineTo(right, y(value));
    ctx.stroke();
  }

  ctx.textAlign = 'center';
  const targetStep = result.total / (width < 480 ? 4 : 8);
  const tickUnit = Math.max(1, 10 ** Math.floor(Math.log10(targetStep)));
  const labelStep = Math.ceil(targetStep / tickUnit) * tickUnit;
  for (let bag = 0; bag < result.total; bag += labelStep) {
    if (bag === 0 || right - x(bag) >= 40) {
      ctx.fillText(compact.format(bag), x(bag), bottom + 17);
    }
  }
  ctx.textAlign = 'right';
  ctx.fillText(integer.format(result.total), right, bottom + 17);

  for (const mark of [ramp, result.total]) {
    ctx.beginPath();
    ctx.setLineDash([4, 4]);
    ctx.strokeStyle = color('--milestone');
    ctx.moveTo(x(mark), top);
    ctx.lineTo(x(mark), bottom);
    ctx.stroke();
  }
  ctx.setLineDash([]);

  const fill = ctx.createLinearGradient(0, top, 0, bottom);
  fill.addColorStop(0, color('--chart-fill'));
  fill.addColorStop(1, 'transparent');
  trace(actual);
  ctx.lineTo(right, bottom);
  ctx.lineTo(left, bottom);
  ctx.closePath();
  ctx.fillStyle = fill;
  ctx.fill();

  trace(reference);
  ctx.setLineDash([5, 5]);
  ctx.strokeStyle = color('--reference');
  ctx.lineWidth = 2;
  ctx.stroke();
  trace(actual);
  ctx.setLineDash([]);
  ctx.strokeStyle = color('--accent');
  ctx.lineWidth = 2.5;
  ctx.lineJoin = 'round';
  ctx.stroke();

  ctx.fillStyle = color('--purchase');
  for (const point of result.points) {
    if (!point.purchases.length) continue;
    ctx.beginPath();
    ctx.arc(x(point.processed), y(point.balance), 4, 0, Math.PI * 2);
    ctx.fill();
  }

  ctx.fillStyle = color('--accent');
  ctx.textAlign = 'right';
  ctx.fillText(copy.final, right, 10);
  const rampX = x(ramp);
  if (right - rampX > ctx.measureText(copy.ramp).width + ctx.measureText(copy.final).width + 12) {
    ctx.textAlign = 'left';
    ctx.fillText(copy.ramp, rampX + 5, 10);
  }

  function trace(values) {
    ctx.beginPath();
    ctx.moveTo(x(0), y(values[0]));
    for (let index = 1; index < values.length; index++) ctx.lineTo(x(index), y(values[index]));
  }
}
