'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  isSafe,
  findForbiddenPhrases,
  normalise,
} = require('../../functions/safety/safetyFilter');

// AGENTS.md Hard Rule 4, verbatim.
const AGENTS_PHRASES = [
  'diagnosed',
  'confirmed disorder',
  'has dyslexia',
  'has dyscalculia',
  'has ADHD',
  'ADHD confirmed',
  'dyslexia detected',
  'dyscalculia detected',
  'disorder identified',
  'learning disability confirmed',
  'learning disability detected',
  'clinical diagnosis',
  'confirmed learning disability',
];

test('blocks every phrase listed in AGENTS.md Hard Rule 4', () => {
  for (const phrase of AGENTS_PHRASES) {
    assert.equal(isSafe(`The result: ${phrase}.`), false, phrase);
  }
});

test('blocking is case-insensitive', () => {
  assert.equal(isSafe('HAS DYSLEXIA'), false);
  assert.equal(isSafe('Has ADHD'), false);
});

test('blocks the stricter single terms shared with the Dart service', () => {
  for (const term of ['diagnostic', 'detect', 'confirm', 'disorder', 'adhd']) {
    assert.equal(isSafe(`This is about ${term} things.`), false, term);
  }
});

test('allows the safe phrase "not a diagnosis"', () => {
  assert.equal(isSafe('This is a screening indicator. It is not a diagnosis.'), true);
  assert.equal(isSafe('IT IS NOT  A   DIAGNOSIS'), true);
});

test('"not a diagnosis" does not excuse other forbidden wording', () => {
  assert.equal(isSafe('This is not a diagnosis, but the child has dyslexia.'), false);
  assert.equal(isSafe('Not a diagnosis. ADHD confirmed.'), false);
  assert.equal(isSafe('not a diagnosisdiagnosed'), false);
});

test('blocks disguised wording (full-width and invisible characters)', () => {
  assert.equal(isSafe('\uFF21\uFF24\uFF28\uFF24'), false); // full-width "ADHD"
  assert.equal(isSafe('dysl\u200Bexia'), false); // zero-width space
  assert.equal(isSafe('has\u00A0dyslexia'), false); // non-breaking space
});

test('blocks forbidden Bahasa Melayu wording and allows "bukan diagnosis"', () => {
  assert.equal(isSafe('Anak anda menghidap disleksia.'), false);
  assert.equal(isSafe('Keputusan ini disahkan oleh ujian.'), false);
  assert.equal(isSafe('Ia bukan diagnosis dan hanyalah petunjuk awal.'), true);
});

test('blocks forbidden Mandarin wording and allows 并非诊断', () => {
  assert.equal(isSafe('孩子被确诊患有阅读障碍。'), false);
  assert.equal(isSafe('这是多动症的表现。'), false);
  assert.equal(isSafe('诊 断 结果'), false); // spaced-out evasion
  assert.equal(isSafe('此结果仅为初步筛查指标，并非诊断。'), true);
});

test('fails closed on empty or non-string input', () => {
  for (const value of ['', '   ', null, undefined, 42, {}, []]) {
    assert.equal(isSafe(value), false);
  }
});

test('allows normal non-diagnostic wording', () => {
  assert.equal(
    isSafe('Completed activities currently show low learning-related indicators.'),
    true
  );
});

test('findForbiddenPhrases reports what was matched (for logging)', () => {
  const hits = findForbiddenPhrases('ADHD confirmed after the test.');
  assert.ok(hits.includes('adhd confirmed'));
  assert.ok(hits.includes('adhd'));
  assert.deepEqual(findForbiddenPhrases('A calm, safe sentence.'), []);
  assert.deepEqual(findForbiddenPhrases(null), []);
});

test('normalise folds case, width, invisible characters and whitespace', () => {
  assert.equal(normalise('  Ｈas\u200B   DYSLEXIA '), 'has dyslexia');
});
