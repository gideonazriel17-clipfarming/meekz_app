/**
 * Verifies a Firebase Authentication ID token using only Web Crypto
 * (no Firebase Admin SDK and no service-account key).
 *
 * Checks, in this order:
 *   1. Format: three base64url parts, alg RS256, a key ID (kid).
 *   2. Claims: issuer https://securetoken.google.com/<project>,
 *      audience <project>, not expired, issued and signed in in the past,
 *      non-empty user ID (sub).
 *   3. Signature: RSA SHA-256 against Google's published public key for
 *      that kid.
 *
 * Google's keys are fetched from its JWK endpoint (the same keys as the
 * documented X.509 list, in a format Web Crypto imports directly) and cached
 * for as long as Google's Cache-Control header allows.
 *
 * Error messages never contain the token.
 */

export const GOOGLE_JWKS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';

// Tolerance for small clock differences between Google and Cloudflare, used
// only for "issued at" and "signed in at" (never to extend expiry).
const CLOCK_SKEW_SECONDS = 60;
// Used when Google's response has no usable max-age.
const DEFAULT_KEY_CACHE_SECONDS = 3600;

export class AuthError extends Error {
  constructor(reason) {
    super(`Invalid ID token (${reason}).`);
    this.name = 'AuthError';
    this.code = 'unauthenticated';
    this.reason = reason;
  }
}

function base64UrlToBytes(part) {
  if (typeof part !== 'string' || !/^[A-Za-z0-9_-]+$/.test(part)) {
    throw new AuthError('malformed');
  }
  const base64 = part.replace(/-/g, '+').replace(/_/g, '/');
  const padded = base64 + '='.repeat((4 - (base64.length % 4)) % 4);
  let binary;
  try {
    binary = atob(padded);
  } catch {
    throw new AuthError('malformed');
  }
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

function decodeJsonPart(part) {
  try {
    const value = JSON.parse(new TextDecoder().decode(base64UrlToBytes(part)));
    if (!value || typeof value !== 'object' || Array.isArray(value)) {
      throw new AuthError('malformed');
    }
    return value;
  } catch {
    throw new AuthError('malformed');
  }
}

function maxAgeSeconds(cacheControl) {
  const match = /max-age=(\d+)/i.exec(cacheControl || '');
  return match ? Number(match[1]) : DEFAULT_KEY_CACHE_SECONDS;
}

/**
 * Creates a verifier for one Firebase project. Keep one per Worker isolate so
 * Google's keys are cached between requests.
 *
 * @param {object} options
 * @param {string} options.projectId Firebase project ID, e.g. 'fyp1-80266'.
 * @param {Function} [options.fetchImpl] Injected in tests.
 * @param {Function} [options.now] Returns milliseconds; injected in tests.
 * @returns {(token: string) => Promise<{uid: string}>}
 */
export function createTokenVerifier({
  projectId,
  // Looked up at call time, not captured once, so the current fetch is always used.
  fetchImpl = (url, init) => fetch(url, init),
  now = () => Date.now(),
}) {
  if (typeof projectId !== 'string' || projectId === '') {
    throw new Error('FIREBASE_PROJECT_ID is not set');
  }
  const issuer = `https://securetoken.google.com/${projectId}`;
  let cache = {keys: new Map(), expiresAt: 0};

  async function loadKeys() {
    let response;
    try {
      response = await fetchImpl(GOOGLE_JWKS_URL);
    } catch {
      throw new AuthError('keys_unavailable');
    }
    if (!response.ok) {
      throw new AuthError('keys_unavailable');
    }
    const body = await response.json();
    const keys = new Map();
    for (const jwk of (body && body.keys) || []) {
      if (jwk && jwk.kty === 'RSA' && typeof jwk.kid === 'string') {
        const key = await crypto.subtle.importKey(
          'jwk',
          {kty: 'RSA', n: jwk.n, e: jwk.e, alg: 'RS256', ext: true},
          {name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256'},
          false,
          ['verify']
        );
        keys.set(jwk.kid, key);
      }
    }
    const cacheControl = response.headers && response.headers.get
      ? response.headers.get('cache-control')
      : null;
    cache = {keys, expiresAt: now() + maxAgeSeconds(cacheControl) * 1000};
  }

  async function keyFor(kid) {
    if (now() >= cache.expiresAt) {
      await loadKeys();
    } else if (!cache.keys.has(kid)) {
      // Google may have rotated its keys since we cached them: refresh once.
      await loadKeys();
    }
    const key = cache.keys.get(kid);
    if (!key) {
      throw new AuthError('unknown_key');
    }
    return key;
  }

  return async function verify(token) {
    if (typeof token !== 'string' || token === '') {
      throw new AuthError('missing');
    }
    const parts = token.split('.');
    if (parts.length !== 3) {
      throw new AuthError('malformed');
    }
    const header = decodeJsonPart(parts[0]);
    const payload = decodeJsonPart(parts[1]);

    if (header.alg !== 'RS256') {
      throw new AuthError('wrong_algorithm');
    }
    if (typeof header.kid !== 'string' || header.kid === '') {
      throw new AuthError('no_key_id');
    }

    const nowSeconds = Math.floor(now() / 1000);
    if (payload.iss !== issuer) {
      throw new AuthError('wrong_issuer');
    }
    if (payload.aud !== projectId) {
      throw new AuthError('wrong_audience');
    }
    if (typeof payload.exp !== 'number' || payload.exp <= nowSeconds) {
      throw new AuthError('expired');
    }
    if (typeof payload.iat !== 'number' || payload.iat > nowSeconds + CLOCK_SKEW_SECONDS) {
      throw new AuthError('issued_in_future');
    }
    if (
      typeof payload.auth_time !== 'number' ||
      payload.auth_time > nowSeconds + CLOCK_SKEW_SECONDS
    ) {
      throw new AuthError('bad_auth_time');
    }
    if (typeof payload.sub !== 'string' || payload.sub === '' || payload.sub.length > 128) {
      throw new AuthError('no_user');
    }

    const key = await keyFor(header.kid);
    const signature = base64UrlToBytes(parts[2]);
    const signedData = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
    const valid = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, signature, signedData);
    if (!valid) {
      throw new AuthError('bad_signature');
    }
    return {uid: payload.sub};
  };
}
