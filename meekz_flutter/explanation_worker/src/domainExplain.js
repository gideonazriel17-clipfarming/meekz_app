/**
 * Per-domain AI explanation (22 Dec 2026): the prompt, reading the model's
 * JSON, and the validation checks approved by the user (8 on 22 Dec 2026,
 * plus check 9 added the same day after the first model comparison).
 *
 * The AI receives the rule-based indicators plus counts of how the child
 * answered (domainData.js) and writes one short section per domain. It never
 * decides or changes an indicator or the reliability flag. If ANY check
 * fails, nothing is shown from the AI: the app shows "Explanation
 * unavailable" and "Try again". There is no template explanation.
 *
 * Checks (all must pass):
 *   1. valid JSON with exactly the keys literacy, numeracy, attention, each a
 *      non-empty section (at least 8 words; Chinese at least 15 characters)
 *   2. total under 120 words (Chinese: under 240 characters)
 *   3. finish_reason is not "length" (callOpenRouter throws; see index.js)
 *   4. plain text: no markdown, links or line breaks; each section ends with
 *      sentence punctuation
 *   5. the requested language (Malay and English told apart by common words)
 *   6. the safety filter (functions/safety/safetyFilter.js) on every section
 *   7. anti-invention: every number in a section is in that domain's data
 *   8. consistent with the domain's indicator: names its own level word, no
 *      other level word, and no reassurance for moderate or high
 *   9. names the indicator, never judges the child's performance ("performed
 *      poorly", 表现较低, "prestasi lemah"), and never shortens the domain
 *      name ("the attention indicator", 读写指标, "petunjuk literasi")
 */

import safetyFilter from '../../functions/safety/safetyFilter.js';
import {numbersIn} from './domainData.js';
import {callOpenRouter} from './explain.js';

const {isSafe} = safetyFilter;

export const DOMAINS = ['literacy', 'numeracy', 'attention'];

const LANGUAGE_NAMES = {
  en: 'English',
  ms: 'Bahasa Melayu',
  zh: 'Simplified Chinese (简体中文)',
};

export const LEVEL_WORDS = {
  en: {low: 'low', moderate: 'moderate', high: 'high', inconclusive: 'inconclusive'},
  ms: {low: 'rendah', moderate: 'sederhana', high: 'tinggi', inconclusive: 'belum muktamad'},
  zh: {low: '较低', moderate: '中等', high: '较高', inconclusive: '尚不明确'},
};

// Full domain names, matching the report headings in ReportText (Malay and
// Chinese are DRAFT; the Chinese attention name awaits the Chinese-language
// teacher's review).
export const DOMAIN_NAMES = {
  en: {literacy: 'literacy-related', numeracy: 'numeracy-related', attention: 'attention-related task behaviour'},
  ms: {literacy: 'berkaitan literasi', numeracy: 'berkaitan numerasi', attention: 'tingkah laku tugasan berkaitan perhatian'},
  zh: {literacy: '读写相关', numeracy: '数学相关', attention: '注意力相关的任务行为'},
};

/** The exact opening the model must use, e.g. "The literacy-related indicator is low." */
export function indicatorSentence(language, domain, indicator) {
  const name = DOMAIN_NAMES[language][domain];
  const level = LEVEL_WORDS[language][indicator];
  if (language === 'zh') return `${name}指标为${level}。`;
  if (language === 'ms') return `Petunjuk ${name} adalah ${level}.`;
  return `The ${name} indicator is ${level}.`;
}

const JUDGEMENT_EXAMPLES = {
  en: '"performed poorly", "did badly", "weak performance"',
  ms: '"prestasi lemah", "prestasi rendah", "berprestasi rendah"',
  zh: '"表现较低", "表现较差", "能力较弱"',
};
const SHORT_NAME_EXAMPLES = {
  en: '"the attention indicator", "the literacy indicator"',
  ms: '"petunjuk perhatian", "petunjuk literasi"',
  zh: '"注意力指标", "读写指标"',
};

// ---------------------------------------------------------------------------
// Request settings for the domain call (approved 22 Dec 2026, step 2)
// ---------------------------------------------------------------------------

// The second model comparison showed hidden thinking (reasoning tokens)
// using up the whole 600-token limit, so answers were cut off. For this call
// only: room for three sections, and little thinking. The old
// single-paragraph call keeps 600 and no reasoning setting. The cut-off guard
// (finish_reason "length" = failure) and the 6 s timeout are unchanged.
export const DOMAIN_MAX_TOKENS = 1200;
export const DOMAIN_REASONING = Object.freeze({effort: 'low'});

/**
 * Calls OpenRouter for the per-domain explanation. callOpenRouter (explain.js)
 * is NOT changed: it must stay identical to the original (workerParity test).
 * This only rewrites max_tokens and adds reasoning in the request it sends,
 * so the response checks, including the cut-off guard, are the same code.
 * [reasoning] can be changed by the comparison tool only (development).
 */
export function callDomainModel({fetchImpl, reasoning = DOMAIN_REASONING, ...options}) {
  const send = fetchImpl || ((...args) => fetch(...args));
  const withDomainSettings = (url, init) => {
    const body = JSON.parse(init.body);
    body.max_tokens = DOMAIN_MAX_TOKENS;
    body.reasoning = {...reasoning};
    return send(url, {...init, body: JSON.stringify(body)});
  };
  return callOpenRouter({...options, fetchImpl: withDomainSettings});
}

export const MAX_WORDS = 120; // total must be UNDER this (en, ms)
export const MAX_ZH_CHARS = 240; // total must be UNDER this (zh)
const MIN_WORDS = 8;
const MIN_ZH_CHARS = 15;

// ---------------------------------------------------------------------------
// Prompt
// ---------------------------------------------------------------------------

export function buildDomainMessages(data, language) {
  const w = LEVEL_WORDS[language];
  const system = [
    'You explain a PRELIMINARY screening result to a parent or teacher of a child aged 6 to 8. The result was already decided by fixed rules; you only describe how the child did each activity.',
    `Write only in ${LANGUAGE_NAMES[language]}.`,
    'Return only a JSON object with exactly three keys: "literacy", "numeracy", "attention". Each value is one plain-text paragraph of 2 or 3 sentences, about 25 to 30 words including the opening sentence (Chinese: about 55 to 60 characters). Aim for under 90 words for all three together (Chinese: under 180 characters).',
    `HARD LIMIT: all three paragraphs together must be under ${MAX_WORDS} words (Chinese: under ${MAX_ZH_CHARS} characters). At or over this limit, the answer is thrown away and the parent sees no explanation, so stay well under it.`,
    'In each paragraph:',
    `- State the indicator for that area using exactly this word: low = "${w.low}", moderate = "${w.moderate}", high = "${w.high}", inconclusive = "${w.inconclusive}". Do not use the other level words anywhere in that paragraph.`,
    `- Begin each paragraph with exactly this sentence: literacy: "${indicatorSentence(language, 'literacy', data.literacy.indicator)}" numeracy: "${indicatorSentence(language, 'numeracy', data.numeracy.indicator)}" attention: "${indicatorSentence(language, 'attention', data.attention.indicator)}"`,
    `- Always call the areas by their full names: "${DOMAIN_NAMES[language].literacy}", "${DOMAIN_NAMES[language].numeracy}", "${DOMAIN_NAMES[language].attention}"; never shorten them (never ${SHORT_NAME_EXAMPLES[language]}).`,
    `- State each level only as "the [full area name] indicator is [level word]", never as a judgement of the child or of how well they performed (never ${JUDGEMENT_EXAMPLES[language]}).${language === 'zh' ? ' Use the form "…相关指标为较低", never "表现较低" or similar.' : ''}`,
    '- Describe how the child did the activity, using only numbers from that area\'s data, written as digits exactly as given. Do not calculate new numbers, percentages or comparisons with other children.',
    '- Describe each number with exactly the meaning given in its field description in the data guide below; never reword it into a different meaning.',
    '- Mention at most 4 numbers in each paragraph, choosing the ones that best describe how the child did; leave the others out.',
    '- End with what an adult may want to observe more closely. If the area is not completed, say the activity was not completed and can be done later.',
    '- If reliability is "caution", say gently that the result should be read with care. If reliability is "invalid", say the activity should be repeated before the result is read.',
    'Describe behaviour, never the child: write "found it harder to hold back taps", never "has attention problems". You may mention things that can affect results, such as tiredness, unclear instructions or an unfamiliar device.',
    'Never diagnose or name any condition, disorder or learning disability. Never use the words diagnosis, diagnosed, disorder, dyslexia, dyscalculia, ADHD, detect, detected, confirm, confirmed or disability, or their equivalents in other languages. Do not give medical advice or a disclaimer; both are shown separately. Use British spelling in English. No markdown, lists, headings, links, emojis or line breaks inside the values.',
    'Data guide: literacy and numeracy were tap-the-answer activities (itemsScored = items that counted, correctAnswers = items answered correctly (write "28 correct", never "answered 28"), incorrectAnswers = items answered wrongly, skipped = no answer, slowAnswers = answers that took slowAnswerSeconds or longer, longPauses = long stretches without an answer, averageSeconds and medianSeconds = answer times, answersBeforePromptEnded, repeatedPairs and repeatedPairsAnsweredDifferently = questions shown twice). Attention was a tap-the-star activity: tap stars, do not tap moons or clouds (fastTapsOnAnyPicture = taps quicker than fastTapLimitSeconds on ANY picture across all trials, stars, moons and clouds together; never describe them as taps on moons or clouds only; firstHalfAverageSeconds and secondHalfAverageSeconds = tapping speed early and late in the activity). A field that is missing was not recorded: do not mention it.',
  ].join('\n');
  return [
    {role: 'system', content: system},
    {role: 'user', content: `Screening data (JSON):\n${JSON.stringify(data)}`},
  ];
}

// ---------------------------------------------------------------------------
// Number reading (check 7)
// ---------------------------------------------------------------------------

const EN_UNITS = {
  zero: 0, one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9,
  ten: 10, eleven: 11, twelve: 12, thirteen: 13, fourteen: 14, fifteen: 15, sixteen: 16,
  seventeen: 17, eighteen: 18, nineteen: 19,
};
const EN_TENS = {twenty: 20, thirty: 30, forty: 40, fifty: 50, sixty: 60, seventy: 70, eighty: 80, ninety: 90};

function englishNumbers(text) {
  const words = text.toLowerCase().split(/[^a-z]+/).filter(Boolean);
  const found = [];
  for (let i = 0; i < words.length; i++) {
    if (words[i] in EN_TENS) {
      const next = EN_UNITS[words[i + 1]];
      if (next >= 1 && next <= 9) {
        found.push(EN_TENS[words[i]] + next);
        i++;
      } else {
        found.push(EN_TENS[words[i]]);
      }
    } else if (words[i] in EN_UNITS) {
      found.push(EN_UNITS[words[i]]);
    }
  }
  return found;
}

const MS_UNITS = {
  kosong: 0, sifar: 0, satu: 1, dua: 2, tiga: 3, empat: 4, lima: 5, enam: 6, tujuh: 7,
  lapan: 8, sembilan: 9,
};

function malayNumbers(text) {
  const words = text.toLowerCase().split(/[^a-z]+/).filter(Boolean);
  const found = [];
  for (let i = 0; i < words.length; i++) {
    const word = words[i];
    if (word === 'sepuluh') {
      found.push(10);
    } else if (word === 'sebelas') {
      found.push(11);
    } else if (word === 'seratus') {
      found.push(100);
    } else if (word in MS_UNITS) {
      const unit = MS_UNITS[word];
      if (words[i + 1] === 'belas') {
        found.push(10 + unit);
        i++;
      } else if (words[i + 1] === 'puluh') {
        const next = MS_UNITS[words[i + 2]];
        if (next >= 1) {
          found.push(unit * 10 + next);
          i += 2;
        } else {
          found.push(unit * 10);
          i++;
        }
      } else {
        found.push(unit);
      }
    }
  }
  return found;
}

const ZH_DIGITS = {零: 0, 一: 1, 二: 2, 两: 2, 三: 3, 四: 4, 五: 5, 六: 6, 七: 7, 八: 8, 九: 9};
// A Chinese numeral directly before a counting word (三次, 二十一颗); not an
// ordinal (第一).
const ZH_COUNT = /(?<!第)([零一二两三四五六七八九十]+)(?=[个次道题颗秒项处张])/g;
// "Do it again once" (再一次, 再做一次, 重新进行一次, 重试一次) is advice, not a
// count from the data, so 一次 there is not read as the number 1. Every other
// 一次 (有一次点击很快) is still 1, and digits are always read. Added 22 Dec 2026
// after a real answer was refused for 重新进行一次.
const ZH_AGAIN_ONCE = /(?:再|重新|重)(?:做|进行|试|玩|完成|开始)?一次/g;

function chineseNumeral(s) {
  if (s.includes('十')) {
    const [tens, ones] = s.split('十');
    return (tens ? ZH_DIGITS[tens] : 1) * 10 + (ones ? ZH_DIGITS[ones] : 0);
  }
  return Number([...s].map((c) => ZH_DIGITS[c]).join(''));
}

/** Every number written in [text], as digits or as number words. */
export function numbersInText(text, language) {
  const found = (text.match(/\d+(?:[.,]\d+)?/g) || []).map((n) => Number(n.replace(',', '.')));
  if (language === 'en') found.push(...englishNumbers(text));
  if (language === 'ms') found.push(...malayNumbers(text));
  if (language === 'zh') {
    const counted = text.replace(ZH_AGAIN_ONCE, '，');
    for (const match of counted.matchAll(ZH_COUNT)) found.push(chineseNumeral(match[1]));
  }
  return found.filter((n) => Number.isFinite(n));
}

// ---------------------------------------------------------------------------
// Language (check 5) and indicator (check 8) helpers
// ---------------------------------------------------------------------------

const CJK = /[㐀-鿿]/g;
const EN_COMMON = new Set([
  'the', 'and', 'of', 'to', 'was', 'were', 'with', 'this', 'that', 'is', 'in', 'on', 'may',
  'more', 'when', 'it', 'or', 'be', 'are', 'an', 'a', 'for', 'but', 'also', 'while', 'not',
]);
const MS_COMMON = new Set([
  'yang', 'dan', 'untuk', 'dengan', 'ini', 'itu', 'tidak', 'anak', 'boleh', 'lebih', 'dalam',
  'ada', 'telah', 'semasa', 'kepada', 'pada', 'adalah', 'juga', 'tetapi', 'apabila', 'sama',
  'atau', 'daripada', 'kerana', 'sila',
]);

function rightLanguage(text, language) {
  const cjk = (text.match(CJK) || []).length;
  if (language === 'zh') {
    const visible = text.replace(/\s/g, '').length;
    return visible > 0 && cjk / visible >= 0.5;
  }
  if (cjk > 0) return false;
  const words = text.toLowerCase().split(/[^a-z]+/).filter(Boolean);
  const en = words.filter((x) => EN_COMMON.has(x)).length;
  const ms = words.filter((x) => MS_COMMON.has(x)).length;
  return language === 'en' ? en >= 2 && en > ms : ms >= 2 && ms > en;
}

function containsLevel(text, word, language) {
  if (language === 'zh') return text.includes(word);
  return new RegExp(`(^|[^a-z])${word}([^a-z]|$)`, 'i').test(text);
}

const REASSURANCE = {
  en: ['no concern', 'nothing to worry', 'no need to worry', 'not a concern', 'no cause for concern', 'all is well', 'perfectly fine'],
  ms: ['tiada kebimbangan', 'tidak perlu risau', 'tidak perlu bimbang', 'tiada apa yang perlu dirisaukan', 'tiada masalah'],
  zh: ['无需担心', '不用担心', '不必担心', '没有问题', '一切正常'],
};

// Check 9 patterns. Judgements of performance or ability (any level), and
// shortened domain names. The full names in DOMAIN_NAMES never match.
const JUDGEMENT = {
  en: [
    /\b(performed|did|scored|coped|managed)\s+(very\s+|quite\s+|rather\s+)?(poorly|badly|weakly)\b/i,
    /\b(poor|weak|low|bad|below[- ]average)\s+(performance|performer|ability|abilities|skills?)\b/i,
    /\bperformance\s+(was|is)\s+(very\s+|quite\s+)?(low|poor|weak|bad|moderate|high|inconclusive)\b/i,
  ],
  ms: [
    /\bprestasi(nya)?\s+(anak\s+)?((adalah|ialah|agak|sangat)\s+)?(lemah|rendah|teruk|buruk|kurang\s+baik|kurang\s+memuaskan|tidak\s+memuaskan|sederhana|tinggi)\b/i,
    /\bberprestasi\s+(rendah|lemah|buruk|teruk)\b/i,
  ],
  zh: [
    /(表现|成绩|能力|水平)(为|是|得|上|方面)?(较低|中等|较高|尚不明确|较差|很差|差|不好|不佳|欠佳|较弱|薄弱|偏弱|落后)/,
  ],
};
const SHORT_NAME = {
  en: [
    /\b(literacy|numeracy|attention)\s+indicator\b/i,
    /\battention[- ]related\s+indicator\b/i,
  ],
  ms: [
    /\b(petunjuk|indikator)\s+(literasi|numerasi|perhatian)\b/i,
    /\b(petunjuk|indikator)\s+berkaitan\s+perhatian\b/i,
  ],
  zh: [
    /(读写|识字|阅读|数学|数字|数感|计算|注意力?|专注力?)(活动)?的?指标/,
    /注意力?相关的?指标/,
  ],
};

/** Check 9: true if [text] judges performance or shortens a domain name. */
export function judgesOrShortens(text, language) {
  return [...JUDGEMENT[language], ...SHORT_NAME[language]].some((pattern) => pattern.test(text));
}

function matchesIndicator(text, indicator, language) {
  const words = LEVEL_WORDS[language];
  if (!containsLevel(text, words[indicator], language)) return false;
  for (const [level, word] of Object.entries(words)) {
    if (level !== indicator && containsLevel(text, word, language)) return false;
  }
  if (indicator === 'moderate' || indicator === 'high') {
    const lower = text.toLowerCase();
    if (REASSURANCE[language].some((phrase) => lower.includes(phrase))) return false;
  }
  return true;
}

// ---------------------------------------------------------------------------
// Reading and checking the model's answer
// ---------------------------------------------------------------------------

function parseSections(raw) {
  if (typeof raw !== 'string') return null;
  let text = raw.trim();
  const fenced = /^```(?:json)?\s*([\s\S]*?)\s*```$/.exec(text);
  if (fenced) text = fenced[1];
  let parsed;
  try {
    parsed = JSON.parse(text);
  } catch {
    return null;
  }
  if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) return null;
  const keys = Object.keys(parsed);
  if (keys.length !== DOMAINS.length || !DOMAINS.every((d) => keys.includes(d))) return null;
  if (!DOMAINS.every((d) => typeof parsed[d] === 'string')) return null;
  return parsed;
}

function fail(reason, domain) {
  return domain ? {ok: false, reason, domain} : {ok: false, reason};
}

/**
 * Runs checks 1, 2 and 4 to 8 on the model's raw text (check 3 happens in
 * callOpenRouter). Returns {ok: true, sections} or {ok: false, reason, domain?}.
 */
export function validateDomainExplanation(raw, data, language) {
  const parsed = parseSections(raw);
  if (!parsed) return fail('json');

  const sections = {};
  for (const domain of DOMAINS) {
    const value = parsed[domain];
    if (/[\r\n]/.test(value.trim())) return fail('format', domain);
    const text = value.replace(/[ \t]+/g, ' ').trim();
    const size = language === 'zh' ? text.replace(/\s/g, '').length : text.split(' ').filter(Boolean).length;
    if (size < (language === 'zh' ? MIN_ZH_CHARS : MIN_WORDS)) return fail('json', domain);
    sections[domain] = text;
  }

  for (const domain of DOMAINS) {
    const text = sections[domain];
    if (/[*#`\[\]<>{}_~|•]|https?:|www\./i.test(text)) return fail('format', domain);
    if (!/[.!?。！？]$/.test(text)) return fail('incomplete', domain);
  }

  for (const domain of DOMAINS) {
    if (!rightLanguage(sections[domain], language)) return fail('language', domain);
  }
  const all = DOMAINS.map((d) => sections[d]);
  if (language === 'zh') {
    if (all.join('').replace(/\s/g, '').length >= MAX_ZH_CHARS) return fail('length');
  } else if (all.join(' ').split(' ').filter(Boolean).length >= MAX_WORDS) {
    return fail('length');
  }

  for (const domain of DOMAINS) {
    if (!isSafe(sections[domain])) return fail('unsafe', domain);
  }
  for (const domain of DOMAINS) {
    const allowed = numbersIn(data[domain]);
    if (numbersInText(sections[domain], language).some((n) => !allowed.has(n))) {
      return fail('invented_number', domain);
    }
  }
  for (const domain of DOMAINS) {
    if (!matchesIndicator(sections[domain], data[domain].indicator, language)) {
      return fail('indicator_mismatch', domain);
    }
  }
  for (const domain of DOMAINS) {
    if (judgesOrShortens(sections[domain], language)) return fail('judgement_or_short_name', domain);
  }
  return {ok: true, sections};
}

/** One text for older readers (resultSummaries.explanationText). */
export function joinSections(sections) {
  return DOMAINS.reduce((text, domain) => {
    const section = sections[domain];
    if (!text) return section;
    return /[。！？]$/.test(text) ? text + section : `${text} ${section}`;
  }, '');
}
