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

// --- Token use (22 Dec 2026): why were answers cut off? -------------------

function fakeWithUsage({content = 'not json', finishReason = 'length', usage}) {
  return async () => ({
    ok: true,
    status: 200,
    json: async () => ({choices: [{finish_reason: finishReason, message: {content}}], usage}),
  });
}

test('token use is recorded per case: thinking, answer, total and finish reason', async () => {
  const testCase = tool.buildCases().find((c) => c.id === 'all_low-en');
  const result = await tool.runCase({
    model: 'm', apiKey: 'k', testCase, timeoutMs: 1000,
    fetchImpl: fakeWithUsage({usage: {
      prompt_tokens: 900, completion_tokens: 600, total_tokens: 1500,
      completion_tokens_details: {reasoning_tokens: 520},
    }}),
  });
  assert.equal(result.reason, 'cut_off');
  assert.deepEqual(result.tokens, {
    thinking: 520, answer: 80, completion: 600, prompt: 900, total: 1500, finishReason: 'length',
  });
});

test('missing usage details are shown as unknown, never guessed', async () => {
  const testCase = tool.buildCases().find((c) => c.id === 'all_low-en');
  const result = await tool.runCase({
    model: 'm', apiKey: 'k', testCase, timeoutMs: 1000,
    fetchImpl: fakeWithUsage({finishReason: 'stop', usage: {completion_tokens: 200}}),
  });
  assert.deepEqual(result.tokens, {
    thinking: null, answer: null, completion: 200, prompt: null, total: null, finishReason: 'stop',
  });
});

test('the token table holds numbers only: no explanation text, no key', () => {
  const secretText = 'SECRET-EXPLANATION-WORDS';
  const runs = [{
    model: 'm',
    results: [{
      scenario: 'all_low', language: 'en', ok: false, reason: 'cut_off', latencyMs: 3400,
      raw: secretText, sections: null,
      tokens: {thinking: 520, answer: 80, completion: 600, prompt: 900, total: 1500, finishReason: 'length'},
    }],
  }];
  const table = tool.formatTokenTable(runs);
  assert.match(table, /\| m \| all_low-en \| 520 \| 80 \| 600 \| 1500 \| length \| 3400 ms \|/);
  assert.ok(!table.includes(secretText));
  assert.ok(!/k1|Bearer|OPENROUTER_API_KEY=/.test(table));
  // The full report carries the table.
  assert.ok(tool.formatReport(runs).includes(table));
});

// --- Step 2 settings (22 Dec 2026) ---------------------------------------

test('the tool sends the Worker\'s domain settings: max_tokens 1200, low reasoning', async () => {
  const testCase = tool.buildCases().find((c) => c.id === 'all_low-en');
  const bodies = [];
  const fetchImpl = async (url, init) => {
    bodies.push(JSON.parse(init.body));
    return {ok: true, status: 200, json: async () => ({choices: [{finish_reason: 'stop', message: {content: 'x'}}]})};
  };
  await tool.runCase({model: 'm', apiKey: 'k', testCase, fetchImpl, timeoutMs: 1000});
  assert.equal(bodies[0].max_tokens, 1200);
  assert.deepEqual(bodies[0].reasoning, {effort: 'low'});
  assert.deepEqual(bodies[0].provider, {data_collection: 'deny'});
  await tool.runCase({model: 'm', apiKey: 'k', testCase, fetchImpl, timeoutMs: 1000, reasoning: {effort: 'none'}});
  assert.deepEqual(bodies[1].reasoning, {effort: 'none'});
});

test('--reasoning picks another effort for a test run; the report says which', () => {
  assert.deepEqual(tool.parseArgs(['a/b', '--reasoning', 'none', '--out', 'r.md']),
    {models: ['a/b'], out: 'r.md', reasoning: {effort: 'none'}});
  assert.deepEqual(tool.parseArgs(['a/b']).reasoning, {effort: 'low'});
  assert.throws(() => tool.parseArgs(['a/b', '--reasoning', 'huge']), /effort/);
  const report = tool.formatReport([{model: 'm', results: []}], {reasoning: {effort: 'none'}});
  assert.match(report, /max_tokens 1200, reasoning effort "none"/);
});

// --- Longest answer and slowest time (22 Dec 2026) -----------------------

test('the summary gives the slowest time and the longest answer (words; Chinese characters)', () => {
  const run = {
    model: 'm',
    results: [
      {scenario: 'a', language: 'en', ok: true, latencyMs: 100,
        sections: {literacy: 'one two three', numeracy: 'four five', attention: 'six'}},
      {scenario: 'a', language: 'ms', ok: false, reason: 'length', latencyMs: 900,
        raw: JSON.stringify({literacy: 'satu dua tiga empat', numeracy: 'lima', attention: 'enam tujuh'})},
      {scenario: 'a', language: 'zh', ok: true, latencyMs: 300,
        sections: {literacy: '读写相关指标', numeracy: '数学', attention: '注意。'}},
      {scenario: 'b', language: 'en', ok: false, reason: 'timeout', latencyMs: 6000, raw: 'This operation was aborted'},
    ],
  };
  const s = tool.summarise(run);
  assert.equal(s.slowestMs, 6000);
  assert.equal(s.longestWords, 7);
  assert.equal(s.longestZhChars, 11);
  const report = tool.formatReport([run]);
  assert.match(report, /\| m \| 2\/4 \| 600 ms \| 6000 ms \| 7 words \| 11 characters \|/);
});
