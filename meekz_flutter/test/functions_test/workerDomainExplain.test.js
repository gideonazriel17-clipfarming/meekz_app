'use strict';

/**
 * Tests for explanation_worker/src/domainExplain.js: the per-domain prompt,
 * reading the model's JSON, and the 8 validation checks. Any failed check
 * means "Explanation unavailable" in the app; there is no template.
 */

const test = require('node:test');
const assert = require('node:assert/strict');

let ex;
test.before(async () => {
  ex = await import('../../explanation_worker/src/domainExplain.js');
});

// A moderate attention case with caution reliability; numeracy not played.
const DATA = {
  reliability: 'caution',
  overall: 'moderate',
  literacy: {
    indicator: 'low', completed: true, itemsScored: 10, correct: 9, incorrect: 1,
    skipped: 0, slowAnswers: 1, slowAnswerSeconds: 5, longPauses: 0, averageSeconds: 2.1,
    medianSeconds: 1.8, answersBeforePromptEnded: 0, repeatedPairs: 3,
    repeatedPairsAnsweredDifferently: 0,
  },
  numeracy: {indicator: 'inconclusive', completed: false},
  attention: {
    indicator: 'moderate', completed: true, starsShown: 21, starsTapped: 17, starsMissed: 4,
    moonsAndCloudsShown: 9, moonsAndCloudsTapped: 4, tapsFasterThanLimit: 3,
    fastTapLimitSeconds: 0.2, longPauses: 1, averageSeconds: 0.6, medianSeconds: 0.5,
    firstHalfAverageSeconds: 0.5, secondHalfAverageSeconds: 0.7,
  },
};

const GOOD = {
  en: {
    literacy: 'The literacy-related indicator is low. The child answered 9 of 10 items correctly, with 1 slow answer and no skipped items. An adult may simply keep noticing how confidently the child reads everyday words.',
    numeracy: 'The numeracy-related indicator is inconclusive because this activity was not completed. It can be done later, when the child is rested and ready, to give a fuller picture.',
    attention: 'The attention-related task behaviour indicator is moderate. The child tapped 17 of 21 stars but also tapped 4 moons or clouds, and 3 taps came very quickly. Please read this with care and notice whether holding back taps is easier when rested.',
  },
  ms: {
    literacy: 'Petunjuk berkaitan literasi adalah rendah. Anak menjawab 9 daripada 10 soalan dengan betul, dengan 1 jawapan yang perlahan. Orang dewasa boleh terus memerhati keyakinan anak semasa membaca perkataan harian.',
    numeracy: 'Petunjuk berkaitan numerasi adalah belum muktamad kerana aktiviti ini tidak diselesaikan. Aktiviti ini boleh dibuat kemudian apabila anak sudah bersedia.',
    attention: 'Petunjuk tingkah laku tugasan berkaitan perhatian adalah sederhana. Anak menekan 17 daripada 21 bintang tetapi juga menekan 4 bulan atau awan, dan 3 tekanan sangat cepat. Sila baca keputusan ini dengan berhati-hati dan perhatikan sama ada anak lebih mudah menahan diri apabila cukup rehat.',
  },
  zh: {
    literacy: '读写相关指标为较低。孩子在10道题中答对9道，有1次作答较慢。成人可以继续留意孩子阅读日常词语时的信心。',
    numeracy: '数字相关指标尚不明确，因为这个活动没有完成。可以在孩子准备好时再完成这个活动。',
    attention: '注意力相关任务行为指标为中等。孩子点了21颗星星中的17颗，也点了4次月亮或云朵，有3次点得很快。请谨慎看待，并留意孩子休息充足时是否更容易停住不点。',
  },
};

const raw = (sections) => JSON.stringify(sections);
const check = (sections, language = 'en', data = DATA) =>
  ex.validateDomainExplanation(typeof sections === 'string' ? sections : raw(sections), data, language);
const withSection = (language, domain, text) => ({...GOOD[language], [domain]: text});

// ---------------------------------------------------------------------------
// Prompt
// ---------------------------------------------------------------------------

test('prompt: one system and one user message, data as JSON', () => {
  const messages = ex.buildDomainMessages(DATA, 'en');
  assert.equal(messages.length, 2);
  assert.equal(messages[0].role, 'system');
  assert.equal(messages[1].role, 'user');
  assert.ok(messages[1].content.startsWith('Screening data (JSON):'));
  assert.deepEqual(JSON.parse(messages[1].content.split('\n').slice(1).join('\n')), DATA);
});

test('prompt: language and the level words for each language', () => {
  assert.match(ex.buildDomainMessages(DATA, 'en')[0].content, /Write only in English\./);
  assert.match(ex.buildDomainMessages(DATA, 'ms')[0].content, /Write only in Bahasa Melayu\./);
  assert.match(ex.buildDomainMessages(DATA, 'zh')[0].content, /Simplified Chinese/);
  assert.match(ex.buildDomainMessages(DATA, 'ms')[0].content, /moderate = "sederhana"/);
  assert.match(ex.buildDomainMessages(DATA, 'zh')[0].content, /inconclusive = "尚不明确"/);
});

test('prompt: the approved rules are all present', () => {
  const system = ex.buildDomainMessages(DATA, 'en')[0].content;
  for (const phrase of [
    'PRELIMINARY screening result',
    'exactly three keys: "literacy", "numeracy", "attention"',
    'under 110 words',
    'Do not use the other level words anywhere in that paragraph',
    'written as digits exactly as given',
    'If reliability is "caution"',
    'If reliability is "invalid"',
    'found it harder to hold back taps',
    'Never diagnose',
    'British spelling',
    'No markdown',
  ]) {
    assert.ok(system.includes(phrase), phrase);
  }
});

test('prompt: no IDs, names or dates can be in it', () => {
  const text = JSON.stringify(ex.buildDomainMessages(DATA, 'en'));
  assert.equal(/childId|sessionId|userId|classificationId|createdAt/i.test(text), false);
});

// ---------------------------------------------------------------------------
// Good answers pass in every language
// ---------------------------------------------------------------------------

for (const language of ['en', 'ms', 'zh']) {
  test(`a good ${language} answer passes and returns the three sections`, () => {
    const result = check(GOOD[language], language);
    assert.equal(result.ok, true, JSON.stringify(result));
    assert.deepEqual(result.sections, GOOD[language]);
  });
}

test('extra spaces are tidied and one outer ```json wrapper is allowed', () => {
  const wrapped = '```json\n' + raw({...GOOD.en, literacy: `  ${GOOD.en.literacy}  `}) + '\n```';
  const result = check(wrapped);
  assert.equal(result.ok, true, JSON.stringify(result));
  assert.equal(result.sections.literacy, GOOD.en.literacy);
});

// ---------------------------------------------------------------------------
// Check 1: valid JSON with exactly the three keys
// ---------------------------------------------------------------------------

test('check 1: not JSON, an array, or not text at all', () => {
  assert.equal(check('The literacy-related indicator is low.').reason, 'json');
  assert.equal(check('[1,2,3]').reason, 'json');
  assert.equal(ex.validateDomainExplanation(undefined, DATA, 'en').reason, 'json');
});

test('check 1: a missing key, an extra key, or a value that is not text', () => {
  const {attention, ...missing} = GOOD.en;
  assert.equal(check(missing).reason, 'json');
  assert.equal(check({...GOOD.en, overall: 'Fine.'}).reason, 'json');
  assert.equal(check({...GOOD.en, numeracy: 3}).reason, 'json');
  assert.equal(check({...GOOD.en, numeracy: ''}).reason, 'json');
});

test('check 1: a section that is far too short', () => {
  assert.equal(check(withSection('en', 'numeracy', 'Inconclusive, not completed.')).reason, 'json');
  assert.equal(check(withSection('zh', 'numeracy', '尚不明确。'), 'zh').reason, 'json');
});

// ---------------------------------------------------------------------------
// Check 2: total under 120 words (Chinese: under 240 characters)
// ---------------------------------------------------------------------------

function padEnglish(totalWords) {
  const base = GOOD.en.literacy.split(' ').length + GOOD.en.numeracy.split(' ').length
    + GOOD.en.attention.split(' ').length;
  const extra = Array(totalWords - base).fill('gently').join(' ');
  return withSection('en', 'numeracy',
    GOOD.en.numeracy.replace('to give a fuller picture.', `to give a fuller picture ${extra}.`));
}

test('check 2: 119 words in total pass, 120 do not', () => {
  assert.equal(check(padEnglish(119)).ok, true);
  assert.equal(check(padEnglish(120)).reason, 'length');
});

test('check 2: Chinese 239 characters pass, 240 do not', () => {
  const used = Object.values(GOOD.zh).join('').length;
  const pad = (n) => withSection('zh', 'numeracy', GOOD.zh.numeracy.replace('没有完成。', `没有完成${'慢'.repeat(n)}。`));
  const atLimit = pad(239 - used);
  assert.equal(Object.values(atLimit).join('').length, 239);
  assert.equal(check(atLimit, 'zh').ok, true);
  assert.equal(check(pad(240 - used), 'zh').reason, 'length');
});

// ---------------------------------------------------------------------------
// Check 3: finish_reason "length" is handled by callOpenRouter (it throws);
// see workerDomainHandler.test.js. Check 4: plain text, ends a sentence.
// ---------------------------------------------------------------------------

test('check 4: markdown, links or line breaks are refused', () => {
  assert.equal(check(withSection('en', 'attention', GOOD.en.attention.replace('moderate', '**moderate**'))).reason, 'format');
  assert.equal(check(withSection('en', 'literacy', `${GOOD.en.literacy} See https://example.com.`)).reason, 'format');
  assert.equal(check(withSection('en', 'literacy', GOOD.en.literacy.replace('. The child', '.\nThe child'))).reason, 'format');
});

test('check 4: every section must end with sentence punctuation', () => {
  assert.equal(check(withSection('en', 'literacy', GOOD.en.literacy.replace(/\.$/, ''))).reason, 'incomplete');
  assert.equal(check(withSection('zh', 'literacy', GOOD.zh.literacy.replace(/。$/, '')), 'zh').reason, 'incomplete');
});

// ---------------------------------------------------------------------------
// Check 5: correct language
// ---------------------------------------------------------------------------

test('check 5: English sections for a Malay request are refused, and the reverse', () => {
  assert.equal(check(GOOD.en, 'ms').reason, 'language');
  assert.equal(check(GOOD.ms, 'en').reason, 'language');
});

test('check 5: one section in the wrong language is enough to refuse', () => {
  assert.equal(check(withSection('ms', 'numeracy', GOOD.en.numeracy), 'ms').reason, 'language');
  assert.equal(check(withSection('zh', 'numeracy', GOOD.en.numeracy), 'zh').reason, 'language');
  assert.equal(check(withSection('en', 'numeracy', `${GOOD.en.numeracy.slice(0, -1)} 数字。`)).reason, 'language');
});

// ---------------------------------------------------------------------------
// Check 6: safety filter on every section (safetyFilter.js unchanged)
// ---------------------------------------------------------------------------

test('check 6: forbidden wording in any one section is refused', () => {
  const unsafe = withSection('en', 'numeracy',
    'The numeracy-related indicator is inconclusive and nothing was diagnosed because the activity was not completed today.');
  assert.equal(check(unsafe).reason, 'unsafe');
});

// ---------------------------------------------------------------------------
// Check 7: anti-invention (every number must be in that domain's data)
// ---------------------------------------------------------------------------

test('check 7: a digit not in that domain\'s data is refused', () => {
  const result = check(withSection('en', 'attention', GOOD.en.attention.replace('17 of 21', '18 of 21')));
  assert.equal(result.reason, 'invented_number');
  assert.equal(result.domain, 'attention');
});

test('check 7: a number from ANOTHER domain does not count', () => {
  // 10 is literacy's itemsScored, not in the attention data.
  const result = check(withSection('en', 'attention', GOOD.en.attention.replace('3 taps', '10 taps')));
  assert.equal(result.reason, 'invented_number');
});

test('check 7: decimals must match exactly', () => {
  const ok = withSection('en', 'attention', GOOD.en.attention.replace('very quickly', 'very quickly, about 0.6 seconds on average'));
  assert.equal(check(ok).ok, true);
  const bad = withSection('en', 'attention', GOOD.en.attention.replace('very quickly', 'very quickly, about 0.8 seconds on average'));
  assert.equal(check(bad).reason, 'invented_number');
});

test('check 7: a percentage is a new number and is refused', () => {
  assert.equal(check(withSection('en', 'literacy', GOOD.en.literacy.replace('9 of 10 items', '90% of items'))).reason, 'invented_number');
});

test('check 7: English number words count as numbers', () => {
  assert.equal(check(withSection('en', 'attention', GOOD.en.attention.replace('4 moons', 'four moons'))).ok, true);
  assert.equal(check(withSection('en', 'attention', GOOD.en.attention.replace('4 moons', 'five moons'))).reason, 'invented_number');
});

test('check 7: Malay number words count as numbers', () => {
  assert.equal(check(withSection('ms', 'attention', GOOD.ms.attention.replace('4 bulan', 'empat bulan')), 'ms').ok, true);
  assert.equal(check(withSection('ms', 'attention', GOOD.ms.attention.replace('4 bulan', 'lima bulan')), 'ms').reason, 'invented_number');
  assert.equal(check(withSection('ms', 'attention', GOOD.ms.attention.replace('4 bulan', 'dua belas bulan')), 'ms').reason, 'invented_number');
});

test('check 7: Chinese numerals before a counting word count as numbers', () => {
  assert.equal(check(withSection('zh', 'attention', GOOD.zh.attention.replace('4次', '四次')), 'zh').ok, true);
  assert.equal(check(withSection('zh', 'attention', GOOD.zh.attention.replace('4次', '五次')), 'zh').reason, 'invented_number');
  assert.equal(check(withSection('zh', 'attention', GOOD.zh.attention.replace('21颗', '二十一颗')), 'zh').ok, true);
});

test('check 7: ordinals and "first/second half" are not counts', () => {
  const en = withSection('en', 'attention', GOOD.en.attention.replace('very quickly.', 'very quickly in the first half.'));
  assert.equal(check(en).ok, true);
  const zh = withSection('zh', 'attention', GOOD.zh.attention.replace('有3次', '第一部分有3次'));
  assert.equal(check(zh, 'zh').ok, true);
});

// ---------------------------------------------------------------------------
// Check 8: consistent with the domain's indicator
// ---------------------------------------------------------------------------

test('check 8: the section must name its own level', () => {
  const result = check(withSection('en', 'attention', GOOD.en.attention.replace(' is moderate.', ' was worked out.')));
  assert.equal(result.reason, 'indicator_mismatch');
  assert.equal(result.domain, 'attention');
});

test('check 8: another level word in the section is refused', () => {
  assert.equal(check(withSection('en', 'attention', GOOD.en.attention.replace('is moderate', 'is low'))).reason, 'indicator_mismatch');
  assert.equal(check(withSection('en', 'attention', `${GOOD.en.attention.slice(0, -1)}, not high.`)).reason, 'indicator_mismatch');
  assert.equal(check(withSection('ms', 'attention', GOOD.ms.attention.replace('sederhana', 'tinggi')), 'ms').reason, 'indicator_mismatch');
  assert.equal(check(withSection('zh', 'attention', GOOD.zh.attention.replace('中等', '较低')), 'zh').reason, 'indicator_mismatch');
});

test('check 8: level words are whole words ("slower" is not "low")', () => {
  const ok = withSection('en', 'attention', GOOD.en.attention.replace('very quickly', 'very quickly, then slower and higher-paced'));
  assert.equal(check(ok).ok, true);
});

test('check 8: reassurance is refused for moderate and high', () => {
  const en = withSection('en', 'attention', GOOD.en.attention.replace('Please read', 'There is nothing to worry about. Please read'));
  assert.equal(check(en).reason, 'indicator_mismatch');
  const ms = withSection('ms', 'attention', `${GOOD.ms.attention} Tiada kebimbangan.`);
  assert.equal(check(ms, 'ms').reason, 'indicator_mismatch');
  const zh = withSection('zh', 'attention', `${GOOD.zh.attention}无需担心。`);
  assert.equal(check(zh, 'zh').reason, 'indicator_mismatch');
});

test('check 8: reassurance is allowed for a low indicator', () => {
  const ok = withSection('en', 'literacy', GOOD.en.literacy.replace('An adult may', 'There is no need to worry; an adult may'));
  assert.equal(check(ok).ok, true);
});

// ---------------------------------------------------------------------------
// Result shape
// ---------------------------------------------------------------------------

test('joinSections gives one text for older readers, in domain order', () => {
  assert.equal(ex.joinSections(GOOD.en), `${GOOD.en.literacy} ${GOOD.en.numeracy} ${GOOD.en.attention}`);
  assert.equal(ex.joinSections(GOOD.zh), `${GOOD.zh.literacy}${GOOD.zh.numeracy}${GOOD.zh.attention}`);
});
