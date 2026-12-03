'use strict';

const economySimulation = (() => {
  function buildRoute(catalog, goals) {
    const route = [];
    const included = new Set();
    const visiting = new Set();

    function add(id) {
      if (included.has(id)) return;
      if (visiting.has(id)) throw new Error(`Circular equipment dependency: ${id}`);
      const item = catalog.get(id);
      if (!item) throw new Error(`Equipment missing from catalog: ${id}`);
      visiting.add(id);
      item.requires.forEach(add);
      visiting.delete(id);
      included.add(id);
      route.push(item);
    }

    goals.forEach(add);
    return route;
  }

  function simulate(data, scenario) {
    const catalog = new Map(data.equipment.map(item => [item.id, item]));
    const route = buildRoute(catalog, scenario.goals);
    const routeCost = route.reduce((sum, item) => sum + item.price, 0);
    const rows = [];
    let balance = data.startingBalance;
    let earned = 0;
    let spending = 0;
    let nextPurchase = 0;
    let goalShift = null;

    for (let shift = 1; shift <= scenario.shifts; shift++) {
      const bags = Math.round(scenario.bags * (1 + scenario.growth / 100) ** (shift - 1));
      const circular = shift === 1 && scenario.starter ? data.starterCircular.total : 0;
      const income = bags * data.archiveCredit + scenario.recycled * scenario.recycleCredit + circular;
      balance += income;
      const penalties = Math.min(balance, scenario.mistakes * data.sortingPenalty);
      balance -= penalties;
      const extraPaid = Math.min(balance, scenario.extraCost);
      const unpaid = scenario.extraCost - extraPaid;
      balance -= extraPaid;
      const purchases = [];
      let purchaseCost = 0;

      while (nextPurchase < route.length && balance >= route[nextPurchase].price) {
        const item = route[nextPurchase++];
        purchases.push(item.id);
        purchaseCost += item.price;
        balance -= item.price;
        if (nextPurchase === route.length) goalShift = shift;
      }

      const expense = penalties + extraPaid + purchaseCost;
      rows.push({ shift, bags, income, penalties, expense, unpaid, purchases, balance });
      earned += income;
      spending += expense;
    }

    return { rows, balance, earned, spending, route, routeCost, goalShift };
  }

  return { simulate };
})();

if (typeof module !== 'undefined') module.exports = economySimulation;
