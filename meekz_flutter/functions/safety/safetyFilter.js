'use strict';

/**
 * Meekz safety filter: forbidden diagnostic wording checker.
 *
 * Every piece of text that could reach a user (AI output AND template text)
 * must pass isSafe() before it is stored or displayed. If isSafe() returns
 * false, the caller must discard the text and use the template fallback.
 *
 * Design rules:
 *  - Fail closed: anything that is not a non-empty string is NOT safe.
 *  - Conservative substring matching (same approach as the Dart
 *    TemplateExplanationService), so "confirm" also blocks "confirmed".
 *  - The only exemption is the explicit safe phrase "not a diagnosis"
 *    (and its Bahasa Melayu / Mandarin equivalents), because the required
 *    disclaimer must be able to say it.
 *  - This file only checks forbidden wording. Length limits, language checks
 *    and input validation live in the Cloud Function, not here.
 */

// Hard Rule 4 in AGENTS.md (verbatim, lower-case).
const AGENTS_PHRASES = [
  'diagnosed',
  'confirmed disorder',
  'has dyslexia',
  'has dyscalculia',
  'has adhd',
  'adhd confirmed',
  'dyslexia detected',
  'dyscalculia detected',
  'disorder identified',
  'learning disability confirmed',
  'learning disability detected',
  'clinical diagnosis',
  'confirmed learning disability',
];

// Parity with TemplateExplanationService (Dart) so both sides block the same words.
const ENGLISH_TERMS = [
  'diagnosis',
  'diagnoses',
  'diagnosed',
  'diagnostic',
  'detect',
  'detected',
  'detection',
  'confirm',
  'confirmed',
  'disorder',
  'dyslexia',
  'dyscalculia',
  'adhd',
  'learning disability',
  'clinical result',
  'clinical diagnosis',
  'diagnosed with',
  'diagnosis confirmed',
  'has dyslexia',
  'has dyscalculia',
  'has adhd',
  'detected disorder',
  'learning disability confirmed',
];

// Bahasa Melayu (note: "diagnosis" is spelt the same in Malay).
const MALAY_TERMS = [
  'diagnosis',
  'disleksia',
  'diskalkulia',
  'adhd',
  'disahkan',
  'mengesahkan',
  'dikesan',
  'menghidap',
  'kecelaruan',
  'gangguan pembelajaran',
  'ketidakupayaan pembelajaran',
];

// Mandarin (simplified first, then common traditional forms).
const CHINESE_TERMS = [
  '诊断',
  '确诊',
  '检测出',
  '检出',
  '确认',
  '证实',
  '患有',
  '阅读障碍',
  '诵读困难',
  '读写障碍',
  '计算障碍',
  '数学障碍',
  '学习障碍',
  '多动症',
  '注意力缺陷',
  '診斷',
  '確診',
  '確認',
  '證實',
  '閱讀障礙',
  '學習障礙',
  '過動症',
];

// Latin-script terms are matched against normal text; CJK terms are matched
// against text with all whitespace removed (so "诊 断" cannot slip through).
const LATIN_TERMS = Object.freeze([
  ...new Set([...AGENTS_PHRASES, ...ENGLISH_TERMS, ...MALAY_TERMS]),
]);
const CJK_TERMS = Object.freeze([...new Set(CHINESE_TERMS)]);

// The only phrases allowed to contain an otherwise forbidden word.
const LATIN_EXEMPTIONS = Object.freeze(['not a diagnosis', 'bukan diagnosis']);
const CJK_EXEMPTIONS = Object.freeze([
  '不是诊断',
  '并非诊断',
  '不是診斷',
  '並非診斷',
]);

/**
 * Lower-cases, applies Unicode compatibility folding (so full-width "ＡＤＨＤ"
 * becomes "adhd"), removes invisible characters and collapses whitespace.
 * @param {string} text
 * @return {string}
 */
function normalise(text) {
  return text
    .normalize('NFKC')
    .toLowerCase()
    .replace(/[\u00ad\u200b-\u200f\u2060\ufeff]/g, '')
    .replace(/\s+/g, ' ')
    .trim();
}

function removePhrases(text, phrases) {
  let result = text;
  for (const phrase of phrases) {
    result = result.split(phrase).join(' ');
  }
  return result;
}

/**
 * Returns every forbidden term found in the text (for logging only).
 * Do NOT use an empty result as a safety decision; use isSafe() instead.
 * @param {string} text
 * @return {string[]}
 */
function findForbiddenPhrases(text) {
  if (typeof text !== 'string') {
    return [];
  }

  const spaced = normalise(text);
  const compact = spaced.replace(/\s+/g, '');

  const latinText = removePhrases(spaced, LATIN_EXEMPTIONS);
  const cjkText = removePhrases(compact, CJK_EXEMPTIONS);

  const hits = [];
  for (const term of LATIN_TERMS) {
    if (latinText.includes(term)) {
      hits.push(term);
    }
  }
  for (const term of CJK_TERMS) {
    if (cjkText.includes(term)) {
      hits.push(term);
    }
  }
  return hits;
}

/**
 * True only if the text is a non-empty string with no forbidden wording.
 * @param {*} text
 * @return {boolean}
 */
function isSafe(text) {
  if (typeof text !== 'string' || text.trim() === '') {
    return false;
  }
  return findForbiddenPhrases(text).length === 0;
}

module.exports = {
  isSafe,
  findForbiddenPhrases,
  normalise,
  FORBIDDEN_TERMS: Object.freeze([...LATIN_TERMS, ...CJK_TERMS]),
  EXEMPT_PHRASES: Object.freeze([...LATIN_EXEMPTIONS, ...CJK_EXEMPTIONS]),
};
