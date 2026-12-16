/**
 * Meekz explanation Worker (Cloudflare Workers).
 *
 * POST / with header "Authorization: Bearer <Firebase ID token>" and body
 * {"classificationId": "...", "language": "en" | "ms" | "zh"}.
 *
 *   1. Verifies the Firebase ID token itself (auth.js).
 *   2. Reads riskClassifications/{id} from Firestore with the caller's token,
 *      so the owner-only security rules decide access (firestore.js).
 *   3. Asks the AI (via OpenRouter) to write ONLY the plain-language
 *      explanation, from anonymised facts (indicator levels + observations).
 *      No names, IDs, school details or raw game answers are sent.
 *   4. Checks the AI text (format, language, safety filter).
 *   5. On any AI problem, uses the pre-written template instead.
 *   6. Returns the explanation, the template referral guidance and the
 *      template disclaimer. It writes NOTHING to Firestore: the app saves the
 *      summary as the owner.
 *
 * The AI only explains the rule-based result. It never classifies,
 * diagnoses or labels a child. Referral guidance and the disclaimer always
 * come from the templates.
 *
 * Secret: OPENROUTER_API_KEY (wrangler secret put). Variables:
 * OPENROUTER_MODEL and FIREBASE_PROJECT_ID (wrangler.toml).
 */

import {AuthError, createTokenVerifier} from './auth.js';
import {getClassification} from './firestore.js';
import {
  AI_TIMEOUT_MS,
  ExplainError,
  buildMessages,
  buildTemplateResult,
  callOpenRouter,
  parseClassification,
  parseInput,
  shouldUseAi,
  validateAiText,
} from './explain.js';

// Request bodies are tiny ({classificationId, language}); refuse anything big.
const MAX_BODY_BYTES = 2048;

const STATUS_BY_CODE = {
  'invalid-argument': 400,
  unauthenticated: 401,
  'not-found': 404,
  'failed-precondition': 422,
  unavailable: 503,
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

/**
 * Builds the request handler. Dependencies are injected so it can be tested
 * offline:
 *   verifyToken(token) -> {uid}
 *   getClassification(classificationId, idToken) -> object | null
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

      const {classificationId, language} = parseInput(await readBody(request));

      const stored = await deps.getClassification(classificationId, idToken);
      // Same answer for "missing" and "someone else's" so IDs cannot be probed.
      if (!stored || stored.userId !== uid) {
        return errorResponse('not-found', 'Classification was not found.');
      }
      const facts = parseClassification(stored);

      const fallback = buildTemplateResult(language, facts.overall, facts.reliability);
      let explanationText = fallback.explanationText;
      let generatedBy = 'template';
      let fallbackReason = null;

      if (!shouldUseAi(facts)) {
        fallbackReason = 'ai_not_needed';
      } else {
        const startedAt = Date.now();
        try {
          const raw = await deps.callModel({
            messages: buildMessages(facts, language),
            timeoutMs: AI_TIMEOUT_MS,
          });
          const checked = validateAiText(raw, language);
          if (checked.ok) {
            explanationText = checked.text;
            generatedBy = 'ai';
          } else {
            fallbackReason = `rejected_${checked.reason}`;
          }
        } catch (error) {
          fallbackReason = error && error.name === 'AbortError' ? 'timeout' : 'request_failed';
          log('ai_request_failed', {reason: error && error.message});
        }
        log('ai_attempt_finished', {
          generatedBy,
          fallbackReason,
          latencyMs: Date.now() - startedAt,
        });
      }

      return json(200, {
        generatedBy,
        explanationText,
        recommendationText: fallback.recommendationText,
        disclaimer: fallback.disclaimer,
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
    async callModel({messages, timeoutMs}) {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), timeoutMs);
      try {
        return await callOpenRouter({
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
