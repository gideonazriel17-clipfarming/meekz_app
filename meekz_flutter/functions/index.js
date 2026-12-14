'use strict';

/**
 * Meekz Cloud Functions.
 *
 * generateExplanation (callable)
 *   1. Requires a signed-in user.
 *   2. Reads the rule-based classification from Firestore ON THE SERVER, and
 *      checks it belongs to the caller. The app only sends a classification ID
 *      and a language, never result data.
 *   3. Asks the AI (via OpenRouter) to write ONLY the plain-language
 *      explanation, using anonymised facts (indicator levels + observations).
 *      No names, IDs, school details or raw game answers are ever sent.
 *   4. Runs the AI text through the safety filter and format checks.
 *   5. If anything goes wrong (no key, timeout, bad output, unsafe wording),
 *      silently uses the pre-written template instead. The caller never sees
 *      an AI error.
 *   6. Saves the summary to resultSummaries (server-side) and returns it.
 *
 * The referral guidance text and the disclaimer ALWAYS come from the templates.
 * The AI never writes them.
 */

const {setGlobalOptions} = require('firebase-functions');
const {onCall, HttpsError} = require('firebase-functions/https');
const {defineSecret, defineString} = require('firebase-functions/params');
const logger = require('firebase-functions/logger');
const {initializeApp} = require('firebase-admin/app');
const {getFirestore, FieldValue} = require('firebase-admin/firestore');

const {isSafe} = require('./safety/safetyFilter');
const templates = {
  en: require('./templates/en'),
  ms: require('./templates/ms'),
  zh: require('./templates/zh'),
};

// Same region as the Firestore database (asia-southeast1, Singapore) so the
// function reads and writes it over a short hop. The Flutter client must call
// the same region (see AiExplanationClient.functionsRegion).
setGlobalOptions({maxInstances: 10, region: 'asia-southeast1'});
initializeApp();

// Secret: set with `firebase functions:secrets:set OPENROUTER_API_KEY`.
const OPENROUTER_API_KEY = defineSecret('OPENROUTER_API_KEY');
// Plain setting with no default on purpose, so the model is a conscious choice.
const OPENROUTER_MODEL = defineString('OPENROUTER_MODEL');

const OPENROUTER_URL = 'https://openrouter.ai/api/v1/chat/completions';

// The Flutter app waits 8 seconds. Firestore read + AI call + Firestore write
// must fit inside that, so the AI gets 6 seconds at most.
const AI_TIMEOUT_MS = 6000;

const LANGUAGES = ['en', 'ms', 'zh'];
const INDICATORS = ['low', 'moderate', 'high', 'inconclusive'];
const RELIABILITY_FLAGS = ['valid', 'caution', 'invalid'];
const ID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;

// Reason codes from RiskClassificationService -> plain facts for the AI.
// CHAPTER_3_POINT_BASED_SCORING is technical and deliberately left out.
const OBSERVATIONS = {
  ACCURACY_MODERATE: 'Answer accuracy in at least one activity was moderate.',
  ACCURACY_LOW: 'Answer accuracy in at least one activity was low.',
  ACCURACY_VERY_LOW: 'Answer accuracy in at least one activity was very low.',
  CONSISTENCY_LOW: 'Some repeated questions were answered differently.',
  MISSED_PROMPTS_MODERATE: 'A few prompts were missed.',
  MISSED_PROMPTS_HIGH: 'Several prompts were missed.',
  TASK_INCOMPLETE: 'At least one activity was not completed.',
  RANDOM_RESPONSE_PATTERN:
    'Some answers looked rushed or random, which can reduce reliability.',
  LONG_INACTIVITY: 'There were long pauses during the activities.',
  DOMAIN_NOT_ASSESSED: 'At least one area was not assessed.',
  DOMAIN_INSUFFICIENT_DATA: 'At least one area had too little data.',
  PARTIAL_SCREENING_RESULT: 'The screening was only partly completed.',
};

const LANGUAGE_NAMES = {
  en: 'English',
  ms: 'Bahasa Melayu',
  zh: 'Simplified Chinese (简体中文)',
};

const LEVEL_WORDS = {
  en: {low: 'low', moderate: 'moderate', high: 'high', inconclusive: 'inconclusive'},
  ms: {low: 'rendah', moderate: 'sederhana', high: 'tinggi', inconclusive: 'belum muktamad'},
  zh: {low: '较低', moderate: '中等', high: '较高', inconclusive: '尚不明确'},
};

// ---------------------------------------------------------------------------
// Pure helpers (all unit-tested)
// ---------------------------------------------------------------------------

/**
 * Mirrors TemplateExplanationService in the Dart app:
 * invalid reliability or inconclusive result -> "inconclusive" text,
 * caution reliability -> "caution" text, otherwise the indicator level.
 */
function pickTemplateKey(overallIndicator, reliabilityFlag) {
  if (reliabilityFlag === 'invalid' || overallIndicator === 'inconclusive') {
    return 'inconclusive';
  }
  if (reliabilityFlag === 'caution') {
    return 'caution';
  }
  return overallIndicator;
}

function buildTemplateResult(language, overallIndicator, reliabilityFlag) {
  const template = templates[language];
  const key = pickTemplateKey(overallIndicator, reliabilityFlag);
  return {
    explanationText: template.explanation[key],
    recommendationText: template.recommendation[key],
    disclaimer: template.disclaimer,
  };
}

function parseInput(data) {
  if (!data || typeof data !== 'object') {
    throw new HttpsError('invalid-argument', 'Request data is required.');
  }
  const language = data.language === undefined ? 'en' : data.language;
  if (typeof data.classificationId !== 'string' || !ID_PATTERN.test(data.classificationId)) {
    throw new HttpsError('invalid-argument', 'A valid classificationId is required.');
  }
  if (!LANGUAGES.includes(language)) {
    throw new HttpsError('invalid-argument', 'Language must be en, ms or zh.');
  }
  return {classificationId: data.classificationId, language};
}

/** Validates the stored classification and keeps only the fields we need. */
function parseClassification(doc) {
  const fields = ['literacyIndicator', 'numeracyIndicator', 'attentionIndicator', 'overallIndicator'];
  for (const field of fields) {
    if (!INDICATORS.includes(doc[field])) {
      throw new HttpsError('failed-precondition', 'Stored classification is invalid.');
    }
  }
  if (!RELIABILITY_FLAGS.includes(doc.reliabilityFlag)) {
    throw new HttpsError('failed-precondition', 'Stored classification is invalid.');
  }
  if (typeof doc.sessionId !== 'string' || typeof doc.childId !== 'string') {
    throw new HttpsError('failed-precondition', 'Stored classification is invalid.');
  }
  const reasonCodes = Array.isArray(doc.reasonCodes) ? doc.reasonCodes : [];
  return {
    sessionId: doc.sessionId,
    childId: doc.childId,
    overall: doc.overallIndicator,
    reliability: doc.reliabilityFlag,
    domains: {
      literacy: doc.literacyIndicator,
      numeracy: doc.numeracyIndicator,
      attention: doc.attentionIndicator,
    },
    observations: reasonCodes
      .filter((code) => typeof code === 'string' && OBSERVATIONS[code])
      .map((code) => OBSERVATIONS[code]),
  };
}

/** AI is only used for meaningful results; unusable results use templates. */
function shouldUseAi(facts) {
  return facts.reliability !== 'invalid' && facts.overall !== 'inconclusive';
}

/**
 * Builds the prompt. Only indicator levels and plain observations go in:
 * no IDs, names or raw answers.
 */
function buildMessages(facts, language) {
  const languageName = LANGUAGE_NAMES[language];
  const words = LEVEL_WORDS[language];
  const system = [
    'You write one short explanation of a PRELIMINARY learning screening result for a parent or teacher of a child aged about 6 to 8.',
    `Write only in ${languageName}.`,
    'Length: 2 to 4 sentences, at most 90 words. Plain text only: no lists, headings, markdown, emojis or line breaks.',
    'Tone: calm, warm, simple and not alarming.',
    'Use only the facts you are given. Do not add facts, numbers, causes or predictions.',
    `Describe results only as indicators at these levels: low = "${words.low}", moderate = "${words.moderate}", high = "${words.high}", inconclusive = "${words.inconclusive}".`,
    'Never diagnose and never name any condition, disorder or learning disability.',
    'Never use the words diagnosis, diagnosed, disorder, dyslexia, dyscalculia, ADHD, detect, detected, confirm, confirmed or disability (or their equivalents in other languages).',
    'Do not compare the child with other children and do not say what the child "has".',
    'Do not give medical advice or next steps, and do not write a disclaimer (one is added separately).',
    'If reliability is "caution", or the observations mention random answers, missed prompts or long pauses, say gently that the result should be read with care and the activities can be repeated when the child is ready.',
    'Output only the explanation text.',
  ].join('\n');

  const payload = {
    overall: facts.overall,
    reliability: facts.reliability,
    areas: facts.domains,
    observations: facts.observations,
  };
  return [
    {role: 'system', content: system},
    {role: 'user', content: `Result facts (JSON):\n${JSON.stringify(payload)}`},
  ];
}

const CJK = /[\u3400-\u9fff]/g;

/**
 * Checks AI output. Returns {ok: true, text} or {ok: false, reason}.
 * Anything that is not clearly a clean, short, safe plain-text explanation
 * in the right language is rejected.
 */
function validateAiText(raw, language) {
  if (typeof raw !== 'string') {
    return {ok: false, reason: 'empty'};
  }
  const text = raw
    .replace(/\s+/g, ' ')
    .trim()
    .replace(/^["“”']+|["“”']+$/g, '')
    .trim();
  if (text === '') {
    return {ok: false, reason: 'empty'};
  }

  if (language === 'zh') {
    if (text.length < 15 || text.length > 260) {
      return {ok: false, reason: 'length'};
    }
  } else {
    const wordCount = text.split(' ').length;
    if (wordCount < 8 || wordCount > 130) {
      return {ok: false, reason: 'length'};
    }
  }

  if (/[*#`\[\]<>{}]|https?:|www\./i.test(text)) {
    return {ok: false, reason: 'format'};
  }

  // A complete explanation ends with a full stop, question or exclamation mark.
  // This catches answers the model cut off in the middle of a sentence.
  if (!/[.!?。！？]$/.test(text)) {
    return {ok: false, reason: 'incomplete'};
  }

  const cjkCount = (text.match(CJK) || []).length;
  const visibleCount = text.replace(/\s/g, '').length;
  const cjkRatio = visibleCount === 0 ? 0 : cjkCount / visibleCount;
  if (language === 'zh' ? cjkRatio < 0.5 : cjkCount > 0) {
    return {ok: false, reason: 'language'};
  }

  if (!isSafe(text)) {
    return {ok: false, reason: 'unsafe'};
  }
  return {ok: true, text};
}

/** Calls OpenRouter. Throws on any HTTP or response problem. */
async function callOpenRouter({apiKey, model, messages, signal, fetchImpl = fetch}) {
  if (!apiKey) {
    throw new Error('OPENROUTER_API_KEY is not set');
  }
  if (!model) {
    throw new Error('OPENROUTER_MODEL is not set');
  }
  const response = await fetchImpl(OPENROUTER_URL, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${apiKey}`,
      'Content-Type': 'application/json',
      'X-Title': 'Meekz',
    },
    body: JSON.stringify({
      model,
      messages,
      temperature: 0.3,
      max_tokens: 600,
      // Only use providers that do not store or train on prompts.
      provider: {data_collection: 'deny'},
    }),
    signal,
  });
  if (!response.ok) {
    throw new Error(`OpenRouter HTTP ${response.status}`);
  }
  const json = await response.json();
  const choice = json && json.choices && json.choices[0];
  if (choice && choice.finish_reason === 'length') {
    throw new Error('OpenRouter output was cut off');
  }
  const content = choice && choice.message ? choice.message.content : undefined;
  if (typeof content !== 'string') {
    throw new Error('OpenRouter returned no text');
  }
  return content;
}

// ---------------------------------------------------------------------------
// The callable handler (dependencies injected so it can be tested offline)
// ---------------------------------------------------------------------------

function createHandler(deps) {
  return async (request) => {
    const uid = request.auth && request.auth.uid;
    if (!uid) {
      throw new HttpsError('unauthenticated', 'Please sign in first.');
    }

    const {classificationId, language} = parseInput(request.data);

    const stored = await deps.getClassification(classificationId);
    // Same answer for "missing" and "someone else's" so IDs cannot be probed.
    if (!stored || stored.userId !== uid) {
      throw new HttpsError('not-found', 'Classification was not found.');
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
        logger.warn('AI request failed', {reason: error && error.message});
      }
      logger.info('AI attempt finished', {
        generatedBy,
        fallbackReason,
        latencyMs: Date.now() - startedAt,
      });
    }

    const summary = {
      userId: uid,
      sessionId: facts.sessionId,
      childId: facts.childId,
      explanationText,
      recommendationText: fallback.recommendationText,
      generatedBy,
      disclaimer: fallback.disclaimer,
    };
    const summaryId = await deps.saveSummary(summary);

    return {
      summaryId,
      generatedBy,
      explanationText,
      recommendationText: fallback.recommendationText,
      disclaimer: fallback.disclaimer,
    };
  };
}

// ---------------------------------------------------------------------------
// Real dependencies (Firestore + OpenRouter)
// ---------------------------------------------------------------------------

const realDeps = {
  async getClassification(classificationId) {
    const snapshot = await getFirestore()
      .collection('riskClassifications')
      .doc(classificationId)
      .get();
    return snapshot.exists ? snapshot.data() : null;
  },

  async callModel({messages, timeoutMs}) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    try {
      return await callOpenRouter({
        apiKey: OPENROUTER_API_KEY.value(),
        model: OPENROUTER_MODEL.value(),
        messages,
        signal: controller.signal,
      });
    } finally {
      clearTimeout(timer);
    }
  },

  async saveSummary(summary) {
    const ref = getFirestore().collection('resultSummaries').doc();
    await ref.set({
      summaryId: ref.id,
      ...summary,
      createdAt: FieldValue.serverTimestamp(),
    });
    return ref.id;
  },
};

exports.generateExplanation = onCall(
  {secrets: [OPENROUTER_API_KEY], timeoutSeconds: 30},
  createHandler(realDeps)
);

// Plain functions exposed for unit tests only (they are not deployed).
exports._testing = {
  AI_TIMEOUT_MS,
  pickTemplateKey,
  buildTemplateResult,
  parseInput,
  parseClassification,
  shouldUseAi,
  buildMessages,
  validateAiText,
  callOpenRouter,
  createHandler,
};
