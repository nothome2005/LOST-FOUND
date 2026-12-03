const assert = require('node:assert/strict');
const test = require('node:test');
const { simulate, estimateTiming } = require('./simulation.js');

const data = {
  startingBalance: 50,
  sortingPenalty: 10,
  equipment: [
    { id: 'belt', price: 80, requires: [] },
    { id: 'carrier', price: 30, requires: [] },
    { id: 'vacuum', price: 90, requires: ['belt', 'carrier'] },
  ],
};
const defaults = {
  hangarBags: 2, planeBags: 8, archiveCredit: 24, step: 3,
  rateWindow: 10, recycled: 0, recycleCredit: 0, confiscated: 0, confiscationCredit: 0,
  mistakes: 0, directiveTarget: 2, directiveBonus: 0, goals: [],
};

test('opens the store at the ramp and buys prerequisites on the exact affordable bag', () => {
  const result = simulate(data, { ...defaults, goals: ['vacuum', 'belt'] });
  assert.deepEqual(result.points.filter(point => point.purchases.length).map(point => [point.processed, point.purchases]), [
    [2, ['belt']], [3, ['carrier']], [7, ['vacuum']],
  ]);
  assert.equal(result.goalBag, 7);
  assert.equal(result.balance, 90);
  assert.equal(result.routeCost, 200);
  assert.deepEqual(result.stages.map(stage => [stage.processed, stage.remaining]), [[0, 8], [2, 8], [5, 5], [8, 2], [10, 0]]);
  assert.deepEqual(result.stages[2].purchases, ['carrier']);
  const baseline = simulate(data, defaults);
  assert.equal(baseline.balance, 290);
  assert.equal(simulate(data, { ...defaults, step: 1, goals: ['vacuum'] }).goalBag, result.goalBag);
});

test('distributes sorting events across bags and pays the directive bonus once', () => {
  const result = simulate(data, {
    ...defaults, hangarBags: 0, planeBags: 4, archiveCredit: 10, rateWindow: 2,
    recycled: 1, recycleCredit: 7, confiscated: 1, confiscationCredit: 20, mistakes: 1, directiveBonus: 150,
  });
  assert.deepEqual(result.points.map(point => point.income), [0, 10, 37, 10, 187]);
  assert.deepEqual(result.stages.map(stage => stage.income), [0, 57, 187]);
  assert.equal(result.earned, 244);
  assert.equal(result.penalties, 20);
  assert.equal(result.balance, 274);
});

test('clips penalties at zero and stops purchases at the end of the cargo', () => {
  const result = simulate(data, {
    ...defaults, hangarBags: 0, planeBags: 3, archiveCredit: 0,
    rateWindow: 1, mistakes: 10, goals: ['vacuum'],
  });
  assert.equal(result.points[1].penalties, 50);
  assert.equal(result.points[2].penalties, 0);
  assert.equal(result.stages.at(-1).remaining, 0);
  assert.equal(result.goalBag, null);
  assert.equal(result.balance, 0);
});

test('can spend starting credits at the ramp before unloading the first plane bag', () => {
  const result = simulate(data, { ...defaults, hangarBags: 0, goals: ['carrier'] });
  assert.equal(result.goalBag, 0);
  assert.equal(result.points[0].balance, 20);
  assert.deepEqual(result.stages[0].purchases, ['carrier']);
});

test('applies equipment pace after the purchase and includes ramp wait in elapsed time', () => {
  const result = simulate(data, { ...defaults, goals: ['vacuum'] });
  const timing = estimateTiming(result, {
    hangarBags: 2, planeBags: 8, hangarSeconds: 60, rampSeconds: 15,
    manualSeconds: 40, equippedSeconds: 20,
  });
  assert.deepEqual([timing.ramp, timing.goal, timing.finish, timing.manualFinish], [135, 335, 395, 455]);
  assert.deepEqual([0, 1, 2, 5, 10].map(timing.atBag), [0, 60, 135, 255, 395]);
});

test('keeps the manual pace if the goal is unaffordable and can start equipped at an empty hangar', () => {
  const scenario = { ...defaults, hangarBags: 0, planeBags: 1, archiveCredit: 0 };
  const timingInputs = { ...scenario, hangarSeconds: 60, rampSeconds: 12, manualSeconds: 40, equippedSeconds: 20 };
  const missed = estimateTiming(simulate(data, { ...scenario, goals: ['vacuum'] }), timingInputs);
  assert.deepEqual([missed.goal, missed.finish, missed.manualFinish], [null, 52, 52]);
  const reached = estimateTiming(simulate(data, { ...scenario, goals: ['carrier'] }), timingInputs);
  assert.deepEqual([reached.goal, reached.finish, reached.manualFinish], [12, 32, 52]);
});
