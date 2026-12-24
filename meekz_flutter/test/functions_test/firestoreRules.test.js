'use strict';

/**
 * Firestore security rule tests (firestore.rules), run against the local
 * Firestore emulator only. They use the fake project "demo-meekz", so the
 * real fyp1-80266 database is never touched, and fake unsigned sign-in
 * tokens, which only the emulator accepts.
 *
 * Run (needs Java 21+ for the emulator):
 *   firebase emulators:exec --only firestore --project demo-meekz
 *     "node --test test/functions_test/firestoreRules.test.js"
 *
 * Without a running emulator (FIRESTORE_EMULATOR_HOST unset) every test is
 * skipped, so the normal `node --test` run is not affected.
 */

const test = require('node:test');
const assert = require('node:assert/strict');

const HOST = process.env.FIRESTORE_EMULATOR_HOST;
const PROJECT = 'demo-meekz';
const BASE = HOST ? `http://${HOST}/v1/projects/${PROJECT}/databases/(default)/documents` : '';
const skip = HOST ? false : 'Firestore emulator not running (FIRESTORE_EMULATOR_HOST unset)';

const OWNER = 'owner-uid';
const STRANGER = 'stranger-uid';

/** Unsigned token the emulator accepts as a signed-in user. */
function tokenFor(uid) {
  const enc = (v) => Buffer.from(JSON.stringify(v)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  const header = enc({alg: 'none', typ: 'JWT'});
  const payload = enc({
    iss: `https://securetoken.google.com/${PROJECT}`,
    aud: PROJECT,
    sub: uid,
    user_id: uid,
    iat: now,
    auth_time: now,
    exp: now + 3600,
    firebase: {sign_in_provider: 'password', identities: {}},
  });
  return `${header}.${payload}.`;
}

function encodeFields(doc) {
  const fields = {};
  for (const [key, value] of Object.entries(doc)) {
    if (Array.isArray(value)) {
      fields[key] = {arrayValue: {values: value.map((v) => ({stringValue: v}))}};
    } else if (value !== null && typeof value === 'object') {
      fields[key] = {mapValue: encodeFields(value)};
    } else if (typeof value === 'boolean') {
      fields[key] = {booleanValue: value};
    } else if (typeof value === 'number') {
      fields[key] = Number.isInteger(value) ? {integerValue: String(value)} : {doubleValue: value};
    } else {
      fields[key] = {stringValue: value};
    }
  }
  return {fields};
}

/** Sends a request as `who`: a uid, 'owner-bypass' (admin), or null (signed out). */
async function rest(method, path, who, body) {
  const headers = {'Content-Type': 'application/json'};
  if (who === 'owner-bypass') {
    headers.Authorization = 'Bearer owner';
  } else if (who) {
    headers.Authorization = `Bearer ${tokenFor(who)}`;
  }
  const response = await fetch(`${BASE}/${path}`, {
    method,
    headers,
    body: body ? JSON.stringify(encodeFields(body)) : undefined,
  });
  return response.status;
}

const create = (collection, id, doc, who) =>
  rest('POST', `${collection}?documentId=${id}`, who, doc);
const replace = (collection, id, doc, who) => rest('PATCH', `${collection}/${id}`, who, doc);
const read = (collection, id, who) => rest('GET', `${collection}/${id}`, who);
const remove = (collection, id, who) => rest('DELETE', `${collection}/${id}`, who);

function summary(overrides = {}) {
  return {
    summaryId: 's1',
    userId: OWNER,
    sessionId: 'session-1',
    childId: 'child-1',
    explanationText: 'A short, calm explanation.',
    recommendationText: 'Continue everyday learning activities.',
    generatedBy: 'ai',
    disclaimer: 'This is a preliminary screening indicator, not a diagnosis.',
    ...overrides,
  };
}

function classification(overrides = {}) {
  return {
    classificationId: 'c1',
    userId: OWNER,
    sessionId: 'session-1',
    childId: 'child-1',
    literacyIndicator: 'moderate',
    numeracyIndicator: 'low',
    attentionIndicator: 'moderate',
    overallIndicator: 'moderate',
    reliabilityFlag: 'valid',
    reasonCodes: ['ACCURACY_MODERATE'],
    disclaimer: 'This is a preliminary screening indicator, not a diagnosis.',
    ...overrides,
  };
}

const ALLOWED = 200;
const DENIED = 403;

test.beforeEach(async () => {
  if (!HOST) return;
  // Wipe the emulator's data so every test starts empty.
  await fetch(`http://${HOST}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, {
    method: 'DELETE',
  });
});

// --- resultSummaries: create --------------------------------------------

test('owner can CREATE a summary with generatedBy "ai" (the new rule)', {skip}, async () => {
  assert.equal(await create('resultSummaries', 's1', summary(), OWNER), ALLOWED);
});

test('owner can still create "template" and "rule_based" summaries', {skip}, async () => {
  assert.equal(await create('resultSummaries', 's1', summary({generatedBy: 'template'}), OWNER), ALLOWED);
  assert.equal(
    await create('resultSummaries', 's2', summary({summaryId: 's2', generatedBy: 'rule_based'}), OWNER),
    ALLOWED
  );
});

test('an unknown generatedBy value is refused on create', {skip}, async () => {
  assert.equal(await create('resultSummaries', 's1', summary({generatedBy: 'gpt'}), OWNER), DENIED);
});

test('nobody can create a summary in someone else\'s name', {skip}, async () => {
  assert.equal(await create('resultSummaries', 's1', summary(), STRANGER), DENIED);
});

test('a signed-out caller cannot create a summary', {skip}, async () => {
  assert.equal(await create('resultSummaries', 's1', summary(), null), DENIED);
});

test('summaryId must match the document ID', {skip}, async () => {
  assert.equal(await create('resultSummaries', 'other-id', summary(), OWNER), DENIED);
});

// The per-domain AI summary the app saves since 22 Dec 2026: fixed ID
// ai_<classificationId>, plus classificationId and domainExplanations.
function domainSummary(overrides = {}) {
  return summary({
    summaryId: 'ai_c1',
    classificationId: 'c1',
    domainExplanations: {
      literacy: 'Literacy section.',
      numeracy: 'Numeracy section.',
      attention: 'Attention section.',
    },
    ...overrides,
  });
}

test('owner can CREATE a per-domain AI summary under ai_<classificationId>', {skip}, async () => {
  assert.equal(await create('resultSummaries', 'ai_c1', domainSummary(), OWNER), ALLOWED);
  assert.equal(await read('resultSummaries', 'ai_c1', OWNER), ALLOWED);
});

test('a saved per-domain AI summary cannot be overwritten (no duplicates, no edits)', {skip}, async () => {
  assert.equal(await create('resultSummaries', 'ai_c1', domainSummary(), OWNER), ALLOWED);
  assert.equal(
    await replace('resultSummaries', 'ai_c1',
      domainSummary({domainExplanations: {literacy: 'x.', numeracy: 'y.', attention: 'z.'}}), OWNER),
    DENIED
  );
  assert.equal(await read('resultSummaries', 'ai_c1', STRANGER), DENIED);
});

// --- resultSummaries: update and delete ----------------------------------

test('an "ai" summary cannot be edited, even by its owner', {skip}, async () => {
  assert.equal(await create('resultSummaries', 's1', summary(), 'owner-bypass'), ALLOWED);
  assert.equal(
    await replace('resultSummaries', 's1', summary({explanationText: 'Changed.'}), OWNER),
    DENIED
  );
});

test('a template summary cannot be relabelled "ai"', {skip}, async () => {
  assert.equal(await create('resultSummaries', 's1', summary({generatedBy: 'template'}), 'owner-bypass'), ALLOWED);
  assert.equal(await replace('resultSummaries', 's1', summary({generatedBy: 'ai'}), OWNER), DENIED);
});

test('a template summary can still be updated by its owner (unchanged behaviour)', {skip}, async () => {
  assert.equal(await create('resultSummaries', 's1', summary({generatedBy: 'template'}), 'owner-bypass'), ALLOWED);
  assert.equal(
    await replace('resultSummaries', 's1', summary({generatedBy: 'template', explanationText: 'New.'}), OWNER),
    ALLOWED
  );
});

// Deletion (app completion, 21 Dec 2026): the owner may delete their own
// data ("Delete permanently", account deletion); nobody else may.
test('only the owner can delete a summary', {skip}, async () => {
  assert.equal(await create('resultSummaries', 's1', summary(), 'owner-bypass'), ALLOWED);
  assert.equal(await remove('resultSummaries', 's1', STRANGER), DENIED);
  assert.equal(await remove('resultSummaries', 's1', null), DENIED);
  assert.equal(await remove('resultSummaries', 's1', OWNER), ALLOWED);
  assert.equal(await read('resultSummaries', 's1', 'owner-bypass'), 404);
});

// --- reads ----------------------------------------------------------------

test('only the owner can read a summary', {skip}, async () => {
  assert.equal(await create('resultSummaries', 's1', summary(), 'owner-bypass'), ALLOWED);
  assert.equal(await read('resultSummaries', 's1', OWNER), ALLOWED);
  assert.equal(await read('resultSummaries', 's1', STRANGER), DENIED);
  assert.equal(await read('resultSummaries', 's1', null), DENIED);
});

test('what the Worker relies on: classification reads are owner-only, and a missing one is also refused', {skip}, async () => {
  assert.equal(await create('riskClassifications', 'c1', classification(), 'owner-bypass'), ALLOWED);
  assert.equal(await read('riskClassifications', 'c1', OWNER), ALLOWED);
  assert.equal(await read('riskClassifications', 'c1', STRANGER), DENIED);
  // The Worker treats 403 and 404 the same; this records which one Firestore gives.
  assert.equal(await read('riskClassifications', 'does-not-exist', OWNER), DENIED);
});

// --- deletion of a child's data and of an account ---------------------------

const OWNED = {
  children: {childId: 'k1', userId: OWNER, nameOrNickname: 'Test', age: 7, preferredLanguage: 'ms', isDeleted: false},
  screeningSessions: {sessionId: 'k1', userId: OWNER, childId: 'child-1', language: 'ms', status: 'completed', consentConfirmed: true, domainsCompleted: []},
  gameResults: {resultId: 'k1', userId: OWNER, sessionId: 'session-1', childId: 'child-1', domain: 'literacy'},
  riskClassifications: classification({classificationId: 'k1'}),
  resultSummaries: summary({summaryId: 'k1'}),
};

for (const [collection, doc] of Object.entries(OWNED)) {
  test(`${collection}: the owner can delete their own document`, {skip}, async () => {
    assert.equal(await create(collection, 'k1', doc, 'owner-bypass'), ALLOWED);
    assert.equal(await remove(collection, 'k1', OWNER), ALLOWED);
    assert.equal(await read(collection, 'k1', 'owner-bypass'), 404);
  });

  test(`${collection}: another user cannot delete it`, {skip}, async () => {
    assert.equal(await create(collection, 'k1', doc, 'owner-bypass'), ALLOWED);
    assert.equal(await remove(collection, 'k1', STRANGER), DENIED);
    assert.equal(await read(collection, 'k1', 'owner-bypass'), ALLOWED);
  });

  test(`${collection}: a signed-out caller cannot delete it`, {skip}, async () => {
    assert.equal(await create(collection, 'k1', doc, 'owner-bypass'), ALLOWED);
    assert.equal(await remove(collection, 'k1', null), DENIED);
    assert.equal(await read(collection, 'k1', 'owner-bypass'), ALLOWED);
  });
}

test('users: an adult can delete their own profile, and only their own', {skip}, async () => {
  const profile = {userId: OWNER, name: 'Test', email: 'test@example.test', role: 'parent', consentAccepted: true};
  assert.equal(await create('users', OWNER, profile, 'owner-bypass'), ALLOWED);
  assert.equal(await remove('users', OWNER, STRANGER), DENIED);
  assert.equal(await remove('users', OWNER, null), DENIED);
  assert.equal(await remove('users', OWNER, OWNER), ALLOWED);
});

test('children: the owner can mark a child for deletion (deletionPending)', {skip}, async () => {
  assert.equal(await create('children', 'k1', OWNED.children, 'owner-bypass'), ALLOWED);
  const marked = {...OWNED.children, isDeleted: true, deletionPending: true};
  assert.equal(await replace('children', 'k1', marked, STRANGER), DENIED);
  assert.equal(await replace('children', 'k1', marked, OWNER), ALLOWED);
});

test('gameResults still cannot be edited, even by their owner', {skip}, async () => {
  assert.equal(await create('gameResults', 'k1', OWNED.gameResults, 'owner-bypass'), ALLOWED);
  assert.equal(await replace('gameResults', 'k1', {...OWNED.gameResults, domain: 'numeracy'}, OWNER), DENIED);
});
