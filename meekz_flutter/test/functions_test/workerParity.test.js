'use strict';

/**
 * Proves the Cloudflare Worker copy of the explanation logic
 * (explanation_worker/src/explain.js) is identical to the original Cloud
 * Function code (functions/index.js). If either copy changes on its own,
 * these tests fail.
 */

const test = require('node:test');
const assert = require('node:assert/strict');

const original = require('../../functions/index')._testing;

let worker;
test.before(async () => {
  worker = await import('../../explanation_worker/src/explain.js');
});

const HELPERS = [
  'pickTemplateKey',
  'buildTemplateResult',
  'parseInput',
  'parseClassification',
  'shouldUseAi',
  'buildMessages',
  'validateAiText',
  'callOpenRouter',
];

const LANGUAGES = ['en', 'ms', 'zh'];
const INDICATORS = ['low', 'moderate', 'high', 'inconclusive'];
const FLAGS = ['valid', 'caution', 'invalid'];
const ALL_CODES = [
  'CHAPTER_3_POINT_BASED_SCORING',
  'ACCURACY_MODERATE',
  'ACCURACY_LOW',
  'ACCURACY_VERY_LOW',
  'CONSISTENCY_LOW',
  'MISSED_PROMPTS_MODERATE',
  'MISSED_PROMPTS_HIGH',
  'TASK_INCOMPLETE',
  'RANDOM_RESPONSE_PATTERN',
  'LONG_INACTIVITY',
  'DOMAIN_NOT_ASSESSED',
  'DOMAIN_INSUFFICIENT_DATA',
  'PARTIAL_SCREENING_RESULT',
  'NOT_A_REAL_CODE',
];

/** Runs fn and returns either its result or the error's code and message. */
function outcome(fn) {
  try {
    return {value: fn()};
  } catch (error) {
    return {error: {code: error.code, message: error.message}};
  }
}

async function asyncOutcome(fn) {
  try {
    return {value: await fn()};
  } catch (error) {
    return {error: {code: error.code, message: error.message}};
  }
}

test('every copied helper has the same source code as the original', () => {
  for (const name of HELPERS) {
    assert.equal(typeof worker[name], 'function', `${name} is exported`);
    const expected = original[name].toString().replaceAll('HttpsError', 'ExplainError');
    assert.equal(worker[name].toString(), expected, `${name} source differs`);
  }
});

test('the AI timeout is the same 6 seconds', () => {
  assert.equal(worker.AI_TIMEOUT_MS, 6000);
  assert.equal(worker.AI_TIMEOUT_MS, original.AI_TIMEOUT_MS);
});

test('template choice and template text are identical for every combination', () => {
  for (const language of LANGUAGES) {
    for (const indicator of INDICATORS) {
      for (const flag of FLAGS) {
        assert.equal(
          worker.pickTemplateKey(indicator, flag),
          original.pickTemplateKey(indicator, flag)
        );
        assert.deepEqual(
          worker.buildTemplateResult(language, indicator, flag),
          original.buildTemplateResult(language, indicator, flag),
          `${language}/${indicator}/${flag}`
        );
      }
    }
  }
});

test('input checks give the same answers and the same errors', () => {
  const inputs = [
    undefined,
    null,
    'text',
    {},
    {classificationId: 'abc'},
    {classificationId: 'abc', language: 'ms'},
    {classificationId: 'abc', language: 'zh'},
    {classificationId: 'abc', language: 'fr'},
    {classificationId: 'a/b'},
    {classificationId: 'x'.repeat(129)},
    {classificationId: 42},
  ];
  for (const input of inputs) {
    assert.deepEqual(
      outcome(() => worker.parseInput(input)),
      outcome(() => original.parseInput(input)),
      JSON.stringify(input)
    );
  }
});

test('stored classifications are read the same way, including bad data', () => {
  const good = {
    sessionId: 's1',
    childId: 'c1',
    literacyIndicator: 'moderate',
    numeracyIndicator: 'low',
    attentionIndicator: 'high',
    overallIndicator: 'high',
    reliabilityFlag: 'caution',
    reasonCodes: ALL_CODES,
  };
  const docs = [
    good,
    {...good, reasonCodes: undefined},
    {...good, reasonCodes: [1, null, 'ACCURACY_LOW']},
    {...good, literacyIndicator: 'medium'},
    {...good, reliabilityFlag: 'unknown'},
    {...good, sessionId: 5},
    {...good, childId: undefined},
  ];
  for (const doc of docs) {
    const w = outcome(() => worker.parseClassification(doc));
    assert.deepEqual(w, outcome(() => original.parseClassification(doc)));
    if (w.value) {
      assert.equal(worker.shouldUseAi(w.value), original.shouldUseAi(w.value));
    }
  }
});

test('the prompt sent to the AI is identical in every language and level', () => {
  for (const language of LANGUAGES) {
    for (const indicator of INDICATORS) {
      for (const flag of FLAGS) {
        const facts = {
          sessionId: 's1',
          childId: 'c1',
          overall: indicator,
          reliability: flag,
          domains: {literacy: indicator, numeracy: 'low', attention: 'moderate'},
          observations: ['Some answers looked rushed or random, which can reduce reliability.'],
        };
        assert.deepEqual(
          worker.buildMessages(facts, language),
          original.buildMessages(facts, language)
        );
      }
    }
  }
});

test('AI text checks accept and reject exactly the same answers', () => {
  const samples = [
    undefined,
    42,
    '',
    '   ',
    'Too short.',
    'The activities show moderate learning-related indicators in reading and attention. Please read them gently.',
    '"The activities show moderate learning-related indicators in reading and attention. Please read them gently."',
    'The activities show moderate learning-related indicators in reading and attention, please read them gently',
    'The activities show **moderate** learning-related indicators in reading and attention. Read gently.',
    'The activities show moderate indicators in reading and attention. See https://example.com for more.',
    'The child was diagnosed with a reading difficulty during these activities today.',
    'This is not a diagnosis, only a gentle early indicator from the completed activities.',
    'Aktiviti menunjukkan petunjuk pembelajaran yang sederhana dalam bacaan dan perhatian. Ini petunjuk awal sahaja.',
    '已完成的活动显示，阅读和注意力方面的学习相关指标为中等，数字方面较低。这些只是初步指标，请温和地看待。',
    '已完成的活动显示指标为中等',
    'word '.repeat(140).trim() + '.',
    'The activities show moderate indicators 中文 in reading and attention today. Please read gently.',
  ];
  for (const sample of samples) {
    for (const language of LANGUAGES) {
      assert.deepEqual(
        worker.validateAiText(sample, language),
        original.validateAiText(sample, language),
        `${language}: ${String(sample).slice(0, 40)}`
      );
    }
  }
});

test('the OpenRouter request and its error handling are identical', async () => {
  const replies = [
    {ok: true, status: 200, body: {choices: [{finish_reason: 'stop', message: {content: 'Hello there.'}}]}},
    {ok: true, status: 200, body: {choices: [{finish_reason: 'length', message: {content: 'Cut'}}]}},
    {ok: true, status: 200, body: {choices: []}},
    {ok: false, status: 500, body: {}},
  ];
  const settings = [
    {apiKey: 'test-key', model: 'vendor/model'},
    {apiKey: '', model: 'vendor/model'},
    {apiKey: 'test-key', model: ''},
  ];
  const messages = [{role: 'user', content: 'facts'}];

  for (const reply of replies) {
    for (const setting of settings) {
      const run = async (fn) => {
        const requests = [];
        const fetchImpl = async (url, init) => {
          requests.push({url, init});
          return {ok: reply.ok, status: reply.status, json: async () => reply.body};
        };
        const result = await asyncOutcome(() => fn({...setting, messages, fetchImpl}));
        return {result, requests};
      };
      assert.deepEqual(await run(worker.callOpenRouter), await run(original.callOpenRouter));
    }
  }
});
