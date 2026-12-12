'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { isSafe } = require('../../functions/safety/safetyFilter');

const templates = {
  en: require('../../functions/templates/en'),
  ms: require('../../functions/templates/ms'),
  zh: require('../../functions/templates/zh'),
};

const KEYS = ['low', 'moderate', 'high', 'inconclusive', 'caution'];

function allTexts(template) {
  return [
    ...KEYS.map((key) => ['explanation.' + key, template.explanation[key]]),
    ...KEYS.map((key) => ['recommendation.' + key, template.recommendation[key]]),
    ['disclaimer', template.disclaimer],
  ];
}

test('each language declares its own language code', () => {
  for (const [code, template] of Object.entries(templates)) {
    assert.equal(template.language, code);
  }
});

test('every language has every key, as a non-empty string', () => {
  for (const [code, template] of Object.entries(templates)) {
    assert.deepEqual(Object.keys(template.explanation).sort(), [...KEYS].sort(), code);
    assert.deepEqual(Object.keys(template.recommendation).sort(), [...KEYS].sort(), code);
    for (const [name, text] of allTexts(template)) {
      assert.equal(typeof text, 'string', `${code} ${name}`);
      assert.ok(text.trim().length > 0, `${code} ${name} is empty`);
    }
  }
});

test('every template text passes the safety filter', () => {
  for (const [code, template] of Object.entries(templates)) {
    for (const [name, text] of allTexts(template)) {
      assert.equal(isSafe(text), true, `${code} ${name} was blocked`);
    }
  }
});

test('no text is copied between languages (nothing left untranslated)', () => {
  for (const key of KEYS) {
    for (const section of ['explanation', 'recommendation']) {
      const values = Object.values(templates).map((t) => t[section][key]);
      assert.equal(new Set(values).size, 3, `${section}.${key}`);
    }
  }
  const disclaimers = Object.values(templates).map((t) => t.disclaimer);
  assert.equal(new Set(disclaimers).size, 3);
});

test('the five explanations within a language are all different from each other', () => {
  for (const [code, template] of Object.entries(templates)) {
    const values = KEYS.map((key) => template.explanation[key]);
    assert.equal(new Set(values).size, KEYS.length, code);
  }
});

test('explanations stay under 150 words (Latin scripts) / 150 characters (zh)', () => {
  for (const [code, template] of Object.entries(templates)) {
    for (const key of KEYS) {
      const text = template.explanation[key];
      const size = code === 'zh' ? text.length : text.split(/\s+/).length;
      assert.ok(size < 150, `${code} explanation.${key}`);
    }
  }
});

test('locked terminology and spelling are respected', () => {
  for (const [code, template] of Object.entries(templates)) {
    for (const [name, text] of allTexts(template)) {
      const lower = text.toLowerCase();
      assert.ok(!lower.includes('medium'), `${code} ${name} uses "medium"`);
      assert.ok(!lower.includes('counselor'), `${code} ${name} uses US spelling`);
    }
  }
});

test('every disclaimer says the result is preliminary and not a diagnosis', () => {
  assert.match(templates.en.disclaimer, /preliminary screening indicator only/i);
  assert.match(templates.en.disclaimer, /not a diagnosis/i);
  assert.match(templates.ms.disclaimer, /bukan diagnosis/i);
  assert.match(templates.zh.disclaimer, /并非诊断/);
});

test('template objects cannot be modified at runtime', () => {
  assert.ok(Object.isFrozen(templates.en));
  assert.ok(Object.isFrozen(templates.en.explanation));
  assert.ok(Object.isFrozen(templates.zh.recommendation));
});
