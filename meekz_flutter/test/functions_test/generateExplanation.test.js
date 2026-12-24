'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

const index = require('../../functions/index');
const {isSafe} = require('../../functions/safety/safetyFilter');
const templates = {
  en: require('../../functions/templates/en'),
  ms: require('../../functions/templates/ms'),
  zh: require('../../functions/templates/zh'),
};

const t = index._testing;

const UID = 'user-abc';
const GOOD_EN =
  'The activities show moderate learning-related indicators in reading and attention, and low indicators in numbers. These are early indicators only, so please read them gently.';
const GOOD_MS =
  'Aktiviti menunjukkan petunjuk pembelajaran yang sederhana dalam bacaan dan perhatian, manakala petunjuk nombor adalah rendah. Ini hanyalah petunjuk awal sahaja.';
const GOOD_ZH =
  '已完成的活动显示，阅读和注意力方面的学习相关指标为中等，数字方面较低。这些只是初步指标，请温和地看待。';

function classification(overrides = {}) {
  return {
    classificationId: 'class-1',
    userId: UID,
    sessionId: 'session-secret-1',
    childId: 'child-secret-1',
    literacyIndicator: 'moderate',
    numeracyIndicator: 'low',
    attentionIndicator: 'moderate',
    overallIndicator: 'moderate',
    reliabilityFlag: 'valid',
    reasonCodes: ['CHAPTER_3_POINT_BASED_SCORING', 'ACCURACY_MODERATE', 'NOT_A_REAL_CODE'],
    ...overrides,
  };
}

/** Builds a handler with fake Firestore and a fake AI. */
function setup({stored = classification(), aiReply = GOOD_EN, aiError = null} = {}) {
  const calls = {model: [], saved: []};
  const deps = {
    getClassification: async () => stored,
    callModel: async (args) => {
      calls.model.push(args);
      if (aiError) {
        throw aiError;
      }
      return typeof aiReply === 'function' ? aiReply(args) : aiReply;
    },
    saveSummary: async (summary) => {
      calls.saved.push(summary);
      return 'summary-1';
    },
  };
  return {handler: t.createHandler(deps), calls};
}

const call = (handler, data, auth = {uid: UID}) => handler({auth, data});

// --- access control and input validation ---------------------------------

test('is exported as a deployable function and nothing else is deployable', () => {
  assert.equal(typeof index.generateExplanation, 'function');
  assert.ok(index.generateExplanation.__endpoint);
  assert.equal(index._testing.createHandler.__endpoint, undefined);
});

test('rejects callers who are not signed in', async () => {
  const {handler, calls} = setup();
  await assert.rejects(call(handler, {classificationId: 'class-1'}, null), {
    code: 'unauthenticated',
  });
  assert.equal(calls.model.length, 0);
  assert.equal(calls.saved.length, 0);
});

test('rejects bad input', async () => {
  const {handler} = setup();
  for (const data of [
    undefined,
    null,
    'text',
    {},
    {classificationId: 5},
    {classificationId: '../users/x'},
    {classificationId: 'a/b'},
    {classificationId: 'x'.repeat(200)},
    {classificationId: 'class-1', language: 'fr'},
  ]) {
    await assert.rejects(call(handler, data), {code: 'invalid-argument'}, JSON.stringify(data));
  }
});

test('language defaults to English', async () => {
  const {handler} = setup();
  const result = await call(handler, {classificationId: 'class-1'});
  assert.equal(result.disclaimer, templates.en.disclaimer);
});

test('another user\'s or a missing classification looks the same: not-found', async () => {
  for (const stored of [classification({userId: 'someone-else'}), null]) {
    const {handler, calls} = setup({stored});
    await assert.rejects(call(handler, {classificationId: 'class-1'}), {code: 'not-found'});
    assert.equal(calls.model.length, 0);
    assert.equal(calls.saved.length, 0);
  }
});

test('corrupt stored data is rejected, not guessed', async () => {
  for (const bad of [
    {overallIndicator: 'medium'},
    {literacyIndicator: undefined},
    {reliabilityFlag: 'great'},
    {sessionId: 42},
    {childId: null},
  ]) {
    const {handler} = setup({stored: classification(bad)});
    await assert.rejects(call(handler, {classificationId: 'class-1'}), {
      code: 'failed-precondition',
    });
  }
});

// --- AI success path -------------------------------------------------------

test('uses safe AI text, but template guidance and disclaimer', async () => {
  const {handler, calls} = setup();
  const result = await call(handler, {classificationId: 'class-1', language: 'en'});

  assert.equal(result.generatedBy, 'ai');
  assert.equal(result.explanationText, GOOD_EN);
  assert.equal(result.recommendationText, templates.en.recommendation.moderate);
  assert.equal(result.disclaimer, templates.en.disclaimer);
  assert.equal(result.summaryId, 'summary-1');

  assert.equal(calls.saved.length, 1);
  assert.equal(calls.saved[0].userId, UID);
  assert.equal(calls.saved[0].generatedBy, 'ai');
  assert.equal(calls.saved[0].sessionId, 'session-secret-1');
  assert.equal(calls.saved[0].childId, 'child-secret-1');
});

test('works in Bahasa Melayu and Mandarin', async () => {
  for (const [language, reply] of [['ms', GOOD_MS], ['zh', GOOD_ZH]]) {
    const {handler} = setup({aiReply: reply});
    const result = await call(handler, {classificationId: 'class-1', language});
    assert.equal(result.generatedBy, 'ai', language);
    assert.equal(result.disclaimer, templates[language].disclaimer);
    assert.equal(result.recommendationText, templates[language].recommendation.moderate);
  }
});

test('nothing identifying is ever sent to the AI', async () => {
  const {handler, calls} = setup();
  await call(handler, {classificationId: 'class-1', language: 'en'});
  const sent = JSON.stringify(calls.model[0].messages);
  for (const secret of [UID, 'session-secret-1', 'child-secret-1', 'class-1']) {
    assert.ok(!sent.includes(secret), `leaked ${secret}`);
  }
  assert.ok(sent.includes('Answer accuracy in at least one activity was moderate.'));
  assert.ok(!sent.includes('NOT_A_REAL_CODE'));
  assert.ok(!sent.includes('CHAPTER_3'));
});

test('the prompt asks for the requested language and the right level words', async () => {
  const {handler, calls} = setup({aiReply: GOOD_MS});
  await call(handler, {classificationId: 'class-1', language: 'ms'});
  const system = calls.model[0].messages[0].content;
  assert.match(system, /Write only in Bahasa Melayu/);
  assert.match(system, /moderate = "sederhana"/);
  assert.equal(calls.model[0].timeoutMs, t.AI_TIMEOUT_MS);
  assert.ok(t.AI_TIMEOUT_MS < 8000, 'must finish before the app gives up');
});

// --- fallbacks: the caller must never see an AI failure ---------------------

test('AI request failure falls back to the template', async () => {
  const {handler, calls} = setup({aiError: new Error('OpenRouter HTTP 500')});
  const result = await call(handler, {classificationId: 'class-1', language: 'en'});
  assert.equal(result.generatedBy, 'template');
  assert.equal(result.explanationText, templates.en.explanation.moderate);
  assert.equal(calls.saved[0].generatedBy, 'template');
});

test('AI timeout falls back to the template', async () => {
  const abort = new Error('aborted');
  abort.name = 'AbortError';
  const {handler} = setup({aiError: abort});
  const result = await call(handler, {classificationId: 'class-1', language: 'zh'});
  assert.equal(result.generatedBy, 'template');
  assert.equal(result.explanationText, templates.zh.explanation.moderate);
});

test('unsafe AI wording is blocked and never saved', async () => {
  const unsafe = [
    'Your child has dyslexia and needs support from a specialist as soon as possible.',
    'This is not a diagnosis, but ADHD confirmed would explain the attention results here.',
    'The result was detected in reading, and the numbers look a little lower than expected.',
  ];
  for (const reply of unsafe) {
    const {handler, calls} = setup({aiReply: reply});
    const result = await call(handler, {classificationId: 'class-1', language: 'en'});
    assert.equal(result.generatedBy, 'template', reply);
    assert.equal(calls.saved.length, 1);
    assert.equal(calls.saved[0].explanationText, templates.en.explanation.moderate);
    assert.ok(isSafe(calls.saved[0].explanationText));
  }
});

test('wrong-language, markdown, empty and over-long AI output is rejected', async () => {
  const cases = [
    ['zh', GOOD_EN],
    ['en', GOOD_ZH],
    ['en', '**Moderate** indicators were seen across the reading and attention activities today.'],
    ['en', ''],
    ['en', '   '],
    ['en', 'Too short.'],
    ['en', 'word '.repeat(200)],
    ['en', 'Please see https://example.com for the moderate indicators across all the activities.'],
  ];
  for (const [language, reply] of cases) {
    const {handler} = setup({aiReply: reply});
    const result = await call(handler, {classificationId: 'class-1', language});
    assert.equal(result.generatedBy, 'template', `${language}: ${reply.slice(0, 30)}`);
  }
});

test('AI returning a non-string is handled', async () => {
  const {handler} = setup({aiReply: () => ({text: 'oops'})});
  const result = await call(handler, {classificationId: 'class-1', language: 'en'});
  assert.equal(result.generatedBy, 'template');
});

test('invalid or inconclusive results never call the AI', async () => {
  for (const bad of [
    {reliabilityFlag: 'invalid'},
    {overallIndicator: 'inconclusive'},
    {reliabilityFlag: 'invalid', overallIndicator: 'inconclusive'},
  ]) {
    const {handler, calls} = setup({stored: classification(bad)});
    const result = await call(handler, {classificationId: 'class-1', language: 'en'});
    assert.equal(calls.model.length, 0);
    assert.equal(result.generatedBy, 'template');
    assert.equal(result.explanationText, templates.en.explanation.inconclusive);
    assert.equal(result.recommendationText, templates.en.recommendation.inconclusive);
  }
});

test('caution results do call the AI and tell it about the caution', async () => {
  const {handler, calls} = setup({stored: classification({reliabilityFlag: 'caution'})});
  await call(handler, {classificationId: 'class-1', language: 'en'});
  assert.equal(calls.model.length, 1);
  assert.match(calls.model[0].messages[1].content, /"reliability":"caution"/);
  assert.equal(calls.saved[0].recommendationText, templates.en.recommendation.caution);
});

// --- template selection: every combination has safe text in every language --

test('every indicator x reliability x language combination resolves to safe text', () => {
  const expectedKey = {
    'low|valid': 'low',
    'moderate|valid': 'moderate',
    'high|valid': 'high',
    'inconclusive|valid': 'inconclusive',
    'low|caution': 'caution',
    'moderate|caution': 'caution',
    'high|caution': 'caution',
    'inconclusive|caution': 'inconclusive',
    'low|invalid': 'inconclusive',
    'moderate|invalid': 'inconclusive',
    'high|invalid': 'inconclusive',
    'inconclusive|invalid': 'inconclusive',
  };
  let checked = 0;
  for (const language of ['en', 'ms', 'zh']) {
    for (const [combo, key] of Object.entries(expectedKey)) {
      const [overall, reliability] = combo.split('|');
      assert.equal(t.pickTemplateKey(overall, reliability), key, combo);
      const result = t.buildTemplateResult(language, overall, reliability);
      assert.equal(result.explanationText, templates[language].explanation[key]);
      assert.equal(result.recommendationText, templates[language].recommendation[key]);
      assert.ok(isSafe(result.explanationText));
      assert.ok(isSafe(result.recommendationText));
      assert.ok(isSafe(result.disclaimer));
      checked += 1;
    }
  }
  assert.equal(checked, 36);
});

// --- OpenRouter request ----------------------------------------------------

test('callOpenRouter sends the right request and returns the text', async () => {
  let seen;
  const fetchImpl = async (url, options) => {
    seen = {url, options, body: JSON.parse(options.body)};
    return {ok: true, json: async () => ({choices: [{message: {content: 'hello'}}]})};
  };
  const text = await t.callOpenRouter({
    apiKey: 'sk-test-key',
    model: 'vendor/some-model',
    messages: [{role: 'user', content: 'hi'}],
    fetchImpl,
  });
  assert.equal(text, 'hello');
  assert.equal(seen.url, 'https://openrouter.ai/api/v1/chat/completions');
  assert.equal(seen.options.headers.Authorization, 'Bearer sk-test-key');
  assert.equal(seen.body.model, 'vendor/some-model');
  assert.deepEqual(seen.body.provider, {data_collection: 'deny'});
  assert.ok(seen.body.max_tokens > 0);
});

test('callOpenRouter fails clearly on missing settings or bad responses', async () => {
  const base = {messages: [], fetchImpl: async () => ({ok: true, json: async () => ({})})};
  await assert.rejects(t.callOpenRouter({...base, apiKey: '', model: 'm'}), /OPENROUTER_API_KEY/);
  await assert.rejects(t.callOpenRouter({...base, apiKey: 'k', model: ''}), /OPENROUTER_MODEL/);
  await assert.rejects(t.callOpenRouter({...base, apiKey: 'k', model: 'm'}), /no text/);
  await assert.rejects(
    t.callOpenRouter({
      apiKey: 'k',
      model: 'm',
      messages: [],
      fetchImpl: async () => ({ok: false, status: 429, json: async () => ({})}),
    }),
    /HTTP 429/
  );
});

test('the API key never appears in error messages', async () => {
  try {
    await t.callOpenRouter({
      apiKey: 'sk-super-secret',
      model: 'm',
      messages: [],
      fetchImpl: async () => ({ok: false, status: 401, json: async () => ({})}),
    });
    assert.fail('should have thrown');
  } catch (error) {
    assert.ok(!String(error.message).includes('sk-super-secret'));
  }
});

// --- cut-off answers (found by the model comparison) ------------------------

test('answers cut off mid-sentence are rejected as incomplete', () => {
  const cutOff = [
    ['en', 'The activities show moderate learning-related indicators in reading and attention, and low in'],
    ['ms', 'Aktiviti menunjukkan petunjuk pembelajaran yang sederhana dalam bacaan dan perhatian, manakala petunjuk nombor adalah'],
    ['zh', '已完成的活动显示，阅读和注意力方面的学习相关指标为中等，数字方面较'],
  ];
  for (const [language, text] of cutOff) {
    assert.deepEqual(t.validateAiText(text, language), {ok: false, reason: 'incomplete'}, language);
  }
});

test('complete answers ending in . ! ? 。 ！ ？ are accepted', () => {
  const base = 'The activities show moderate learning-related indicators in reading and attention today';
  for (const end of ['.', '!', '?']) {
    assert.equal(t.validateAiText(base + end, 'en').ok, true, end);
  }
  const zh = '已完成的活动显示，阅读和注意力方面的学习相关指标为中等，数字方面较低';
  for (const end of ['。', '！', '？']) {
    assert.equal(t.validateAiText(zh + end, 'zh').ok, true, end);
  }
});

test('a cut-off AI answer falls back to the template and is never saved', async () => {
  const {handler, calls} = setup({
    aiReply: 'The activities show moderate learning-related indicators in reading and attention, and low in',
  });
  const result = await call(handler, {classificationId: 'class-1', language: 'en'});
  assert.equal(result.generatedBy, 'template');
  assert.equal(calls.saved[0].explanationText, templates.en.explanation.moderate);
});

test('callOpenRouter treats finish_reason "length" as a failure', async () => {
  const make = (finishReason) => async () => ({
    ok: true,
    json: async () => ({choices: [{finish_reason: finishReason, message: {content: 'Some text.'}}]}),
  });
  await assert.rejects(
    t.callOpenRouter({apiKey: 'k', model: 'm', messages: [], fetchImpl: make('length')}),
    /cut off/
  );
  const text = await t.callOpenRouter({apiKey: 'k', model: 'm', messages: [], fetchImpl: make('stop')});
  assert.equal(text, 'Some text.');
});

// --- deployment region --------------------------------------------------------

// The app used to call this function; it now calls the Cloudflare Worker
// (explanation_worker/), and this function is kept only as the tested
// reference copy (not deployed: the project stays on the Spark plan).
test('the reference function stays next to Firestore, and the app calls the Worker instead', () => {
  const fs = require('node:fs');
  const path = require('node:path');
  const dart = fs.readFileSync(
    path.join(__dirname, '../../lib/services/ai_explanation_client.dart'),
    'utf8'
  );
  assert.deepEqual(index.generateExplanation.__endpoint.region, ['asia-southeast1']);
  assert.ok(!dart.includes('package:cloud_functions'), 'the app must not call Cloud Functions');
  assert.ok(!dart.includes('httpsCallable'), 'the app must not call Cloud Functions');
  assert.ok(dart.includes("'MEEKZ_EXPLANATION_URL'"), 'the app reads the Worker address setting');
});
