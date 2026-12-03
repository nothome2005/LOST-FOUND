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
    const total = scenario.hangarBags + scenario.planeBags;
    const points = [];
    const stages = [];
    let balance = data.startingBalance;
    let earned = 0;
    let penalties = 0;
    let purchaseCost = 0;
    let nextPurchase = 0;
    let goalBag = null;
    let stageIncome = 0;
    let stagePenalties = 0;
    let stagePurchases = [];

    for (let processed = 0; processed <= total; processed++) {
      const ramp = processed === scenario.hangarBags;
      const unloaded = Math.max(0, processed - scenario.hangarBags);
      let income = 0;
      let penalty = 0;
      if (processed > 0) {
        const previousConfiscations = rateTotal(processed - 1, scenario.confiscated, scenario.rateWindow);
        const confiscations = rateTotal(processed, scenario.confiscated, scenario.rateWindow);
        const bonus = previousConfiscations < scenario.directiveTarget && confiscations >= scenario.directiveTarget
          ? scenario.directiveBonus : 0;
        const recycled = rateForBag(processed, scenario.recycled, scenario.rateWindow);
        const mistakes = rateForBag(processed, scenario.mistakes, scenario.rateWindow);
        income = scenario.archiveCredit + recycled * scenario.recycleCredit
          + (confiscations - previousConfiscations) * scenario.confiscationCredit + bonus;
        penalty = Math.min(balance + income, mistakes * data.sortingPenalty);
      }
      balance += income;
      balance -= penalty;
      const purchases = [];

      while (processed >= scenario.hangarBags && nextPurchase < route.length && balance >= route[nextPurchase].price) {
        const item = route[nextPurchase++];
        purchases.push(item.id);
        purchaseCost += item.price;
        balance -= item.price;
        if (nextPurchase === route.length) goalBag = processed;
      }

      points.push({ processed, income, penalties: penalty, purchases, balance });
      earned += income;
      penalties += penalty;
      stageIncome += income;
      stagePenalties += penalty;
      stagePurchases.push(...purchases);

      const phaseBags = processed < scenario.hangarBags ? processed : unloaded;
      if (ramp || processed === total || phaseBags % scenario.step === 0) {
        stages.push({
          processed, unloaded, remaining: scenario.planeBags - unloaded, ramp,
          final: processed === total, income: stageIncome, penalties: stagePenalties,
          purchases: stagePurchases, balance,
        });
        stageIncome = 0;
        stagePenalties = 0;
        stagePurchases = [];
      }
    }

    return { points, stages, total, balance, earned, penalties, purchaseCost, route, routeCost, goalBag };
  }

  function rateTotal(processed, count, rateWindow) {
    return Math.floor(processed * count / rateWindow);
  }

  function rateForBag(processed, count, rateWindow) {
    return rateTotal(processed, count, rateWindow) - rateTotal(processed - 1, count, rateWindow);
  }

  function estimateTiming(result, scenario) {
    const { hangarBags, planeBags, hangarSeconds, rampSeconds, manualSeconds, equippedSeconds } = scenario;
    const ramp = hangarBags * hangarSeconds + rampSeconds;
    const manualPlaneBags = result.goalBag === null ? planeBags : result.goalBag - hangarBags;
    const atBag = processed => {
      if (processed < hangarBags) return processed * hangarSeconds;
      const cargo = processed - hangarBags;
      return ramp + Math.min(cargo, manualPlaneBags) * manualSeconds
        + Math.max(0, cargo - manualPlaneBags) * equippedSeconds;
    };
    return {
      atBag, ramp, goal: result.goalBag === null ? null : atBag(result.goalBag),
      finish: atBag(result.total), manualFinish: ramp + planeBags * manualSeconds,
    };
  }

  return { simulate, estimateTiming };
})();

if (typeof module !== 'undefined') module.exports = economySimulation;
