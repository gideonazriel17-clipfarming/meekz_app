'use strict';

/**
 * Tests for the Cloudflare Worker request handler
 * (explanation_worker/src/index.js) and its Firestore REST reader
 * (explanation_worker/src/firestore.js). No network is used.
 */

const test = require('node:test');
const assert = require('node:assert/strict');

const UID = 'user-abc';
const TOKEN = 'header.payload.signature';
const GOOD_EN =
  'The activities show moderate learning-related indicators in reading and attention, and low indicators in numbers. These are early indicators only, so please read them gently.';
const GOOD_MS =
  'Aktiviti menunjukkan petunjuk pembelajaran yang sederhana dalam bacaan dan perhatian, manakala petunjuk nombor adalah rendah. Ini hanyalah petunjuk awal sahaja.';
const GOOD_ZH =
  '已完成的活动显示，阅读和注意力方面的学习相关指标为中等，数字方面较低。这些只是初步指标，请温和地看待。';

let worker;
let firestore;
let explain;
let templates;

test.before(async () => {
  worker = await import('../../explanation_worker/src/index.js');
  firestore = await import('../../explanation_worker/src/firestore.js');
  explain = await import('../../explanation_worker/src/explain.js');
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

/** A handler with a fake token check, fake Firestore and fake AI. */
function setup({stored = classification(), aiReply = GOOD_EN, aiError = null, tokenOk = true} = {}) {
  const calls = {model: [], reads: [], logs: []};
  const handler = worker.createHandler({
    verifyToken: async (token) => {
      if (!tokenOk || token !== TOKEN) {
        const error = new Error('bad');
        error.name = 'AuthError';
        throw error;
      }
      return {uid: UID};
    },
    getClassification: async (id, idToken) => {
      calls.reads.push({id, idToken});
      return typeof stored === 'function' ? stored(id) : stored;
    },
    callModel: async (args) => {
      calls.model.push(args);
      if (aiError) {
        throw aiError;
      }
      return aiReply;
    },
    log: (event, fields) => calls.logs.push({event, ...fields}),
  });
  return {handler, calls};
}

function request(body, {method = 'POST', token = TOKEN} = {}) {
  const headers = {'Content-Type': 'application/json'};
  if (token !== null) {
    headers.Authorization = `Bearer ${token}`;
  }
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
    assert.equal(calls.reads.length, 0);
    assert.equal(calls.model.length, 0);
  }
});

test('bad input gives 400', async () => {
  const bodies = [
    'not json',
    {},
    {classificationId: 'a/b'},
    {classificationId: 'class-1', language: 'fr'},
    {classificationId: 'x'.repeat(3000)},
  ];
  for (const body of bodies) {
    const {handler, calls} = setup();
    const result = await send(handler, body);
    assert.equal(result.status, 400, JSON.stringify(body).slice(0, 40));
    assert.equal(result.body.error.code, 'invalid-argument');
    assert.equal(calls.model.length, 0);
  }
});

test('language defaults to English', async () => {
  const {handler} = setup();
  const result = await send(handler, {classificationId: 'class-1'});
  assert.equal(result.status, 200);
  assert.equal(result.body.recommendationText, templates.en.recommendation.moderate);
});

// --------------------------------------------------------------------------
// Ownership
// --------------------------------------------------------------------------

test('Firestore is read with the caller\'s own token', async () => {
  const {handler, calls} = setup();
  await send(handler, {classificationId: 'class-1'});
  assert.deepEqual(calls.reads, [{id: 'class-1', idToken: TOKEN}]);
});

test('missing, refused and another user\'s classification all give the same 404', async () => {
  const cases = [null, classification({userId: 'someone-else'}), classification({userId: undefined})];
  const answers = [];
  for (const stored of cases) {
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

// --------------------------------------------------------------------------
// AI and fallback paths
// --------------------------------------------------------------------------

test('safe AI text is used, with template guidance and disclaimer', async () => {
  const {handler} = setup();
  const result = await send(handler, {classificationId: 'class-1', language: 'en'});
  assert.equal(result.status, 200);
  assert.deepEqual(result.body, {
    generatedBy: 'ai',
    explanationText: GOOD_EN,
    recommendationText: templates.en.recommendation.moderate,
    disclaimer: templates.en.disclaimer,
  });
});

test('works in Bahasa Melayu and Mandarin', async () => {
  for (const [language, reply] of [['ms', GOOD_MS], ['zh', GOOD_ZH]]) {
    const {handler} = setup({aiReply: reply});
    const result = await send(handler, {classificationId: 'class-1', language});
    assert.equal(result.body.generatedBy, 'ai', language);
    assert.equal(result.body.explanationText, reply);
    assert.equal(result.body.disclaimer, templates[language].disclaimer);
  }
});

test('the answer contains no IDs and nothing to write', async () => {
  const {handler} = setup();
  const result = await send(handler, {classificationId: 'class-1'});
  assert.deepEqual(Object.keys(result.body).sort(), [
    'disclaimer',
    'explanationText',
    'generatedBy',
    'recommendationText',
  ]);
  assert.equal(result.headers.get('Cache-Control'), 'no-store');
});

test('nothing identifying is ever sent to the AI', async () => {
  const {handler, calls} = setup();
  await send(handler, {classificationId: 'class-1'});
  const sent = JSON.stringify(calls.model);
  for (const secret of ['class-1', UID, 'session-secret-1', 'child-secret-1', TOKEN]) {
    assert.ok(!sent.includes(secret), `${secret} leaked to the AI`);
  }
  assert.equal(calls.model[0].timeoutMs, 6000);
});

test('AI failure and AI timeout fall back to the template', async () => {
  const timeout = new Error('aborted');
  timeout.name = 'AbortError';
  for (const [aiError, reason] of [[new Error('HTTP 500'), 'request_failed'], [timeout, 'timeout']]) {
    const {handler, calls} = setup({aiError});
    const result = await send(handler, {classificationId: 'class-1'});
    assert.equal(result.status, 200);
    assert.equal(result.body.generatedBy, 'template');
    assert.equal(result.body.explanationText, templates.en.explanation.moderate);
    const finished = calls.logs.find((entry) => entry.event === 'ai_attempt_finished');
    assert.equal(finished.fallbackReason, reason);
  }
});

test('unsafe, wrong-language, markdown and cut-off AI text falls back to the template', async () => {
  const bad = [
    ['The child was diagnosed with a reading difficulty during these activities today.', 'unsafe'],
    ['The activities show moderate indicators 中文 in reading and attention today. Please read gently.', 'language'],
    ['The activities show **moderate** indicators in reading and attention today. Read gently.', 'format'],
    ['The activities show moderate learning-related indicators in reading and attention, and', 'incomplete'],
    [42, 'empty'],
  ];
  for (const [aiReply, reason] of bad) {
    const {handler, calls} = setup({aiReply});
    const result = await send(handler, {classificationId: 'class-1', language: 'en'});
    assert.equal(result.body.generatedBy, 'template', reason);
    assert.equal(result.body.explanationText, templates.en.explanation.moderate);
    const finished = calls.logs.find((entry) => entry.event === 'ai_attempt_finished');
    assert.equal(finished.fallbackReason, `rejected_${reason}`);
  }
});

test('invalid reliability or inconclusive results never call the AI', async () => {
  for (const overrides of [{reliabilityFlag: 'invalid'}, {overallIndicator: 'inconclusive'}]) {
    const {handler, calls} = setup({stored: classification(overrides)});
    const result = await send(handler, {classificationId: 'class-1'});
    assert.equal(result.body.generatedBy, 'template');
    assert.equal(result.body.explanationText, templates.en.explanation.inconclusive);
    assert.equal(calls.model.length, 0);
  }
});

test('caution results use the AI with the caution template guidance', async () => {
  const {handler, calls} = setup({stored: classification({reliabilityFlag: 'caution'})});
  const result = await send(handler, {classificationId: 'class-1'});
  assert.equal(calls.model.length, 1);
  assert.equal(result.body.generatedBy, 'ai');
  assert.equal(result.body.recommendationText, templates.en.recommendation.caution);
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
    s: 'low',
    b: true,
    i: 42,
    d: 0.5,
    n: null,
    t: '2026-12-16T00:00:00Z',
    a: ['A', 1],
    e: [],
    m: {x: 'y'},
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

test('the REST read uses the right URL, GET and the caller\'s token', async () => {
  const fake = fakeFirestore(200, {fields: {userId: {stringValue: UID}}});
  const doc = await firestore.getClassification({
    projectId: 'fyp1-80266',
    classificationId: 'class-1',
    idToken: TOKEN,
    fetchImpl: fake.fetchImpl,
  });
  assert.deepEqual(doc, {userId: UID});
  assert.equal(
    fake.calls[0].url,
    'https://firestore.googleapis.com/v1/projects/fyp1-80266/databases/(default)/documents/riskClassifications/class-1'
  );
  assert.equal(fake.calls[0].init.method, 'GET');
  assert.equal(fake.calls[0].init.headers.Authorization, `Bearer ${TOKEN}`);
});

test('403 (refused by the rules) and 404 (missing) both return null', async () => {
  for (const status of [403, 404]) {
    const fake = fakeFirestore(status);
    const doc = await firestore.getClassification({
      projectId: 'p',
      classificationId: 'c',
      idToken: TOKEN,
      fetchImpl: fake.fetchImpl,
    });
    assert.equal(doc, null, String(status));
  }
});

test('Firestore errors, network failures and timeouts become clear errors', async () => {
  const cases = [
    [fakeFirestore(401).fetchImpl, 'unauthenticated'],
    [fakeFirestore(500).fetchImpl, 'unavailable'],
    [async () => { throw new Error('offline'); }, 'unavailable'],
    [
      (url, init) =>
        new Promise((resolve, reject) => {
          init.signal.addEventListener('abort', () => reject(new Error('aborted')));
        }),
      'unavailable',
    ],
  ];
  for (const [fetchImpl, code] of cases) {
    await assert.rejects(
      firestore.getClassification({projectId: 'p', classificationId: 'c', idToken: TOKEN, fetchImpl, timeoutMs: 20}),
      (error) => error.code === code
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
    ['sign', 'verify']
  );
  const jwk = {...(await crypto.subtle.exportKey('jwk', pair.publicKey)), kid, alg: 'RS256', use: 'sig'};
  const enc = (v) => Buffer.from(JSON.stringify(v)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  async function token(uid = UID) {
    const head = enc({alg: 'RS256', kid, typ: 'JWT'});
    const body = enc({
      iss: `https://securetoken.google.com/${PROJECT}`,
      aud: PROJECT,
      sub: uid,
      iat: now - 10,
      auth_time: now - 10,
      exp: now + 3600,
    });
    const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', pair.privateKey, new TextEncoder().encode(`${head}.${body}`));
    return `${head}.${body}.${Buffer.from(sig).toString('base64url')}`;
  }
  return {jwk, token};
}

function firestoreDoc(doc) {
  const fields = {};
  for (const [key, value] of Object.entries(doc)) {
    fields[key] = Array.isArray(value)
      ? {arrayValue: {values: value.map((v) => ({stringValue: v}))}}
      : {stringValue: value};
  }
  return {name: 'projects/x/documents/riskClassifications/class-1', fields};
}

/** Replaces global fetch with fake Google, Firestore and OpenRouter. */
function fakeInternet({jwk, stored, aiReply = GOOD_EN, finishReason = 'stop'}) {
  const calls = [];
  const original = globalThis.fetch;
  globalThis.fetch = async (url, init = {}) => {
    calls.push({url: String(url), init});
    const reply = (status, body, headers = {}) =>
      new Response(JSON.stringify(body), {status, headers: {'content-type': 'application/json', ...headers}});
    if (String(url).startsWith('https://www.googleapis.com/service_accounts/v1/jwk/')) {
      return reply(200, {keys: [].concat(jwk)}, {'cache-control': 'public, max-age=3600'});
    }
    if (String(url).startsWith('https://firestore.googleapis.com/')) {
      return stored ? reply(200, firestoreDoc(stored)) : reply(403, {error: {status: 'PERMISSION_DENIED'}});
    }
    if (String(url) === explain.OPENROUTER_URL) {
      return reply(200, {choices: [{finish_reason: finishReason, message: {content: aiReply}}]});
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
    env
  );
  return {status: response.status, body: await response.json()};
}

test('real wiring: token checked, Firestore read as the user, AI asked safely, nothing written', async () => {
  const signer = await makeSigner();
  const token = await signer.token();
  const net = fakeInternet({jwk: signer.jwk, stored: classification()});
  try {
    const result = await callWorker(token, {classificationId: 'class-1', language: 'en'});
    assert.equal(result.status, 200);
    assert.equal(result.body.generatedBy, 'ai');

    const firestoreCalls = net.calls.filter((c) => c.url.startsWith('https://firestore.googleapis.com/'));
    assert.equal(firestoreCalls.length, 1);
    assert.equal(firestoreCalls[0].init.method, 'GET', 'only reads, never writes');
    assert.equal(firestoreCalls[0].init.headers.Authorization, `Bearer ${token}`);

    const aiCalls = net.calls.filter((c) => c.url === explain.OPENROUTER_URL);
    assert.equal(aiCalls.length, 1);
    const aiBody = JSON.parse(aiCalls[0].init.body);
    assert.equal(aiBody.model, 'openai/gpt-6-luna');
    assert.deepEqual(aiBody.provider, {data_collection: 'deny'});
    assert.equal(aiCalls[0].init.headers.Authorization, 'Bearer test-key-not-real');
    for (const secret of [token, UID, 'class-1', 'session-secret-1', 'child-secret-1']) {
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

test('real wiring: a cut-off answer (finish_reason length) uses the template', async () => {
  const signer = await makeSigner();
  const net = fakeInternet({jwk: signer.jwk, stored: classification(), finishReason: 'length'});
  try {
    const result = await callWorker(await signer.token(), {classificationId: 'class-1'});
    assert.equal(result.body.generatedBy, 'template');
  } finally {
    net.restore();
  }
});

test('real wiring: with no API key set, the template is used', async () => {
  const signer = await makeSigner();
  const net = fakeInternet({jwk: signer.jwk, stored: classification()});
  try {
    const result = await callWorker(await signer.token(), {classificationId: 'class-1'}, {...ENV, OPENROUTER_API_KEY: ''});
    assert.equal(result.status, 200);
    assert.equal(result.body.generatedBy, 'template');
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
// signature check, the text checks and the safety filter. Waiting for
// Google, Firestore or OpenRouter is not CPU time and is not counted by
// Cloudflare either. The real figure must still be read from the Cloudflare
// dashboard after deployment.
// --------------------------------------------------------------------------

test('CPU time per request stays well under 10 ms (local estimate)', async (t) => {
  const WARM_RUNS = 200;
  const COLD_RUNS = 20;

  // Prepare every key and token first, so that work is not measured.
  const signers = [];
  for (let i = 0; i < COLD_RUNS + 1; i++) {
    signers.push(await makeSigner());
  }
  const tokens = [];
  for (const signer of signers) {
    tokens.push(await signer.token());
  }
  const net = fakeInternet({jwk: signers.map((s) => s.jwk), stored: classification()});

  const cpuMsPerRequest = async (tokenFor, runs) => {
    const before = process.cpuUsage();
    for (let i = 0; i < runs; i++) {
      const result = await callWorker(tokenFor(i), {classificationId: 'class-1'});
      assert.equal(result.status, 200);
      assert.equal(result.body.generatedBy, 'ai');
    }
    const used = process.cpuUsage(before);
    return (used.user + used.system) / 1000 / runs;
  };

  try {
    // Warm up the JavaScript engine, then measure the normal case:
    // Google's key is already cached.
    await cpuMsPerRequest(() => tokens[0], 20);
    const warm = await cpuMsPerRequest(() => tokens[0], WARM_RUNS);
    // Cold-key case: every request uses a key ID not seen before, so the
    // Worker downloads and imports Google's keys again each time.
    const coldKey = await cpuMsPerRequest((i) => tokens[i + 1], COLD_RUNS);

    t.diagnostic(
      `warm ${warm.toFixed(2)} ms/request over ${WARM_RUNS}; ` +
        `cold-key ${coldKey.toFixed(2)} ms/request over ${COLD_RUNS}`
    );
    assert.ok(warm < 10, `warm ${warm} ms`);
  } finally {
    net.restore();
  }
});
