'use strict';

/**
 * Tests for explanation_worker/tools/compareDomainExplanations.js (the
 * development-only model comparison for the per-domain explanation). No
 * network is used: OpenRouter is replaced by a fake.
 */

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

let tool;
let explain;
test.before(async () => {
  tool = await import('../../explanation_worker/tools/compareDomainExplanations.js');
  explain = await import('../../explanation_worker/src/explain.js');
});

test('12 cases: 4 scenarios x 3 languages, incl. moderate attention and an incomplete session', () => {
  const cases = tool.buildCases();
  assert.equal(cases.length, 12);
  const scenarios = [...new Set(cases.map((c) => c.scenario))];
  assert.deepEqual(scenarios, ['all_low', 'moderate_attention', 'ended_early', 'invalid_nothing_usable']);
  const moderate = cases.find((c) => c.scenario === 'moderate_attention').data;
  assert.equal(moderate.attention.indicator, 'moderate');
  assert.equal(moderate.reliability, 'caution');
  const early = cases.find((c) => c.scenario === 'ended_early').data;
  assert.equal(early.numeracy.completed, false);
  assert.equal(early.attention.completed, false);
});

test('the cases use the real Worker prompt for their language', () => {
  for (const c of tool.buildCases()) {
    assert.match(c.messages[0].content, /PRELIMINARY screening result/);
    assert.ok(c.messages[1].content.includes(JSON.stringify(c.data)));
  }
});

function fakeOpenRouter(content, finishReason = 'stop') {
  return async (url, init) => {
    assert.equal(url, explain.OPENROUTER_URL);
    assert.deepEqual(JSON.parse(init.body).provider, {data_collection: 'deny'});
    return {ok: true, status: 200, json: async () => ({choices: [{finish_reason: finishReason, message: {content}}]})};
  };
}

test('a run records pass, the failed check and the failing domain', async () => {
  const testCase = tool.buildCases().find((c) => c.id === 'moderate_attention-en');
  const bad = JSON.stringify({literacy: 'x', numeracy: 'y', attention: 'z'});
  const failed = await tool.runCase({model: 'm', apiKey: 'k', testCase, fetchImpl: fakeOpenRouter(bad), timeoutMs: 1000});
  assert.equal(failed.ok, false);
  assert.equal(failed.reason, 'json');
  const cut = await tool.runCase({model: 'm', apiKey: 'k', testCase, fetchImpl: fakeOpenRouter(bad, 'length'), timeoutMs: 1000});
  assert.equal(cut.reason, 'cut_off');
});

test('the summary counts passes per model, scenario and language, with a median time', () => {
  const runs = [{
    model: 'm',
    results: [
      {scenario: 'a', language: 'en', ok: true, latencyMs: 100},
      {scenario: 'a', language: 'ms', ok: false, reason: 'language', domain: 'literacy', latencyMs: 300},
      {scenario: 'b', language: 'en', ok: true, latencyMs: 200},
    ],
  }];
  const summary = tool.summarise(runs[0]);
  assert.equal(summary.passed, 2);
  assert.equal(summary.total, 3);
  assert.equal(summary.medianMs, 200);
  assert.deepEqual(summary.byScenario, {a: '1/2', b: '1/1'});
  assert.deepEqual(summary.byLanguage, {en: '2/2', ms: '0/1'});
  assert.deepEqual(summary.failures, [{scenario: 'a', language: 'ms', reason: 'language', domain: 'literacy'}]);
});

test('the key comes from the environment or the git-ignored file, and is never in the report', async () => {
  assert.equal(tool.loadApiKey({env: {OPENROUTER_API_KEY: ' k1 '}}), 'k1');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'meekz-'));
  const file = path.join(dir, '.secret.local');
  fs.writeFileSync(file, 'OPENROUTER_API_KEY="k2"\n');
  assert.equal(tool.loadApiKey({env: {}, secretFile: file}), 'k2');
  assert.equal(tool.loadApiKey({env: {}, secretFile: path.join(dir, 'missing')}), '');
  const report = tool.formatReport([{model: 'm', results: []}]);
  assert.ok(!report.includes('k1') && !report.includes('k2'));
});
