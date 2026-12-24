'use strict';

/**
 * Tests for explanation_worker/src/domainData.js: turns a session's stored
 * gameResults into the per-domain answer data the AI explanation receives.
 * Only counts and simple measures leave: no names, IDs, ages or dates.
 */

const test = require('node:test');
const assert = require('node:assert/strict');

let data;
test.before(async () => {
  data = await import('../../explanation_worker/src/domainData.js');
});

const FACTS = {
  overall: 'moderate',
  reliability: 'caution',
  domains: {literacy: 'low', numeracy: 'inconclusive', attention: 'moderate'},
};

function trial(round, item, kind, chosen, target, ms, early = false) {
  return {round, item, kind, target, chosen, correct: chosen === target,
    responseTimeMs: ms, early, errorType: chosen && chosen !== target ? 'other' : null};
}

// A tap-target literacy result: 6 scored items, 2 repeats, 1 practice.
const LITERACY = {
  resultId: 'r-lit', sessionId: 's1', childId: 'c1', userId: 'u1',
  domain: 'literacy', gameType: 'tap_letter', completed: true,
  totalQuestions: 6, correctAnswers: 4, incorrectAnswers: 1,
  averageResponseTimeMs: 2600, missedPrompts: 1, inactivityCount: 1,
  repeatedErrors: 1, randomResponseFlag: false,
  createdAt: '2026-12-22T05:20:00Z',
  gameDesign: 'tap_target_v1',
  trials: [
    trial('letters', 'p1', 'practice', 'a', 'a', 900),
    trial('letters', 'i1', 'scored', 'b', 'b', 1200),
    trial('letters', 'i2', 'scored', 'd', 'b', 6200), // wrong, slow
    trial('letters', 'i3', 'scored', 'm', 'm', 0, true), // early
    trial('letters', 'i3', 'repeat', 'n', 'm', 1500), // differs from first
    trial('words', 'w1', 'scored', 'zebra', 'zebra', 5000), // slow (exactly 5 s)
    trial('words', 'w2', 'scored', null, 'quilt', 0), // skipped
    trial('words', 'w3', 'scored', 'hat', 'hat', 2600),
    trial('words', 'w3', 'repeat', 'hat', 'hat', 1100), // same as first
  ],
};

function gng(picture, tapped, ms) {
  return {picture, tapped, reactionTimeMs: tapped ? ms : null};
}

// Go/no-go v1: 4 stars, 2 no-go in each half.
const ATTENTION = {
  resultId: 'r-att', sessionId: 's1', childId: 'c1', userId: 'u1',
  domain: 'attention', gameType: 'go_no_go', completed: true,
  totalQuestions: 12, correctAnswers: 8, incorrectAnswers: 2,
  averageResponseTimeMs: 520, missedPrompts: 2, inactivityCount: 0,
  repeatedErrors: 0, randomResponseFlag: false,
  createdAt: '2026-12-22T05:28:00Z',
  gameDesign: 'go_no_go_v1', hits: 6, missedStars: 2, noGoTaps: 2, fastTaps: 1,
  trials: [
    gng('star', true, 400), gng('star', true, 180), gng('moon', true, 300),
    gng('star', true, 500), gng('cloud', false), gng('star', false),
    gng('star', true, 600), gng('moon', false), gng('star', true, 700),
    gng('cloud', true, 450), gng('star', false), gng('star', true, 740),
  ],
};

test('literacy: counts and timings from the stored trials', () => {
  const d = data.buildDomainData(FACTS, [LITERACY]).literacy;
  assert.deepEqual(d, {
    indicator: 'low',
    completed: true,
    itemsScored: 6,
    correctAnswers: 4,
    incorrectAnswers: 1,
    skipped: 1,
    slowAnswers: 2,
    slowAnswerSeconds: 5,
    longPauses: 1,
    averageSeconds: 3,
    medianSeconds: 2.6,
    answersBeforePromptEnded: 1,
    repeatedPairs: 2,
    repeatedPairsAnsweredDifferently: 1,
  });
});

test('attention: stars, moons and clouds, fast taps and the two halves', () => {
  const d = data.buildDomainData(FACTS, [ATTENTION]).attention;
  assert.deepEqual(d, {
    indicator: 'moderate',
    completed: true,
    starsShown: 8,
    starsTapped: 6,
    starsMissed: 2,
    moonsAndCloudsShown: 4,
    moonsAndCloudsTapped: 2,
    fastTapsOnAnyPicture: 1,
    fastTapLimitSeconds: 0.2,
    longPauses: 0,
    averageSeconds: 0.5,
    medianSeconds: 0.6,
    firstHalfAverageSeconds: 0.4,
    secondHalfAverageSeconds: 0.7,
  });
});

test('a domain with no saved result is described as not completed only', () => {
  const d = data.buildDomainData(FACTS, [LITERACY, ATTENTION]).numeracy;
  assert.deepEqual(d, {indicator: 'inconclusive', completed: false});
});

test('the reliability and overall indicator come from the classification', () => {
  const all = data.buildDomainData(FACTS, []);
  assert.equal(all.reliability, 'caution');
  assert.equal(all.overall, 'moderate');
  assert.deepEqual(Object.keys(all), ['reliability', 'overall', 'literacy', 'numeracy', 'attention']);
});

test('the newest result for a domain is used, as in the app', () => {
  const older = {...ATTENTION, createdAt: '2026-12-22T05:00:00Z', hits: 0,
    trials: ATTENTION.trials.map((t) => ({...t, tapped: false, reactionTimeMs: null}))};
  const d = data.buildDomainData(FACTS, [ATTENTION, older]).attention;
  assert.equal(d.starsTapped, 6);
  const d2 = data.buildDomainData(FACTS, [older, ATTENTION]).attention;
  assert.equal(d2.starsTapped, 6);
});

test('an older go/no-go result without trials uses its totals only', () => {
  const legacy = {
    domain: 'attention', gameType: 'go_no_go', completed: true,
    totalQuestions: 30, correctAnswers: 24, incorrectAnswers: 3,
    averageResponseTimeMs: 640, missedPrompts: 3, inactivityCount: 1,
  };
  assert.deepEqual(data.buildDomainData(FACTS, [legacy]).attention, {
    indicator: 'moderate',
    completed: true,
    starsShown: 21,
    starsTapped: 18,
    starsMissed: 3,
    moonsAndCloudsShown: 9,
    moonsAndCloudsTapped: 3,
    longPauses: 1,
    averageSeconds: 0.6,
  });
});

test('an older question result without trials uses its totals only', () => {
  const legacy = {
    domain: 'numeracy', gameType: 'number_quiz', completed: true,
    totalQuestions: 10, correctAnswers: 6, incorrectAnswers: 3,
    averageResponseTimeMs: 3480, missedPrompts: 2, inactivityCount: 0,
  };
  assert.deepEqual(data.buildDomainData(FACTS, [legacy]).numeracy, {
    indicator: 'inconclusive',
    completed: true,
    itemsScored: 10,
    correctAnswers: 6,
    incorrectAnswers: 3,
    skipped: 1,
    longPauses: 0,
    averageSeconds: 3.5,
  });
});

test('fast taps are counted on ANY picture: stars, moons and clouds together', () => {
  const fast = {
    ...ATTENTION,
    trials: [gng('star', true, 150), gng('moon', true, 120), gng('cloud', true, 190), gng('star', true, 600)],
  };
  assert.equal(data.buildDomainData(FACTS, [fast]).attention.fastTapsOnAnyPicture, 3);
});

test('the field names say what they mean (22 Dec 2026, run 3)', () => {
  const d = data.buildDomainData(FACTS, [LITERACY, ATTENTION]);
  for (const old of ['correct', 'incorrect']) assert.equal(old in d.literacy, false, old);
  assert.equal('tapsFasterThanLimit' in d.attention, false);
});

test('an unfinished saved result says completed: false', () => {
  const d = data.buildDomainData(FACTS, [{...LITERACY, completed: false}]).literacy;
  assert.equal(d.completed, false);
});

test('no answers after the prompt: timings are left out, not 0', () => {
  const skippedAll = {...LITERACY, trials: LITERACY.trials.map((t) =>
    (t.kind === 'practice' ? t : {...t, chosen: null, correct: false, responseTimeMs: 0}))};
  const d = data.buildDomainData(FACTS, [skippedAll]).literacy;
  assert.equal(d.skipped, 6);
  assert.equal('averageSeconds' in d, false);
  assert.equal('medianSeconds' in d, false);
});

test('a go/no-go half without any tapped star leaves that half out', () => {
  const t = ATTENTION.trials.map((x, i) => (i >= 6 ? {...x, tapped: false, reactionTimeMs: null} : x));
  const d = data.buildDomainData(FACTS, [{...ATTENTION, trials: t}]).attention;
  assert.equal(d.firstHalfAverageSeconds, 0.4);
  assert.equal('secondHalfAverageSeconds' in d, false);
});

test('nothing identifying is ever in the output', () => {
  const text = JSON.stringify(data.buildDomainData(FACTS, [LITERACY, ATTENTION]));
  for (const banned of ['r-lit', 'r-att', 's1', 'c1', 'u1', '2026', 'tap_letter', 'zebra', 'quilt']) {
    assert.equal(text.includes(banned), false, banned);
  }
});

test('malformed stored values are ignored instead of crashing', () => {
  const broken = {domain: 'literacy', completed: true, totalQuestions: 'x',
    gameDesign: 'tap_target_v1', trials: [null, 5, {kind: 'scored'}]};
  const d = data.buildDomainData(FACTS, [broken, null, 'x']).literacy;
  assert.equal(d.completed, true);
  assert.equal(d.itemsScored, 1);
});

test('numbersIn lists every number in a domain object', () => {
  assert.deepEqual(
    [...data.numbersIn({indicator: 'low', completed: true, a: 3, b: 0.5, c: 12})].sort((x, y) => x - y),
    [0.5, 3, 12],
  );
});
