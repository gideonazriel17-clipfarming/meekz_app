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
    indicator: 'low', completed: true, itemsScored: 10, correctAnswers: 9, incorrectAnswers: 1,
    skipped: 0, slowAnswers: 1, slowAnswerSeconds: 5, longPauses: 0, averageSeconds: 2.1,
    medianSeconds: 1.8, answersBeforePromptEnded: 0, repeatedPairs: 3,
    repeatedPairsAnsweredDifferently: 0,
  },
  numeracy: {indicator: 'inconclusive', completed: false},
  attention: {
    indicator: 'moderate', completed: true, starsShown: 21, starsTapped: 17, starsMissed: 4,
    moonsAndCloudsShown: 9, moonsAndCloudsTapped: 4, fastTapsOnAnyPicture: 3,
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
    numeracy: '数学相关指标为尚不明确，因为这个活动没有完成。可以在孩子准备好时再完成这个活动。',
    attention: '注意力相关的任务行为指标为中等。孩子点了21颗星星中的17颗，也点了4次月亮或云朵，有3次点得很快。请谨慎看待，并留意孩子休息充足时是否更容易停住不点。',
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
    'under 90 words for all three together',
    'HARD LIMIT',
    'at most 4 numbers in each paragraph',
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

test('prompt: each level is stated as "the [full domain name] indicator is [level]"', () => {
  const en = ex.buildDomainMessages(DATA, 'en')[0].content;
  assert.ok(en.includes('"The literacy-related indicator is low."'));
  assert.ok(en.includes('"The numeracy-related indicator is inconclusive."'));
  assert.ok(en.includes('"The attention-related task behaviour indicator is moderate."'));
  const ms = ex.buildDomainMessages(DATA, 'ms')[0].content;
  assert.ok(ms.includes('"Petunjuk berkaitan literasi adalah rendah."'));
  assert.ok(ms.includes('"Petunjuk tingkah laku tugasan berkaitan perhatian adalah sederhana."'));
  const zh = ex.buildDomainMessages(DATA, 'zh')[0].content;
  assert.ok(zh.includes('"读写相关指标为较低。"'));
  assert.ok(zh.includes('"数学相关指标为尚不明确。"'));
  assert.ok(zh.includes('"注意力相关的任务行为指标为中等。"'));
});

test('prompt: full domain names always, and never a judgement of the child', () => {
  const en = ex.buildDomainMessages(DATA, 'en')[0].content;
  assert.ok(en.includes('never shorten them'));
  assert.ok(en.includes('never as a judgement of the child or of how well they performed'));
  const zh = ex.buildDomainMessages(DATA, 'zh')[0].content;
  assert.ok(zh.includes('"…相关指标为较低"'));
  assert.ok(zh.includes('"表现较低"'));
  const ms = ex.buildDomainMessages(DATA, 'ms')[0].content;
  assert.ok(ms.includes('"prestasi lemah"'));
});

test('prompt: targets sit well under the hard limits, and the hard limits are stated (A2, 22 Dec 2026)', () => {
  for (const language of ['en', 'ms', 'zh']) {
    const system = ex.buildDomainMessages(DATA, language)[0].content;
    assert.ok(system.includes('about 25 to 30 words including the opening sentence (Chinese: about 55 to 60 characters)'), language);
    assert.ok(system.includes('Aim for under 90 words for all three together (Chinese: under 180 characters)'), language);
    assert.ok(system.includes('HARD LIMIT: all three paragraphs together must be under 120 words (Chinese: under 240 characters).'), language);
    assert.ok(system.includes('the answer is thrown away and the parent sees no explanation'), language);
    assert.ok(!system.includes('95 words') && !system.includes('190 characters'), `old targets gone (${language})`);
  }
  // The checks themselves are unchanged (option B, loosening, is not approved).
  assert.equal(ex.MAX_WORDS, 120);
  assert.equal(ex.MAX_ZH_CHARS, 240);
});

test('prompt: at most 4 numbers in each paragraph, the ones that best describe how the child did (A2)', () => {
  for (const language of ['en', 'ms', 'zh']) {
    const system = ex.buildDomainMessages(DATA, language)[0].content;
    assert.ok(system.includes('- Mention at most 4 numbers in each paragraph, choosing the ones that best describe how the child did; leave the others out.'), language);
  }
});

test('prompt: each number keeps exactly the meaning of its field', () => {
  const en = ex.buildDomainMessages(DATA, 'en')[0].content;
  assert.ok(en.includes('Describe each number with exactly the meaning given in its field description'));
  assert.ok(en.includes('correctAnswers = items answered correctly (write "28 correct", never "answered 28")'));
  assert.ok(en.includes('fastTapsOnAnyPicture = taps quicker than fastTapLimitSeconds on ANY picture'));
  assert.ok(en.includes('never describe them as taps on moons or clouds only'));
  for (const old of [' correct,', ' incorrect,', 'tapsFasterThanLimit']) {
    assert.ok(!en.includes(old), old);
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

// Real answer from comparison run 4 (22 Dec 2026, anthropic/claude-haiku-5.5,
// invalid_nothing_usable, Chinese). It was refused only because 一次 in
// 重新进行一次 ("do it again once") was read as the number 1.
const NOTHING_USABLE = {
  reliability: 'invalid', overall: 'inconclusive',
  literacy: {indicator: 'inconclusive', completed: false},
  numeracy: {indicator: 'inconclusive', completed: false},
  attention: {indicator: 'inconclusive', completed: false},
};
const REAL_AGAIN_ONCE = '{"literacy":"读写相关指标为尚不明确。该活动未完成，可以稍后再进行。由于本次记录的可靠性为无效，建议先重新进行一次，再解读结果。","numeracy":"数学相关指标为尚不明确。该活动未完成，可以稍后再进行。由于本次记录的可靠性为无效，建议先重新进行一次，再解读结果。","attention":"注意力相关的任务行为指标为尚不明确。该活动未完成，可以稍后再进行。由于本次记录的可靠性为无效，建议先重新进行一次，再解读结果。"}';

test('check 7: "do it again once" (再一次, 重新进行一次) is not the number 1', () => {
  const result = check(REAL_AGAIN_ONCE, 'zh', NOTHING_USABLE);
  assert.equal(result.ok, true, JSON.stringify(result));
  for (const phrase of ['再一次', '再做一次', '再试一次', '重新进行一次', '重做一次', '稍后再进行一次']) {
    assert.deepEqual(ex.numbersInText(`可以${phrase}。`, 'zh'), [], phrase);
  }
});

test('check 7: every other 一次 is still 1, and invented numbers are still refused', () => {
  assert.deepEqual(ex.numbersInText('有一次点击很快。', 'zh'), [1]);
  assert.deepEqual(ex.numbersInText('可以再做三次。', 'zh'), [3]);
  assert.deepEqual(ex.numbersInText('可以重新进行1次。', 'zh'), [1]);
  // The nothing-usable data has no numbers at all, so each of these is invented.
  for (const [from, to] of [
    ['该活动未完成', '该活动有一次答错'],
    ['重新进行一次', '重新进行三次'],
    ['重新进行一次', '重新进行1次'],
  ]) {
    const sections = JSON.parse(REAL_AGAIN_ONCE);
    sections.literacy = sections.literacy.replace(from, to);
    const result = check(sections, 'zh', NOTHING_USABLE);
    assert.equal(result.reason, 'invented_number', to);
    assert.equal(result.domain, 'literacy', to);
  }
  // And in the main case: 五次 is not in the attention data.
  assert.equal(check(withSection('zh', 'attention', GOOD.zh.attention.replace('有3次', '有五次')), 'zh').reason, 'invented_number');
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

// ---------------------------------------------------------------------------
// Check 9 (22 Dec 2026): name the indicator, never judge the child's
// performance; always the full domain name.
// ---------------------------------------------------------------------------

// Real sections from the 22 Dec 2026 comparison run (openai/gpt-6-luna) that
// passed checks 1 to 8 but judged performance or shortened the domain name.
const REAL_FAILING = [
  ['zh', '识字活动表现较低，30题中答对28题、答错1题、跳过1题；结果请谨慎看待。成人可继续留意听清题目后选择答案的情况。'],
  ['zh', '注意活动表现中等，21颗星中点了17颗、漏掉4颗；9个非星星图形中点了4个，结果请谨慎看待。成人可继续留意看到不同图形时的点击情况。'],
  ['zh', '读写指标为尚不明确。活动未完成，可稍后重做；应先重做再阅读结果，成人可留意孩子理解题目和选择答案的过程。'],
  ['zh', '注意力指标为尚不明确。活动未完成，可稍后重做；应先重做再阅读结果，成人可留意孩子区分星星、月亮和云朵的过程。'],
  ['en', 'The literacy indicator is inconclusive; the activity was not completed and should be repeated before the result is read. It can be done later, with an adult observing how the instructions and tapping activity go.'],
  ['en', 'The attention indicator is inconclusive; the activity was not completed and should be repeated before the result is read. It can be done later, with an adult observing how the instructions and tapping activity go.'],
  ['ms', 'Petunjuk literasi ialah belum muktamad; aktiviti mengetik jawapan tidak diselesaikan. Aktiviti boleh dibuat kemudian dan perlu diulang sebelum hasil dibaca; orang dewasa boleh memerhati cara arahan difahami.'],
  ['ms', 'Petunjuk perhatian ialah belum muktamad; aktiviti mengetik bintang tidak diselesaikan. Aktiviti boleh dibuat kemudian dan perlu diulang sebelum hasil dibaca; orang dewasa boleh memerhati pilihan ketikan.'],
];

test('check 9: the real failing sentences from the 22 Dec run are refused', () => {
  for (const [language, text] of REAL_FAILING) {
    assert.equal(ex.judgesOrShortens(text, language), true, text);
  }
});

test('check 9: the good sections in all three languages pass', () => {
  for (const language of ['en', 'ms', 'zh']) {
    assert.deepEqual(check(GOOD[language], language).ok, true, language);
    for (const domain of ex.DOMAINS) {
      assert.equal(ex.judgesOrShortens(GOOD[language][domain], language), false, `${language} ${domain}`);
    }
  }
});

test('check 9: judging performance is refused in each language', () => {
  const cases = [
    ['en', 'literacy', 'The literacy-related indicator is low, although the child performed poorly on 1 item. An adult may keep noticing reading.'],
    ['en', 'literacy', 'The literacy-related indicator is low. The child did badly on 1 slow answer, and an adult may keep noticing this.'],
    ['en', 'attention', 'The attention-related task behaviour indicator is moderate. Their performance was weak with 4 moons or clouds tapped, so please read this with care.'],
    ['ms', 'literacy', 'Petunjuk berkaitan literasi adalah rendah. Prestasi lemah pada 1 soalan, dan orang dewasa boleh terus memerhati anak.'],
    ['zh', 'attention', '注意力相关的任务行为指标为中等。孩子表现较差，点了4次月亮或云朵，请谨慎看待并留意孩子的情况。'],
  ];
  for (const [language, domain, text] of cases) {
    const result = check(withSection(language, domain, text), language);
    assert.deepEqual(result, {ok: false, reason: 'judgement_or_short_name', domain}, text);
  }
});

test('check 9: a shortened domain name is refused in each language', () => {
  const cases = [
    ['en', 'attention', 'The attention indicator is moderate. The child tapped 17 of 21 stars and 4 moons or clouds, so please read this with care.'],
    ['en', 'attention', 'The attention-related indicator is moderate. The child tapped 17 of 21 stars and 4 moons or clouds, so please read this with care.'],
    ['en', 'literacy', 'The literacy indicator is low. The child answered 9 of 10 items correctly, and an adult may keep noticing reading.'],
    ['en', 'numeracy', 'The numeracy indicator is inconclusive because this activity was not completed. It can be done later.'],
    ['ms', 'literacy', 'Petunjuk literasi adalah rendah. Anak menjawab 9 daripada 10 soalan dengan betul dan orang dewasa boleh terus memerhati.'],
    ['ms', 'attention', 'Petunjuk berkaitan perhatian adalah sederhana. Anak menekan 17 daripada 21 bintang, jadi sila baca keputusan ini dengan berhati-hati.'],
    ['zh', 'literacy', '读写指标为较低。孩子在10道题中答对9道，成人可以继续留意孩子阅读日常词语时的信心。'],
    ['zh', 'attention', '注意力相关指标为中等。孩子点了21颗星星中的17颗，请谨慎看待并留意孩子的情况。'],
  ];
  for (const [language, domain, text] of cases) {
    const result = check(withSection(language, domain, text), language);
    assert.deepEqual(result, {ok: false, reason: 'judgement_or_short_name', domain}, text);
  }
});

test('check 9 runs after checks 1 to 8 (it never hides an earlier failure)', () => {
  const text = 'The attention indicator is moderate and the child had no concern at all with 99 taps today.';
  assert.equal(check(withSection('en', 'attention', text)).reason, 'invented_number');
});

// ---------------------------------------------------------------------------
// Request settings for the domain call (22 Dec 2026, step 2). The second
// comparison showed hidden thinking using up all 600 tokens.
// ---------------------------------------------------------------------------

function recordingFetch(reply) {
  const requests = [];
  const fetchImpl = async (url, init) => {
    requests.push({url, body: JSON.parse(init.body)});
    return {ok: true, status: 200, json: async () => reply};
  };
  return {requests, fetchImpl};
}
const stopReply = {choices: [{finish_reason: 'stop', message: {content: 'Some text.'}}]};
const MESSAGES = [{role: 'user', content: 'facts'}];

test('domain call: max_tokens 1200 and low reasoning; everything else as before', async () => {
  const {requests, fetchImpl} = recordingFetch(stopReply);
  const text = await ex.callDomainModel({apiKey: 'k', model: 'vendor/model', messages: MESSAGES, fetchImpl});
  assert.equal(text, 'Some text.');
  assert.equal(requests.length, 1);
  assert.deepEqual(requests[0].body, {
    model: 'vendor/model',
    messages: MESSAGES,
    temperature: 0.3,
    max_tokens: 1200,
    provider: {data_collection: 'deny'},
    reasoning: {effort: 'low'},
  });
  assert.equal(ex.DOMAIN_MAX_TOKENS, 1200);
  assert.deepEqual(ex.DOMAIN_REASONING, {effort: 'low'});
  assert.ok(Object.isFrozen(ex.DOMAIN_REASONING));
});

test('domain call: finish_reason "length" is still a failure (cut-off guard unchanged)', async () => {
  const {fetchImpl} = recordingFetch({choices: [{finish_reason: 'length', message: {content: 'Cut'}}]});
  await assert.rejects(
    ex.callDomainModel({apiKey: 'k', model: 'm', messages: MESSAGES, fetchImpl}),
    /cut off/
  );
});

test('domain call: a missing key or model still fails before any request', async () => {
  const {requests, fetchImpl} = recordingFetch(stopReply);
  await assert.rejects(ex.callDomainModel({apiKey: '', model: 'm', messages: MESSAGES, fetchImpl}), /OPENROUTER_API_KEY/);
  assert.equal(requests.length, 0);
});

test('the old single-paragraph call is unchanged: max_tokens 600, no reasoning setting', async () => {
  const explain = await import('../../explanation_worker/src/explain.js');
  const {requests, fetchImpl} = recordingFetch(stopReply);
  await explain.callOpenRouter({apiKey: 'k', model: 'm', messages: MESSAGES, fetchImpl});
  assert.equal(requests[0].body.max_tokens, 600);
  assert.equal('reasoning' in requests[0].body, false);
  assert.equal(explain.AI_TIMEOUT_MS, 6000);
});

test('domain call: the comparison tool may try another effort (development only)', async () => {
  const {requests, fetchImpl} = recordingFetch(stopReply);
  await ex.callDomainModel({apiKey: 'k', model: 'm', messages: MESSAGES, fetchImpl, reasoning: {effort: 'none'}});
  assert.deepEqual(requests[0].body.reasoning, {effort: 'none'});
  assert.equal(requests[0].body.max_tokens, 1200);
});
