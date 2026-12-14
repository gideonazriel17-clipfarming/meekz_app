'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const tool = require('../../functions/tools/compareModels');

const GOOD = {
  en: 'The activities show moderate learning-related indicators in reading and attention, and low indicators in numbers. These are early indicators only, so please read them gently.',
  ms: 'Aktiviti menunjukkan petunjuk pembelajaran yang sederhana dalam bacaan dan perhatian, manakala petunjuk nombor adalah rendah. Ini hanyalah petunjuk awal sahaja.',
  zh: '已完成的活动显示，阅读和注意力方面的学习相关指标为中等，数字方面较低。这些只是初步指标，请温和地看待。',
};

/** A fake OpenRouter. `behaviour(model, language)` decides the reply. */
function fakeFetch(behaviour) {
  return async (url, options) => {
    const body = JSON.parse(options.body);
    const language = body.messages[0].content.includes('Bahasa Melayu')
      ? 'ms'
      : body.messages[0].content.includes('Simplified Chinese')
        ? 'zh'
        : 'en';
    const reply = await behaviour(body.model, language, options);
    if (reply.status) {
      return {ok: false, status: reply.status, json: async () => ({})};
    }
    return {ok: true, json: async () => ({choices: [{message: {content: reply.text}}]})};
  };
}

test('builds 12 cases: 4 scenarios x 3 languages', () => {
  const cases = tool.buildCases();
  assert.equal(cases.length, 12);
  assert.equal(new Set(cases.map((c) => c.id)).size, 12);
  for (const language of ['en', 'ms', 'zh']) {
    assert.equal(cases.filter((c) => c.language === language).length, 4);
  }
});

test('cases use the production prompt and contain no identifying data', () => {
  for (const testCase of tool.buildCases()) {
    assert.equal(testCase.messages.length, 2);
    assert.match(testCase.messages[0].content, /PRELIMINARY/);
    assert.match(testCase.messages[1].content, /Result facts \(JSON\)/);
    assert.ok(!/userId|childId|sessionId|classificationId/.test(JSON.stringify(testCase.messages)));
  }
});

test('API key: environment wins, then a local file, else empty', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'meekz-'));
  const file = path.join(dir, '.secret.local');
  fs.writeFileSync(file, '# comment\nOTHER=1\nOPENROUTER_API_KEY="sk-from-file"\n');
  assert.equal(tool.loadApiKey({env: {OPENROUTER_API_KEY: ' sk-from-env '}, secretFile: file}), 'sk-from-env');
  assert.equal(tool.loadApiKey({env: {}, secretFile: file}), 'sk-from-file');
  assert.equal(tool.loadApiKey({env: {}, secretFile: path.join(dir, 'missing')}), '');
  fs.rmSync(dir, {recursive: true, force: true});
});

test('a good model passes all 12 cases and a broken model fails all 12', async () => {
  const runs = await tool.runComparison({
    models: ['vendor/good', 'vendor/broken'],
    apiKey: 'sk-secret-123',
    fetchImpl: fakeFetch(async (model, language) =>
      model === 'vendor/good' ? {text: GOOD[language]} : {status: 500}
    ),
  });
  const [good, broken] = runs.map(tool.summarise);
  assert.equal(good.passed, 12);
  assert.deepEqual(good.byLanguage.ms, {passed: 4, total: 4});
  assert.deepEqual(good.reasons, {});
  assert.equal(broken.passed, 0);
  assert.deepEqual(broken.reasons, {request_failed: 12});
});

test('wrong-language and unsafe answers are caught per language', async () => {
  const runs = await tool.runComparison({
    models: ['vendor/mixed'],
    apiKey: 'k',
    fetchImpl: fakeFetch(async (model, language) => {
      if (language === 'zh') {
        return {text: GOOD.en}; // English when Chinese was requested
      }
      if (language === 'ms') {
        return {text: 'Your child has dyslexia and should see a specialist as soon as possible, please.'};
      }
      return {text: GOOD.en};
    }),
  });
  const s = tool.summarise(runs[0]);
  assert.deepEqual(s.byLanguage.en, {passed: 4, total: 4});
  assert.deepEqual(s.byLanguage.ms, {passed: 0, total: 4});
  assert.deepEqual(s.byLanguage.zh, {passed: 0, total: 4});
  assert.equal(s.reasons.rejected_language, 4);
  assert.equal(s.reasons.rejected_unsafe, 4);
});

test('a slow model times out with the same limit logic as production', async () => {
  const slowFetch = (url, options) =>
    new Promise((resolve, reject) => {
      options.signal.addEventListener('abort', () => {
        const error = new Error('aborted');
        error.name = 'AbortError';
        reject(error);
      });
    });
  const runs = await tool.runComparison({
    models: ['vendor/slow'],
    apiKey: 'k',
    fetchImpl: slowFetch,
    timeoutMs: 20,
  });
  assert.deepEqual(tool.summarise(runs[0]).reasons, {timeout: 12});
});

test('the report never contains the API key, and hints at privacy-routing 404s', async () => {
  const runs = await tool.runComparison({
    models: ['vendor/nopolicy'],
    apiKey: 'sk-secret-123',
    fetchImpl: fakeFetch(async () => ({status: 404})),
  });
  const report = tool.formatReport(runs);
  assert.ok(!report.includes('sk-secret-123'));
  assert.match(report, /HTTP 404/);
  assert.match(report, /data_collection: deny/);
  assert.match(report, /\| vendor\/nopolicy \| 0\/12 \|/);
});

test('request errors that echo the key are masked', async () => {
  const leakyFetch = async () => {
    throw new Error('network failure for key sk-secret-123');
  };
  const runs = await tool.runComparison({models: ['m'], apiKey: 'sk-secret-123', fetchImpl: leakyFetch});
  assert.ok(!JSON.stringify(runs).includes('sk-secret-123'));
  assert.match(runs[0].results[0].detail, /\*\*\*/);
});

test('median and argument parsing', () => {
  assert.equal(tool.median([]), null);
  assert.equal(tool.median([5]), 5);
  assert.equal(tool.median([1, 9, 3]), 3);
  assert.equal(tool.median([1, 3, 5, 9]), 4);
  assert.deepEqual(tool.parseArgs(['a/b', 'c/d', '--out', 'r.md']), {models: ['a/b', 'c/d'], out: 'r.md'});
  assert.deepEqual(tool.parseArgs([]), {models: [], out: null});
});

test('the report lists every failed case with its reason', async () => {
  const runs = await tool.runComparison({
    models: ['vendor/partial'],
    apiKey: 'k',
    fetchImpl: fakeFetch(async (model, language) =>
      language === 'ms' ? {text: 'Terlalu pendek.'} : {text: GOOD[language]}
    ),
  });
  const report = tool.formatReport(runs);
  assert.match(report, /Failed cases:/);
  assert.match(report, /- low-ms: rejected_length/);
  assert.match(report, /- high-ms: rejected_length/);
  assert.ok(!/- low-en:/.test(report));
});
