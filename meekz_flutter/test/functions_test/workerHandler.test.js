'use strict';

/**
 * Tests for the Cloudflare Worker request handler
 * (explanation_worker/src/index.js) and its Firestore REST reader
 * (explanation_worker/src/firestore.js). No network is used.
 *
 * Since 22 Dec 2026 the Worker returns an AI explanation per domain, built
 * from the session's answer data, or "explanation unavailable" (503). It
 * never returns a template explanation.
 */

const test = require('node:test');
const assert = require('node:assert/strict');

const UID = 'user-abc';
const TOKEN = 'header.payload.signature';

// A valid answer for classification() below (literacy moderate, numeracy
// low, attention moderate), with no numbers, so it fits any answer data.
const GOOD = {
  en: {
    literacy: 'The literacy-related indicator is moderate. Some answers were incorrect and a few took longer, so an adult may watch how the child manages letters in daily reading.',
    numeracy: 'The numeracy-related indicator is low. Most answers were correct and given at a steady pace, so everyday counting games can simply continue at home.',
    attention: 'The attention-related task behaviour indicator is moderate. The child sometimes tapped moons or clouds, so an adult may notice whether holding back taps is easier when the child is rested.',
  },
  ms: {
    literacy: 'Petunjuk berkaitan literasi adalah sederhana. Ada jawapan yang salah dan beberapa jawapan lambat, jadi orang dewasa boleh memerhati cara anak membaca huruf setiap hari.',
    numeracy: 'Petunjuk berkaitan numerasi adalah rendah. Kebanyakan jawapan betul dan diberi dengan tenang, jadi permainan mengira boleh diteruskan di rumah.',
    attention: 'Petunjuk tingkah laku tugasan berkaitan perhatian adalah sederhana. Anak kadang-kadang menekan bulan atau awan, jadi perhatikan sama ada anak lebih mudah menahan diri apabila cukup rehat.',
  },
  zh: {
    literacy: '读写相关指标为中等。有些答案不正确，也有几次作答较慢，成人可以留意孩子日常阅读字母的情况。',
    numeracy: '数字相关指标为较低。大部分答案正确，作答节奏平稳，可以在家继续玩日常的数数游戏。',
    attention: '注意力相关任务行为指标为中等。孩子有时会点月亮或云朵，成人可以留意孩子休息充足时是否更容易停住不点。',
  },
};
const reply = (language = 'en', overrides = {}) => JSON.stringify({...GOOD[language], ...overrides});

let worker;
let firestore;
let explain;
let domainExplain;
let templates;

test.before(async () => {
  worker = await import('../../explanation_worker/src/index.js');
  firestore = await import('../../explanation_worker/src/firestore.js');
  explain = await import('../../explanation_worker/src/explain.js');
  domainExplain = await import('../../explanation_worker/src/domainExplain.js');
  templates = {
    en: require('../../functions/templates/en'),
    ms: require('../../functions/templates/ms'),
    zh: require('../../functions/templates/zh'),
  };
});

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
    reasonCodes: ['CHAPTER_3_POINT_BASED_SCORING', 'ACCURACY_MODERATE'],
    ...overrides,
  };
}

function gameResults() {
  return [
    {
      resultId: 'result-secret-1', sessionId: 'session-secret-1', childId: 'child-secret-1', userId: UID,
      domain: 'attention', gameType: 'go_no_go', completed: true, totalQuestions: 4,
      correctAnswers: 3, incorrectAnswers: 1, averageResponseTimeMs: 450, missedPrompts: 0,
      inactivityCount: 0, createdAt: '2026-12-22T05:28:00Z', gameDesign: 'go_no_go_v1',
      trials: [
        {picture: 'star', tapped: true, reactionTimeMs: 400},
        {picture: 'moon', tapped: true, reactionTimeMs: 300},
        {picture: 'star', tapped: true, reactionTimeMs: 500},
        {picture: 'cloud', tapped: false, reactionTimeMs: null},
      ],
    },
    {
      resultId: 'result-secret-2', sessionId: 'session-secret-1', childId: 'child-secret-1', userId: UID,
      domain: 'numeracy', gameType: 'number_quiz', completed: true, totalQuestions: 10,
      correctAnswers: 9, incorrectAnswers: 1, averageResponseTimeMs: 2000, missedPrompts: 0,
      inactivityCount: 0, createdAt: '2026-12-22T05:20:00Z',
    },
  ];
}

/** A handler with a fake token check, fake Firestore and fake AI. */
function setup({
  stored = classification(),
  results = gameResults(),
  aiReply = reply(),
  aiError = null,
  resultsError = null,
} = {}) {
  const calls = {model: [], reads: [], resultReads: [], logs: []};
  const handler = worker.createHandler({
    verifyToken: async (token) => {
      if (token !== TOKEN) {
        const error = new Error('bad');
        error.name = 'AuthError';
        throw error;
      }
      return {uid: UID};
    },
    getClassification: async (id, idToken) => {
      calls.reads.push({id, idToken});
      return stored;
    },
    getGameResults: async (query, idToken) => {
      calls.resultReads.push({...query, idToken});
      if (resultsError) throw resultsError;
      return results;
    },
    callModel: async (args) => {
      calls.model.push(args);
      if (aiError) throw aiError;
      return aiReply;
    },
    log: (event, fields) => calls.logs.push({event, ...fields}),
  });
  return {handler, calls};
}

function request(body, {method = 'POST', token = TOKEN} = {}) {
  const headers = {'Content-Type': 'application/json'};
  if (token !== null) headers.Authorization = `Bearer ${token}`;
  return new Request('https://worker.example/', {
    method,
    headers,
    body: method === 'GET' ? undefined : typeof body === 'string' ? body : JSON.stringify(body),
  });
}

async function send(handler, body, options) {
  const response = await handler(request(body, options));
  return {status: response.status, body: await response.json(), headers: response.headers};
}

const finished = (calls) => calls.logs.find((entry) => entry.event === 'ai_attempt_finished');

// --------------------------------------------------------------------------
// Request checks
// --------------------------------------------------------------------------

test('only POST is accepted', async () => {
  const {handler} = setup();
  const result = await send(handler, null, {method: 'GET'});
  assert.equal(result.status, 405);
  assert.equal(result.headers.get('Allow'), 'POST');
});

test('missing or invalid token gives 401 and nothing is read', async () => {
  for (const token of [null, '', 'wrong-token']) {
    const {handler, calls} = setup();
    const result = await send(handler, {classificationId: 'class-1'}, {token});
    assert.equal(result.status, 401, String(token));
    assert.equal(result.body.error.code, 'unauthenticated');
    assert.equal(calls.reads.length + calls.resultReads.length + calls.model.length, 0);
  }
});

test('bad input gives 400', async () => {
  const bodies = [
    'not json',
    {},
    {classificationId: 'a/b'},
    {classificationId: 'class-1', language: 'fr'},
    {classificationId: 'x'.repeat(3000)},
    {classificationId: 'class-1', sessionId: 'a/b'},
    {classificationId: 'class-1', sessionId: 7},
  ];
  for (const body of bodies) {
    const {handler, calls} = setup();
    const result = await send(handler, body);
    assert.equal(result.status, 400, JSON.stringify(body).slice(0, 40));
    assert.equal(result.body.error.code, 'invalid-argument');
    assert.equal(calls.model.length, 0);
  }
});

// --------------------------------------------------------------------------
// Ownership and reads
// --------------------------------------------------------------------------

test('both reads use the caller\'s own token, filtered to the caller', async () => {
  const {handler, calls} = setup();
  await send(handler, {classificationId: 'class-1', sessionId: 'session-secret-1'});
  assert.deepEqual(calls.reads, [{id: 'class-1', idToken: TOKEN}]);
  assert.deepEqual(calls.resultReads, [{sessionId: 'session-secret-1', userId: UID, idToken: TOKEN}]);
});

test('without a sessionId (older app versions) the classification\'s session is used', async () => {
  const {handler, calls} = setup();
  const result = await send(handler, {classificationId: 'class-1'});
  assert.equal(result.status, 200);
  assert.deepEqual(calls.resultReads, [{sessionId: 'session-secret-1', userId: UID, idToken: TOKEN}]);
});

test('a sessionId that is not the classification\'s session gives 404 and no AI call', async () => {
  const {handler, calls} = setup();
  const result = await send(handler, {classificationId: 'class-1', sessionId: 'another-session'});
  assert.equal(result.status, 404);
  assert.equal(calls.model.length, 0);
});

test('missing, refused and another user\'s classification all give the same 404', async () => {
  const answers = [];
  for (const stored of [null, classification({userId: 'someone-else'}), classification({userId: undefined})]) {
    const {handler, calls} = setup({stored});
    const result = await send(handler, {classificationId: 'class-1'});
    assert.equal(result.status, 404);
    assert.equal(calls.model.length, 0, 'AI never called');
    answers.push(result.body);
  }
  assert.deepEqual(answers[0], answers[1]);
  assert.deepEqual(answers[1], answers[2]);
});

test('corrupt stored data gives 422, not a guess', async () => {
  for (const bad of [{overallIndicator: 'medium'}, {reliabilityFlag: 'x'}, {sessionId: 5}]) {
    const {handler, calls} = setup({stored: classification(bad)});
    const result = await send(handler, {classificationId: 'class-1'});
    assert.equal(result.status, 422);
    assert.equal(calls.model.length, 0);
  }
});

test('if the answers cannot be read, the AI is not asked (503)', async () => {
  const error = new explain.ExplainError('unavailable', 'x');
  const {handler, calls} = setup({resultsError: error});
  const result = await send(handler, {classificationId: 'class-1'});
  assert.equal(result.status, 503);
  assert.equal(calls.model.length, 0);
});

// --------------------------------------------------------------------------
// The AI explanation
// --------------------------------------------------------------------------

test('a valid AI answer: three sections, joined text, template guidance and disclaimer', async () => {
  const {handler} = setup();
  const result = await send(handler, {classificationId: 'class-1', sessionId: 'session-secret-1', language: 'en'});
  assert.equal(result.status, 200);
  assert.deepEqual(result.body, {
    generatedBy: 'ai',
    sections: GOOD.en,
    explanationText: domainExplain.joinSections(GOOD.en),
    recommendationText: templates.en.recommendation.moderate,
    disclaimer: templates.en.disclaimer,
  });
  assert.equal(result.headers.get('Cache-Control'), 'no-store');
});

test('works in Bahasa Melayu and Mandarin', async () => {
  for (const language of ['ms', 'zh']) {
    const {handler} = setup({aiReply: reply(language)});
    const result = await send(handler, {classificationId: 'class-1', language});
    assert.equal(result.status, 200, language);
    assert.deepEqual(result.body.sections, GOOD[language]);
    assert.equal(result.body.disclaimer, templates[language].disclaimer);
  }
});

test('the AI receives the answer data, and nothing identifying', async () => {
  const {handler, calls} = setup();
  await send(handler, {classificationId: 'class-1', sessionId: 'session-secret-1'});
  const sent = JSON.stringify(calls.model);
  assert.ok(sent.includes('starsTapped'), 'attention answer data');
  assert.ok(sent.includes('itemsScored'), 'numeracy answer data');
  assert.ok(sent.includes('\\"completed\\":false'), 'literacy was not played');
  for (const secret of ['class-1', UID, 'session-secret-1', 'child-secret-1', 'result-secret', TOKEN, '2026-12-22']) {
    assert.ok(!sent.includes(secret), `${secret} leaked to the AI`);
  }
  assert.equal(calls.model[0].timeoutMs, 6000);
});

test('the AI is asked for invalid reliability and inconclusive results too', async () => {
  for (const overrides of [{reliabilityFlag: 'invalid'}, {overallIndicator: 'inconclusive'}]) {
    const {handler, calls} = setup({stored: classification(overrides)});
    await send(handler, {classificationId: 'class-1'});
    assert.equal(calls.model.length, 1, JSON.stringify(overrides));
  }
});

test('every failed check gives 503 "explanation unavailable" and is logged by name', async () => {
  const cases = [
    [reply('en', {attention: GOOD.en.attention.replace('sometimes', '7 times')}), 'invented_number', 'attention'],
    [reply('en', {numeracy: GOOD.en.numeracy.replace('is low', 'is high')}), 'indicator_mismatch', 'numeracy'],
    [JSON.stringify({literacy: GOOD.en.literacy}), 'json', undefined],
    [reply('ms'), 'language', 'literacy'],
    [42, 'json', undefined],
  ];
  for (const [aiReply, check, domain] of cases) {
    const {handler, calls} = setup({aiReply});
    const result = await send(handler, {classificationId: 'class-1'});
    assert.equal(result.status, 503, check);
    assert.deepEqual(result.body, {error: {code: 'explanation-unavailable', message: 'Explanation unavailable.'}});
    assert.equal(finished(calls).failedCheck, check);
    assert.equal(finished(calls).failedDomain, domain);
  }
});

test('AI timeout, cut-off answer and request failure give 503, logged by name', async () => {
  const timeout = Object.assign(new Error('aborted'), {name: 'AbortError'});
  const cases = [
    [timeout, 'timeout'],
    [new Error('OpenRouter output was cut off'), 'cut_off'],
    [new Error('OpenRouter HTTP 500'), 'request_failed'],
  ];
  for (const [aiError, check] of cases) {
    const {handler, calls} = setup({aiError});
    const result = await send(handler, {classificationId: 'class-1'});
    assert.equal(result.status, 503, check);
    assert.equal(result.body.error.code, 'explanation-unavailable');
    assert.equal(finished(calls).failedCheck, check);
  }
});

test('logs never contain explanation text, IDs or tokens', async () => {
  const bad = reply('en', {attention: GOOD.en.attention.replace('sometimes', '7 times')});
  for (const aiReply of [reply(), bad]) {
    const {handler, calls} = setup({aiReply});
    await send(handler, {classificationId: 'class-1', sessionId: 'session-secret-1'});
    const logged = JSON.stringify(calls.logs);
    for (const secret of ['moons or clouds', 'class-1', UID, 'session-secret-1', TOKEN]) {
      assert.ok(!logged.includes(secret), secret);
    }
  }
});

// --------------------------------------------------------------------------
// Firestore REST reader
// --------------------------------------------------------------------------

test('Firestore values are decoded into plain values', () => {
  const decoded = firestore.decodeFields({
    s: {stringValue: 'low'},
    b: {booleanValue: true},
    i: {integerValue: '42'},
    d: {doubleValue: 0.5},
    n: {nullValue: null},
    t: {timestampValue: '2026-12-16T00:00:00Z'},
    a: {arrayValue: {values: [{stringValue: 'A'}, {integerValue: '1'}]}},
    e: {arrayValue: {}},
    m: {mapValue: {fields: {x: {stringValue: 'y'}}}},
  });
  assert.deepEqual(decoded, {
    s: 'low', b: true, i: 42, d: 0.5, n: null, t: '2026-12-16T00:00:00Z', a: ['A', 1], e: [], m: {x: 'y'},
  });
});

function fakeFirestore(status, body = {}) {
  const calls = [];
  return {
    calls,
    fetchImpl: async (url, init) => {
      calls.push({url, init});
      return {ok: status >= 200 && status < 300, status, json: async () => body};
    },
  };
}

test('the classification read uses the right URL, GET and the caller\'s token', async () => {
  const fake = fakeFirestore(200, {fields: {userId: {stringValue: UID}}});
  const doc = await firestore.getClassification({
    projectId: 'fyp1-80266', classificationId: 'class-1', idToken: TOKEN, fetchImpl: fake.fetchImpl,
  });
  assert.deepEqual(doc, {userId: UID});
  assert.equal(
    fake.calls[0].url,
    'https://firestore.googleapis.com/v1/projects/fyp1-80266/databases/(default)/documents/riskClassifications/class-1',
  );
  assert.equal(fake.calls[0].init.method, 'GET');
  assert.equal(fake.calls[0].init.headers.Authorization, `Bearer ${TOKEN}`);
});

test('403 (refused by the rules) and 404 (missing) classification both return null', async () => {
  for (const status of [403, 404]) {
    const fake = fakeFirestore(status);
    const doc = await firestore.getClassification({
      projectId: 'p', classificationId: 'c', idToken: TOKEN, fetchImpl: fake.fetchImpl,
    });
    assert.equal(doc, null, String(status));
  }
});

test('the game results query: runQuery, filtered by userId AND sessionId, with the caller\'s token', async () => {
  const fake = fakeFirestore(200, [
    {readTime: '2026-12-22T05:30:00Z'},
    {document: {name: 'x', fields: {domain: {stringValue: 'attention'}, hits: {integerValue: '3'}}}},
  ]);
  const docs = await firestore.getSessionGameResults({
    projectId: 'fyp1-80266', userId: UID, sessionId: 'session-1', idToken: TOKEN, fetchImpl: fake.fetchImpl,
  });
  assert.deepEqual(docs, [{domain: 'attention', hits: 3}]);
  const call = fake.calls[0];
  assert.equal(call.url, 'https://firestore.googleapis.com/v1/projects/fyp1-80266/databases/(default)/documents:runQuery');
  assert.equal(call.init.method, 'POST');
  assert.equal(call.init.headers.Authorization, `Bearer ${TOKEN}`);
  const query = JSON.parse(call.init.body).structuredQuery;
  assert.deepEqual(query.from, [{collectionId: 'gameResults'}]);
  assert.equal(query.where.compositeFilter.op, 'AND');
  assert.deepEqual(query.where.compositeFilter.filters, [
    {fieldFilter: {field: {fieldPath: 'userId'}, op: 'EQUAL', value: {stringValue: UID}}},
    {fieldFilter: {field: {fieldPath: 'sessionId'}, op: 'EQUAL', value: {stringValue: 'session-1'}}},
  ]);
  assert.equal(query.limit, 20);
});

test('Firestore errors, network failures and timeouts become clear errors (both reads)', async () => {
  const hang = (url, init) => new Promise((resolve, reject) => {
    init.signal.addEventListener('abort', () => reject(new Error('aborted')));
  });
  const cases = [
    [fakeFirestore(401).fetchImpl, 'unauthenticated'],
    [fakeFirestore(500).fetchImpl, 'unavailable'],
    [async () => { throw new Error('offline'); }, 'unavailable'],
    [hang, 'unavailable'],
  ];
  for (const [fetchImpl, code] of cases) {
    await assert.rejects(
      firestore.getClassification({projectId: 'p', classificationId: 'c', idToken: TOKEN, fetchImpl, timeoutMs: 20}),
      (error) => error.code === code,
    );
    await assert.rejects(
      firestore.getSessionGameResults({projectId: 'p', userId: UID, sessionId: 's', idToken: TOKEN, fetchImpl, timeoutMs: 20}),
      (error) => error.code === code,
    );
  }
  // A refused or odd query is never treated as "no results".
  for (const fetchImpl of [fakeFirestore(403).fetchImpl, fakeFirestore(200, {not: 'a list'}).fetchImpl]) {
    await assert.rejects(
      firestore.getSessionGameResults({projectId: 'p', userId: UID, sessionId: 's', idToken: TOKEN, fetchImpl}),
      (error) => error.code === 'unavailable',
    );
  }
});

// --------------------------------------------------------------------------
// Real wiring, with the internet replaced by fakes
// --------------------------------------------------------------------------

const PROJECT = 'fyp1-80266';

let signerCount = 0;
async function makeSigner() {
  const kid = `k${++signerCount}`;
  const pair = await crypto.subtle.generateKey(
    {name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256'},
    true,
    ['sign', 'verify'],
  );
  const jwk = {...(await crypto.subtle.exportKey('jwk', pair.publicKey)), kid, alg: 'RS256', use: 'sig'};
  const enc = (v) => Buffer.from(JSON.stringify(v)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  async function token(uid = UID) {
    const head = enc({alg: 'RS256', kid, typ: 'JWT'});
    const body = enc({
      iss: `https://securetoken.google.com/${PROJECT}`, aud: PROJECT, sub: uid,
      iat: now - 10, auth_time: now - 10, exp: now + 3600,
    });
    const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', pair.privateKey, new TextEncoder().encode(`${head}.${body}`));
    return `${head}.${body}.${Buffer.from(sig).toString('base64url')}`;
  }
  return {jwk, token};
}

/** Plain value -> Firestore REST value. */
function encodeValue(value) {
  if (value === null || value === undefined) return {nullValue: null};
  if (typeof value === 'boolean') return {booleanValue: value};
  if (typeof value === 'number') return Number.isInteger(value) ? {integerValue: String(value)} : {doubleValue: value};
  if (Array.isArray(value)) return {arrayValue: {values: value.map(encodeValue)}};
  if (typeof value === 'object') return {mapValue: {fields: encodeFields(value)}};
  return {stringValue: String(value)};
}
function encodeFields(doc) {
  return Object.fromEntries(Object.entries(doc).map(([k, v]) => [k, encodeValue(v)]));
}

/** Replaces global fetch with fake Google, Firestore and OpenRouter. */
function fakeInternet({jwk, stored, results = gameResults(), aiReply = reply(), finishReason = 'stop'}) {
  const calls = [];
  const original = globalThis.fetch;
  globalThis.fetch = async (url, init = {}) => {
    calls.push({url: String(url), init});
    const answer = (status, body, headers = {}) =>
      new Response(JSON.stringify(body), {status, headers: {'content-type': 'application/json', ...headers}});
    if (String(url).startsWith('https://www.googleapis.com/service_accounts/v1/jwk/')) {
      return answer(200, {keys: [].concat(jwk)}, {'cache-control': 'public, max-age=3600'});
    }
    if (String(url).endsWith('documents:runQuery')) {
      return answer(200, results.map((r) => ({document: {name: 'x', fields: encodeFields(r)}})));
    }
    if (String(url).startsWith('https://firestore.googleapis.com/')) {
      return stored ? answer(200, {name: 'x', fields: encodeFields(stored)}) : answer(403, {error: {status: 'PERMISSION_DENIED'}});
    }
    if (String(url) === explain.OPENROUTER_URL) {
      return answer(200, {choices: [{finish_reason: finishReason, message: {content: aiReply}}]});
    }
    throw new Error(`unexpected request to ${url}`);
  };
  return {calls, restore: () => (globalThis.fetch = original)};
}

const ENV = {
  FIREBASE_PROJECT_ID: PROJECT,
  OPENROUTER_MODEL: 'openai/gpt-6-luna',
  OPENROUTER_API_KEY: 'test-key-not-real',
};

async function callWorker(token, body, env = ENV) {
  const response = await worker.default.fetch(
    new Request('https://worker.example/', {
      method: 'POST',
      headers: {'Content-Type': 'application/json', Authorization: `Bearer ${token}`},
      body: JSON.stringify(body),
    }),
    env,
  );
  return {status: response.status, body: await response.json()};
}

test('real wiring: token checked, both reads as the user, AI asked safely, nothing written', async () => {
  const signer = await makeSigner();
  const token = await signer.token();
  const net = fakeInternet({jwk: signer.jwk, stored: classification()});
  try {
    const result = await callWorker(token, {classificationId: 'class-1', sessionId: 'session-secret-1', language: 'en'});
    assert.equal(result.status, 200);
    assert.deepEqual(result.body.sections, GOOD.en);

    const firestoreCalls = net.calls.filter((c) => c.url.startsWith('https://firestore.googleapis.com/'));
    assert.equal(firestoreCalls.length, 2);
    for (const call of firestoreCalls) {
      assert.equal(call.init.headers.Authorization, `Bearer ${token}`);
      // Only a document GET and a read-only query; never a write or commit.
      assert.ok(call.init.method === 'GET' || call.url.endsWith(':runQuery'), call.url);
    }

    const aiCalls = net.calls.filter((c) => c.url === explain.OPENROUTER_URL);
    assert.equal(aiCalls.length, 1);
    const aiBody = JSON.parse(aiCalls[0].init.body);
    assert.equal(aiBody.model, 'openai/gpt-6-luna');
    assert.deepEqual(aiBody.provider, {data_collection: 'deny'});
    // Step 2 (22 Dec 2026): room for the answer, little hidden thinking.
    assert.equal(aiBody.max_tokens, 1200);
    assert.deepEqual(aiBody.reasoning, {effort: 'low'});
    for (const secret of [token, UID, 'class-1', 'session-secret-1', 'child-secret-1', 'result-secret']) {
      assert.ok(!aiCalls[0].init.body.includes(secret), `${secret.slice(0, 12)} leaked to the AI`);
    }
  } finally {
    net.restore();
  }
});

test('real wiring: someone else\'s classification gives 404 and no AI call', async () => {
  const signer = await makeSigner();
  const net = fakeInternet({jwk: signer.jwk, stored: null});
  try {
    const result = await callWorker(await signer.token(), {classificationId: 'class-1'});
    assert.equal(result.status, 404);
    assert.equal(net.calls.filter((c) => c.url === explain.OPENROUTER_URL).length, 0);
  } finally {
    net.restore();
  }
});

test('real wiring: a cut-off answer (finish_reason length) is "explanation unavailable"', async () => {
  const signer = await makeSigner();
  const net = fakeInternet({jwk: signer.jwk, stored: classification(), finishReason: 'length'});
  try {
    const result = await callWorker(await signer.token(), {classificationId: 'class-1'});
    assert.equal(result.status, 503);
    assert.equal(result.body.error.code, 'explanation-unavailable');
  } finally {
    net.restore();
  }
});

test('real wiring: with no API key set, the answer is "explanation unavailable"', async () => {
  const signer = await makeSigner();
  const net = fakeInternet({jwk: signer.jwk, stored: classification()});
  try {
    const result = await callWorker(await signer.token(), {classificationId: 'class-1'}, {...ENV, OPENROUTER_API_KEY: ''});
    assert.equal(result.status, 503);
    assert.equal(net.calls.filter((c) => c.url === explain.OPENROUTER_URL).length, 0);
  } finally {
    net.restore();
  }
});

// --------------------------------------------------------------------------
// CPU time estimate (Cloudflare free plan allows 10 ms per request)
//
// On Windows the process CPU clock only moves in steps of about 15.6 ms, far
// longer than one request, so single requests cannot be timed. Instead many
// requests are timed together and the total is divided by the count. The
// network is faked, so this is the Worker's own CPU work: JSON, the token
// signature check, decoding a full session's game results (30 go/no-go
// trials and 2 x 40 tap trials), building the answer data, the 8 checks and
// the safety filter. Waiting for Google, Firestore or OpenRouter is not CPU
// time and is not counted by Cloudflare either. The real figure must still
// be read from the Cloudflare dashboard after deployment.
// --------------------------------------------------------------------------

function fullSessionResults() {
  const tap = (domain) => ({
    domain, gameType: 'tap', completed: true, totalQuestions: 30, correctAnswers: 25, incorrectAnswers: 4,
    averageResponseTimeMs: 2500, missedPrompts: 1, inactivityCount: 0, createdAt: '2026-12-22T05:20:00Z',
    gameDesign: 'tap_target_v1', errorTypeCounts: {other: 4}, responseTimesMs: Array(30).fill(2500),
    trials: Array.from({length: 40}, (_, i) => ({
      round: `r${i % 3}`, item: `i${i % 34}`, kind: i < 4 ? 'practice' : i < 34 ? 'scored' : 'repeat',
      target: 'b', chosen: i % 7 === 0 ? 'd' : 'b', correct: i % 7 !== 0, responseTimeMs: 1500 + i * 90,
      early: false, errorType: i % 7 === 0 ? 'other' : null,
    })),
  });
  return [
    tap('literacy'),
    tap('numeracy'),
    {
      domain: 'attention', gameType: 'go_no_go', completed: true, totalQuestions: 30, correctAnswers: 26,
      incorrectAnswers: 2, averageResponseTimeMs: 520, missedPrompts: 2, inactivityCount: 0,
      createdAt: '2026-12-22T05:28:00Z', gameDesign: 'go_no_go_v1', hits: 19, missedStars: 2, noGoTaps: 2, fastTaps: 1,
      trials: Array.from({length: 30}, (_, i) => ({
        picture: i % 10 < 7 ? 'star' : i % 2 ? 'moon' : 'cloud', tapped: i % 5 !== 0, reactionTimeMs: i % 5 !== 0 ? 300 + i * 10 : null,
      })),
    },
  ];
}

test('CPU time per request stays well under 10 ms (local estimate)', async (t) => {
  const WARM_RUNS = 200;
  const COLD_RUNS = 20;

  const signers = [];
  for (let i = 0; i < COLD_RUNS + 1; i++) signers.push(await makeSigner());
  const tokens = [];
  for (const signer of signers) tokens.push(await signer.token());
  const net = fakeInternet({jwk: signers.map((s) => s.jwk), stored: classification(), results: fullSessionResults()});

  const cpuMsPerRequest = async (tokenFor, runs) => {
    const before = process.cpuUsage();
    for (let i = 0; i < runs; i++) {
      const result = await callWorker(tokenFor(i), {classificationId: 'class-1', sessionId: 'session-secret-1'});
      assert.equal(result.status, 200);
    }
    const used = process.cpuUsage(before);
    return (used.user + used.system) / 1000 / runs;
  };

  try {
    await cpuMsPerRequest(() => tokens[0], 20);
    const warm = await cpuMsPerRequest(() => tokens[0], WARM_RUNS);
    const coldKey = await cpuMsPerRequest((i) => tokens[i + 1], COLD_RUNS);
    t.diagnostic(
      `warm ${warm.toFixed(2)} ms/request over ${WARM_RUNS}; ` +
        `cold-key ${coldKey.toFixed(2)} ms/request over ${COLD_RUNS}`,
    );
    assert.ok(warm < 10, `warm ${warm} ms`);
  } finally {
    net.restore();
  }
});
