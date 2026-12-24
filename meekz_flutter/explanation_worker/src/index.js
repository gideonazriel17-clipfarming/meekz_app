/**
 * Meekz explanation Worker (Cloudflare Workers).
 *
 * POST / with header "Authorization: Bearer <Firebase ID token>" and body
 * {"classificationId": "...", "sessionId": "...", "language": "en" | "ms" | "zh"}.
 * sessionId is optional (older app versions do not send it).
 *
 *   1. Verifies the Firebase ID token itself (auth.js).
 *   2. Reads riskClassifications/{id} and the session's gameResults from
 *      Firestore with the caller's token, so the owner-only security rules
 *      decide access (firestore.js). Both reads run at the same time.
 *   3. Works out per-domain answer data: counts and simple measures only, no
 *      names, IDs, ages, dates or answer contents (domainData.js).
 *   4. Asks the AI (via OpenRouter) to explain each domain's rule-based
 *      indicator from that data, as JSON with three sections
 *      (domainExplain.js).
 *   5. Runs the 8 approved checks. If any fails, or the AI times out or
 *      errors, it answers 503 "explanation-unavailable": the app then shows
 *      "Explanation unavailable" and "Try again". There is NO template
 *      explanation (22 Dec 2026).
 *   6. On success returns the three sections, a joined text for older app
 *      versions, and the template referral guidance and disclaimer. It writes
 *      NOTHING to Firestore: the app saves the summary as the owner.
 *
 * The AI only explains the rule-based result. It never classifies,
 * diagnoses or labels a child, and it never changes an indicator.
 *
 * Secret: OPENROUTER_API_KEY (wrangler secret put). Variables:
 * OPENROUTER_MODEL and FIREBASE_PROJECT_ID (wrangler.toml).
 */

import {AuthError, createTokenVerifier} from './auth.js';
import {getClassification, getSessionGameResults} from './firestore.js';
import {
  AI_TIMEOUT_MS,
  ExplainError,
  buildTemplateResult,
  parseClassification,
  parseInput,
} from './explain.js';
import {buildDomainData} from './domainData.js';
import {
  buildDomainMessages,
  callDomainModel,
  joinSections,
  validateDomainExplanation,
} from './domainExplain.js';

// Request bodies are tiny ({classificationId, sessionId, language}); refuse anything big.
const MAX_BODY_BYTES = 2048;
const ID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;

const STATUS_BY_CODE = {
  'invalid-argument': 400,
  unauthenticated: 401,
  'not-found': 404,
  'failed-precondition': 422,
  unavailable: 503,
  'explanation-unavailable': 503,
};

function json(status, body, extraHeaders = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store',
      ...extraHeaders,
    },
  });
}

function errorResponse(code, message) {
  return json(STATUS_BY_CODE[code] || 500, {error: {code, message}});
}

function bearerToken(request) {
  const header = request.headers.get('Authorization') || '';
  const match = /^Bearer\s+(\S+)$/i.exec(header);
  return match ? match[1] : '';
}

async function readBody(request) {
  const text = await request.text();
  if (text.length > MAX_BODY_BYTES) {
    throw new ExplainError('invalid-argument', 'Request is too large.');
  }
  try {
    return JSON.parse(text);
  } catch {
    throw new ExplainError('invalid-argument', 'Request body must be JSON.');
  }
}

/** Optional sessionId: absent is fine, anything else must be a valid ID. */
function parseSessionId(body) {
  if (body.sessionId === undefined) {
    return null;
  }
  if (typeof body.sessionId !== 'string' || !ID_PATTERN.test(body.sessionId)) {
    throw new ExplainError('invalid-argument', 'A valid sessionId is required.');
  }
  return body.sessionId;
}

/** Why an AI call failed, as a short log label (never the text itself). */
function failureLabel(error) {
  if (error && error.name === 'AbortError') return 'timeout';
  if (error && /cut off/.test(error.message || '')) return 'cut_off';
  return 'request_failed';
}

/**
 * Builds the request handler. Dependencies are injected so it can be tested
 * offline:
 *   verifyToken(token) -> {uid}
 *   getClassification(classificationId, idToken) -> object | null
 *   getGameResults({sessionId, userId}, idToken) -> object[]
 *   callModel({messages, timeoutMs}) -> string
 *   log(event, fields)
 */
export function createHandler(deps) {
  const log = deps.log || (() => {});

  return async (request) => {
    if (request.method !== 'POST') {
      return json(405, {error: {code: 'method-not-allowed', message: 'Use POST.'}}, {Allow: 'POST'});
    }

    try {
      const idToken = bearerToken(request);
      let uid;
      try {
        ({uid} = await deps.verifyToken(idToken));
      } catch (error) {
        log('auth_rejected', {reason: error instanceof AuthError ? error.reason : 'error'});
        return errorResponse('unauthenticated', 'Please sign in first.');
      }

      const body = await readBody(request);
      const {classificationId, language} = parseInput(body);
      const sessionHint = parseSessionId(body);

      // Read both at once when the app sent the session; check they match below.
      const resultsRead = sessionHint
        ? deps.getGameResults({sessionId: sessionHint, userId: uid}, idToken)
        : null;
      // If the classification read fails first, do not leave the other one unhandled.
      if (resultsRead) resultsRead.catch(() => {});
      const stored = await deps.getClassification(classificationId, idToken);
      // Same answer for "missing" and "someone else's" so IDs cannot be probed.
      if (!stored || stored.userId !== uid) {
        return errorResponse('not-found', 'Classification was not found.');
      }
      const facts = parseClassification(stored);
      if (sessionHint && sessionHint !== facts.sessionId) {
        return errorResponse('not-found', 'Classification was not found.');
      }
      const results = await (resultsRead ||
        deps.getGameResults({sessionId: facts.sessionId, userId: uid}, idToken));
      const data = buildDomainData(facts, results);

      const startedAt = Date.now();
      let checked;
      try {
        const raw = await deps.callModel({
          messages: buildDomainMessages(data, language),
          timeoutMs: AI_TIMEOUT_MS,
        });
        checked = validateDomainExplanation(raw, data, language);
      } catch (error) {
        checked = {ok: false, reason: failureLabel(error)};
      }
      log('ai_attempt_finished', {
        ok: checked.ok,
        failedCheck: checked.ok ? undefined : checked.reason,
        failedDomain: checked.ok ? undefined : checked.domain,
        latencyMs: Date.now() - startedAt,
      });

      if (!checked.ok) {
        return errorResponse('explanation-unavailable', 'Explanation unavailable.');
      }
      // Referral guidance and disclaimer stay fixed template text.
      const fixed = buildTemplateResult(language, facts.overall, facts.reliability);
      return json(200, {
        generatedBy: 'ai',
        sections: checked.sections,
        explanationText: joinSections(checked.sections),
        recommendationText: fixed.recommendationText,
        disclaimer: fixed.disclaimer,
      });
    } catch (error) {
      if (error instanceof ExplainError) {
        return errorResponse(error.code, error.message);
      }
      log('unexpected_error', {name: error && error.name});
      return errorResponse('internal', 'Something went wrong.');
    }
  };
}

// ---------------------------------------------------------------------------
// Real dependencies (Google keys, Firestore REST, OpenRouter)
// ---------------------------------------------------------------------------

// One token verifier per Worker isolate, so Google's keys stay cached
// between requests.
let verifier = null;
let verifierProject = null;

function realDeps(env) {
  if (!verifier || verifierProject !== env.FIREBASE_PROJECT_ID) {
    verifier = createTokenVerifier({projectId: env.FIREBASE_PROJECT_ID});
    verifierProject = env.FIREBASE_PROJECT_ID;
  }
  return {
    verifyToken: verifier,
    getClassification: (classificationId, idToken) =>
      getClassification({projectId: env.FIREBASE_PROJECT_ID, classificationId, idToken}),
    getGameResults: ({sessionId, userId}, idToken) =>
      getSessionGameResults({projectId: env.FIREBASE_PROJECT_ID, sessionId, userId, idToken}),
    async callModel({messages, timeoutMs}) {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), timeoutMs);
      try {
        // Per-domain call: max_tokens 1200 and low reasoning (step 2).
        return await callDomainModel({
          apiKey: env.OPENROUTER_API_KEY,
          model: env.OPENROUTER_MODEL,
          messages,
          signal: controller.signal,
        });
      } finally {
        clearTimeout(timer);
      }
    },
    log(event, fields) {
      // Never log tokens, IDs, explanation text or the API key.
      console.log(JSON.stringify({event, ...fields}));
    },
  };
}

export default {
  async fetch(request, env) {
    return createHandler(realDeps(env))(request);
  },
};
