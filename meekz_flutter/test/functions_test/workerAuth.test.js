'use strict';

/**
 * Tests for explanation_worker/src/auth.js (Firebase ID token verification).
 *
 * The tests play the part of Google: they create RSA key pairs, sign tokens
 * and serve the public keys from a fake key endpoint. No network is used.
 */

const test = require('node:test');
const assert = require('node:assert/strict');

const PROJECT = 'fyp1-80266';
const NOW_MS = Date.UTC(2026, 11, 16, 12, 0, 0);
const NOW = Math.floor(NOW_MS / 1000);

let auth;
let googleKey; // the "real" Google signing key
let otherKey; // an attacker's key

async function makeKeyPair(kid) {
  const pair = await crypto.subtle.generateKey(
    {
      name: 'RSASSA-PKCS1-v1_5',
      modulusLength: 2048,
      publicExponent: new Uint8Array([1, 0, 1]),
      hash: 'SHA-256',
    },
    true,
    ['sign', 'verify']
  );
  const jwk = await crypto.subtle.exportKey('jwk', pair.publicKey);
  return {kid, privateKey: pair.privateKey, jwk: {...jwk, kid, alg: 'RS256', use: 'sig'}};
}

const b64url = (bytes) => Buffer.from(bytes).toString('base64url');
const encodeJson = (value) => b64url(Buffer.from(JSON.stringify(value)));

function claims(overrides = {}) {
  return {
    iss: `https://securetoken.google.com/${PROJECT}`,
    aud: PROJECT,
    sub: 'user-abc',
    user_id: 'user-abc',
    iat: NOW - 60,
    auth_time: NOW - 120,
    exp: NOW + 3600,
    ...overrides,
  };
}

async function sign({key = googleKey, header = {}, payload = claims()} = {}) {
  const head = encodeJson({alg: 'RS256', kid: key.kid, typ: 'JWT', ...header});
  const body = encodeJson(payload);
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key.privateKey,
    new TextEncoder().encode(`${head}.${body}`)
  );
  return `${head}.${body}.${b64url(new Uint8Array(signature))}`;
}

/** A fake Google key endpoint that counts how often it is called. */
function fakeGoogle({keys = () => [googleKey.jwk], ok = true, maxAge = 3600, fail = false} = {}) {
  const calls = [];
  const fetchImpl = async (url) => {
    calls.push(url);
    if (fail) {
      throw new Error('network down');
    }
    return {
      ok,
      status: ok ? 200 : 500,
      headers: new Headers({'cache-control': `public, max-age=${maxAge}`}),
      json: async () => ({keys: keys()}),
    };
  };
  return {fetchImpl, calls};
}

function verifier({google = fakeGoogle(), now = () => NOW_MS} = {}) {
  return auth.createTokenVerifier({projectId: PROJECT, fetchImpl: google.fetchImpl, now});
}

async function rejects(promise, reason) {
  await assert.rejects(promise, (error) => {
    assert.equal(error.name, 'AuthError');
    assert.equal(error.code, 'unauthenticated');
    assert.equal(error.reason, reason);
    return true;
  });
}

test.before(async () => {
  auth = await import('../../explanation_worker/src/auth.js');
  googleKey = await makeKeyPair('google-key-1');
  otherKey = await makeKeyPair('google-key-1'); // same kid, different key
});

test('a valid token is accepted and gives the user ID', async () => {
  const result = await verifier()(await sign());
  assert.deepEqual(result, {uid: 'user-abc'});
});

test('the key endpoint is Google\'s securetoken JWK list', async () => {
  const google = fakeGoogle();
  await verifier({google})(await sign());
  assert.deepEqual(google.calls, [
    'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com',
  ]);
});

test('an expired token is rejected', async () => {
  await rejects(verifier()(await sign({payload: claims({exp: NOW - 1})})), 'expired');
  await rejects(verifier()(await sign({payload: claims({exp: NOW})})), 'expired');
});

test('a token for another Firebase project (wrong audience) is rejected', async () => {
  await rejects(
    verifier()(await sign({payload: claims({aud: 'some-other-project'})})),
    'wrong_audience'
  );
});

test('a token from the wrong issuer is rejected', async () => {
  await rejects(
    verifier()(await sign({payload: claims({iss: 'https://securetoken.google.com/other'})})),
    'wrong_issuer'
  );
  await rejects(
    verifier()(await sign({payload: claims({iss: 'https://evil.example.com/fyp1-80266'})})),
    'wrong_issuer'
  );
});

test('a token signed with the wrong key (wrong signature) is rejected', async () => {
  // Same key ID as Google's, but signed by a different private key.
  await rejects(verifier()(await sign({key: otherKey})), 'bad_signature');
});

test('a token whose payload was changed after signing is rejected', async () => {
  const [head, , signature] = (await sign()).split('.');
  const forged = encodeJson(claims({sub: 'someone-else'}));
  await rejects(verifier()(`${head}.${forged}.${signature}`), 'bad_signature');
});

test('a token with no signature or alg "none" is rejected', async () => {
  const none = encodeJson({alg: 'none', kid: 'google-key-1'});
  const body = encodeJson(claims());
  // alg "none" is refused before the signature is even looked at.
  await rejects(verifier()(`${none}.${body}.`), 'wrong_algorithm');
  await rejects(verifier()(`${none}.${body}.abc`), 'wrong_algorithm');
  // Claiming RS256 but leaving the signature empty is refused too.
  const rs256 = encodeJson({alg: 'RS256', kid: 'google-key-1'});
  await rejects(verifier()(`${rs256}.${body}.`), 'malformed');
});

test('a token using a different algorithm is rejected', async () => {
  const head = encodeJson({alg: 'HS256', kid: 'google-key-1'});
  await rejects(verifier()(`${head}.${encodeJson(claims())}.abc`), 'wrong_algorithm');
});

test('a token with an unknown key ID is rejected', async () => {
  const stranger = await makeKeyPair('not-a-google-key');
  await rejects(verifier()(await sign({key: stranger})), 'unknown_key');
});

test('missing, empty and garbage tokens are rejected', async () => {
  await rejects(verifier()(undefined), 'missing');
  await rejects(verifier()(''), 'missing');
  await rejects(verifier()('not-a-token'), 'malformed');
  await rejects(verifier()('a.b'), 'malformed');
  await rejects(verifier()('a.b.c.d'), 'malformed');
  await rejects(verifier()('%%%.###.$$$'), 'malformed');
  await rejects(verifier()(`${b64url(Buffer.from('not json'))}.e30.abc`), 'malformed');
});

test('a token without a user ID is rejected', async () => {
  await rejects(verifier()(await sign({payload: claims({sub: ''})})), 'no_user');
  await rejects(verifier()(await sign({payload: claims({sub: undefined})})), 'no_user');
  await rejects(verifier()(await sign({payload: claims({sub: 'x'.repeat(129)})})), 'no_user');
});

test('a token issued or signed in in the future is rejected (beyond 60 s skew)', async () => {
  await rejects(verifier()(await sign({payload: claims({iat: NOW + 120})})), 'issued_in_future');
  await rejects(verifier()(await sign({payload: claims({auth_time: NOW + 120})})), 'bad_auth_time');
  // Small clock differences are tolerated.
  const ok = await verifier()(await sign({payload: claims({iat: NOW + 30})}));
  assert.equal(ok.uid, 'user-abc');
});

test('if Google\'s keys cannot be fetched, the token is rejected (fails closed)', async () => {
  await rejects(verifier({google: fakeGoogle({fail: true})})(await sign()), 'keys_unavailable');
  await rejects(verifier({google: fakeGoogle({ok: false})})(await sign()), 'keys_unavailable');
});

test('Google\'s keys are cached, refreshed after max-age and on key rotation', async () => {
  let clock = NOW_MS;
  let served = [googleKey.jwk];
  const google = fakeGoogle({keys: () => served, maxAge: 600});
  const verify = verifier({google, now: () => clock});

  await verify(await sign());
  await verify(await sign());
  assert.equal(google.calls.length, 1, 'second request uses the cache');

  clock += 601 * 1000;
  await verify(await sign({payload: claims({iat: NOW + 600, exp: NOW + 4000})}));
  assert.equal(google.calls.length, 2, 'refreshed after max-age');

  // Google rotates in a new key: an unknown kid triggers one refresh.
  const rotated = await makeKeyPair('google-key-2');
  served = [googleKey.jwk, rotated.jwk];
  const result = await verify(
    await sign({key: rotated, payload: claims({iat: NOW + 600, exp: NOW + 4000})})
  );
  assert.equal(result.uid, 'user-abc');
  assert.equal(google.calls.length, 3, 'refreshed once for the new key');
});

test('error messages never contain the token', async () => {
  const token = await sign({payload: claims({aud: 'other'})});
  await assert.rejects(verifier()(token), (error) => {
    assert.ok(!error.message.includes(token));
    assert.ok(!error.message.includes(token.split('.')[1]));
    return true;
  });
});

test('a verifier needs a project ID', () => {
  assert.throws(() => auth.createTokenVerifier({projectId: ''}), /FIREBASE_PROJECT_ID/);
});
