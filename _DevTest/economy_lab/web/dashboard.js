'use strict';

const byId = id => document.getElementById(id);
let integer;
let compact;
let percent;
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
  percent = new Intl.NumberFormat(locale, { style: 'percent', signDisplay: 'exceptZero' });
  refreshDashboard();
}

function showMissingData() {
  byId('error').textContent = copy.missingData;
  byId('error').hidden = false;
  for (const id of ['workspace', 'ledger', 'catalog']) byId(id).hidden = true;
}

function startDashboard(snapshot) {
  const form = byId('scenario');
  const fields = form.elements;
  const goal = fields.namedItem('goal');
  const recycleItem = fields.namedItem('recycleItem');
  const catalog = new Map(snapshot.equipment.map(item => [item.id, item]));
  const finds = new Map(snapshot.items.map(item => [item.id, item]));
  const canvas = byId('chart');
  let chart;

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
    const scenario = {
      shifts: readNumber(fields.namedItem('shifts')),
      bags: readNumber(fields.namedItem('bags')),
      growth: readNumber(fields.namedItem('growth')),
      mistakes: readNumber(fields.namedItem('mistakes')),
      recycled: readNumber(fields.namedItem('recycled')),
      extraCost: readNumber(fields.namedItem('extraCost')),
      recycleCredit: finds.get(recycleItem.value)?.credit ?? 0,
      starter: fields.namedItem('starter').checked,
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
    const firstRegular = result.rows[0].income - (scenario.starter ? snapshot.starterCircular.total : 0);
    const lastRegular = result.rows.at(-1).income - (scenario.starter && scenario.shifts === 1 ? snapshot.starterCircular.total : 0);
    const growth = firstRegular > 0 ? percent.format(lastRegular / firstRegular - 1) : '—';
    const net = result.balance - snapshot.startingBalance;
    const penalties = result.rows.reduce((sum, row) => sum + row.penalties, 0);
    const paidOrders = result.route.filter(item => result.rows.some(row => row.purchases.includes(item.id)));
    const unpaid = result.rows.reduce((sum, row) => sum + row.unpaid, 0);

    showCredit('balance', result.balance);
    showCredit('earned', result.earned);
    showCredit('spent', result.spending);
    byId('net').textContent = copy.netChange(`${net >= 0 ? '+' : '−'}${credit(Math.abs(net))}`);
    byId('income-growth').textContent = copy.incomeGrowth(growth);
    const purchaseCost = paidOrders.reduce((sum, item) => sum + item.price, 0);
    byId('purchases').textContent = copy.expenseBreakdown(credit(purchaseCost), credit(penalties));
    byId('goal-shift').textContent = result.goalShift === null ? '—' : copy.goalShift(result.goalShift);
    byId('goal-status').textContent = goal.value ? (result.goalShift === null ? copy.goalUnreached : catalog.get(goal.value).name) : copy.noPurchases;
    byId('route-cost').textContent = goal.value ? credit(result.routeCost) : '—';
    byId('route').replaceChildren(...result.route.map(item => element('li', '', element('span', item.name), element('span', credit(item.price)))));
    byId('unpaid').hidden = unpaid === 0;
    byId('unpaid').textContent = copy.unpaid(credit(unpaid));
    byId('ledger-rows').replaceChildren(...result.rows.map(row => ledgerRow(row, catalog)));

    for (const button of byId('catalog-rows').querySelectorAll('button')) {
      button.setAttribute('aria-pressed', String(button.value === goal.value));
    }
    chart = { start: snapshot.startingBalance, result, baseline };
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
    goal.focus();
  });
  new ResizeObserver(() => drawChart(canvas, chart)).observe(canvas);

  return () => {
    byId('start-rate').textContent = credit(snapshot.startingBalance);
    byId('archive-rate').textContent = credit(snapshot.archiveCredit);
    byId('penalty-rate').textContent = credit(snapshot.sortingPenalty);
    byId('circular-rate').textContent = `+${credit(snapshot.starterCircular.total)}`;
    const circularItems = snapshot.starterCircular.items.map(item => `${item.name} (${item.count} × ${credit(item.credit)})`);
    byId('circular-breakdown').textContent = copy.circularBreakdown(circularItems.join(', '), credit(snapshot.starterCircular.bonus));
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

function ledgerRow(row, catalog) {
  const amounts = [row.shift, row.bags, credit(row.income), credit(row.expense), credit(row.balance)];
  const cells = amounts.map(value => {
    const cell = element('td', String(value));
    cell.className = 'number';
    return cell;
  });
  cells[4].classList.add('positive');
  const orders = element('td', row.purchases.map(id => catalog.get(id).name).join(', ') || '—');
  if (row.purchases.length) orders.classList.add('purchase');
  return element('tr', '', ...cells, orders);
}

function drawChart(canvas, chart) {
  if (!chart) return;
  const { width, height } = canvas.getBoundingClientRect();
  const dpi = window.devicePixelRatio || 1;
  canvas.width = Math.round(width * dpi);
  canvas.height = Math.round(height * dpi);
  const ctx = canvas.getContext('2d');
  ctx.scale(dpi, dpi);

  const { start, result, baseline } = chart;
  const actual = [start, ...result.rows.map(row => row.balance)];
  const reference = [start, ...baseline.rows.map(row => row.balance)];
  const peak = Math.max(4, ...actual, ...reference);
  const unit = 10 ** Math.floor(Math.log10(peak / 4));
  const step = Math.ceil(peak / (4 * unit)) * unit;
  const styles = getComputedStyle(canvas);
  const color = property => styles.getPropertyValue(property).trim();
  const left = 66;
  const top = 16;
  const right = width - 12;
  const bottom = height - 31;
  const x = index => left + (right - left) * index / result.rows.length;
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
  const labelStep = Math.ceil(result.rows.length / (width < 480 ? 5 : 10));
  for (let shift = 0; shift < result.rows.length; shift += labelStep) {
    if (shift === 0 || x(result.rows.length) - x(shift) >= 23) {
      ctx.fillText(String(shift), x(shift), bottom + 17);
    }
  }
  ctx.fillText(String(result.rows.length), x(result.rows.length), bottom + 17);

  const fill = ctx.createLinearGradient(0, top, 0, bottom);
  fill.addColorStop(0, 'rgba(210, 236, 130, 0.24)');
  fill.addColorStop(1, 'rgba(210, 236, 130, 0)');
  trace(actual);
  ctx.lineTo(right, bottom);
  ctx.lineTo(left, bottom);
  ctx.closePath();
  ctx.fillStyle = fill;
  ctx.fill();

  trace(reference);
  ctx.setLineDash([5, 5]);
  ctx.strokeStyle = color('--teal');
  ctx.lineWidth = 2;
  ctx.stroke();
  trace(actual);
  ctx.setLineDash([]);
  ctx.strokeStyle = color('--lime');
  ctx.lineWidth = 2.5;
  ctx.lineJoin = 'round';
  ctx.stroke();

  ctx.fillStyle = color('--amber');
  for (const row of result.rows) {
    if (!row.purchases.length) continue;
    ctx.beginPath();
    ctx.arc(x(row.shift), y(row.balance), 4, 0, Math.PI * 2);
    ctx.fill();
  }

  function trace(values) {
    ctx.beginPath();
    ctx.moveTo(x(0), y(values[0]));
    for (let index = 1; index < values.length; index++) ctx.lineTo(x(index), y(values[index]));
  }
}
