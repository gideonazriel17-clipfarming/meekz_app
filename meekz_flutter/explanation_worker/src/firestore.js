/**
 * Reads a riskClassifications document through the Firestore REST API using
 * the CALLER'S OWN Firebase ID token. Firestore therefore applies the normal
 * security rules (owner-only reads) exactly as if the app had read it.
 * No service-account key is used.
 *
 * Returns the document as plain values, or null when Firestore says it does
 * not exist (404) or the caller may not read it (403). With the owner-only
 * rule, a missing document also gives 403, so both cases look the same.
 */

import {ExplainError} from './explain.js';

// The whole request must finish well inside the app's 8 second wait, and the
// AI alone may take 6 seconds, so the Firestore read gets 1.5 seconds.
export const FIRESTORE_TIMEOUT_MS = 1500;

/** Turns one Firestore REST value ({stringValue: 'x'} etc.) into a plain value. */
export function decodeValue(value) {
  if (!value || typeof value !== 'object') {
    return undefined;
  }
  if ('stringValue' in value) return value.stringValue;
  if ('booleanValue' in value) return value.booleanValue;
  if ('integerValue' in value) return Number(value.integerValue);
  if ('doubleValue' in value) return Number(value.doubleValue);
  if ('nullValue' in value) return null;
  if ('timestampValue' in value) return value.timestampValue;
  if ('referenceValue' in value) return value.referenceValue;
  if ('bytesValue' in value) return value.bytesValue;
  if ('geoPointValue' in value) return value.geoPointValue;
  if ('arrayValue' in value) {
    return ((value.arrayValue && value.arrayValue.values) || []).map(decodeValue);
  }
  if ('mapValue' in value) {
    return decodeFields((value.mapValue && value.mapValue.fields) || {});
  }
  return undefined;
}

export function decodeFields(fields) {
  const result = {};
  for (const [name, value] of Object.entries(fields || {})) {
    result[name] = decodeValue(value);
  }
  return result;
}

export function classificationUrl(projectId, classificationId) {
  return (
    `https://firestore.googleapis.com/v1/projects/${encodeURIComponent(projectId)}` +
    `/databases/(default)/documents/riskClassifications/${encodeURIComponent(classificationId)}`
  );
}

/**
 * @returns {Promise<object|null>} the classification, or null if missing or not the caller's.
 */
export async function getClassification({
  projectId,
  classificationId,
  idToken,
  fetchImpl = fetch,
  timeoutMs = FIRESTORE_TIMEOUT_MS,
}) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  let response;
  try {
    response = await fetchImpl(classificationUrl(projectId, classificationId), {
      method: 'GET',
      headers: {Authorization: `Bearer ${idToken}`},
      signal: controller.signal,
    });
  } catch {
    throw new ExplainError('unavailable', 'The classification could not be read.');
  } finally {
    clearTimeout(timer);
  }

  if (response.status === 404 || response.status === 403) {
    return null;
  }
  if (response.status === 401) {
    throw new ExplainError('unauthenticated', 'Please sign in first.');
  }
  if (!response.ok) {
    throw new ExplainError('unavailable', 'The classification could not be read.');
  }
  let body;
  try {
    body = await response.json();
  } catch {
    throw new ExplainError('unavailable', 'The classification could not be read.');
  }
  return decodeFields(body && body.fields);
}
