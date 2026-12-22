/**
 * Turns a session's stored gameResults into the per-domain answer data the
 * AI explanation receives.
 *
 * Only counts and simple measures leave this module: no names, nicknames,
 * ages, IDs, dates, item contents or chosen answers. The numbers here are
 * also the ONLY numbers the AI may use (see the anti-invention check in
 * domainExplain.js).
 *
 * The data describes how the child answered. It never changes an indicator
 * or the reliability flag: those come from the rule-based classification.
 */

import thresholds from './provisionalThresholds.js';

const DOMAINS = ['literacy', 'numeracy', 'attention'];

function isNumber(value) {
  return typeof value === 'number' && Number.isFinite(value) && value >= 0;
}

/** Milliseconds to seconds with one decimal (2650 -> 2.7). */
function seconds(ms) {
  return Math.round(ms / 100) / 10;
}

function mean(values) {
  return values.reduce((sum, v) => sum + v, 0) / values.length;
}

function median(values) {
  const sorted = [...values].sort((a, b) => a - b);
  const mid = Math.floor(sorted.length / 2);
  return sorted.length % 2 === 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
}

/** The newest result per domain (results without a date count as oldest). */
function newestByDomain(results) {
  const newest = {};
  for (const result of results) {
    if (!result || typeof result !== 'object' || !DOMAINS.includes(result.domain)) {
      continue;
    }
    const current = newest[result.domain];
    const date = typeof result.createdAt === 'string' ? result.createdAt : '';
    const currentDate = current && typeof current.createdAt === 'string' ? current.createdAt : '';
    if (!current || date > currentDate) {
      newest[result.domain] = result;
    }
  }
  return newest;
}

function objects(list) {
  return Array.isArray(list) ? list.filter((x) => x && typeof x === 'object') : [];
}

/** Literacy and numeracy with the tap-target trial detail. */
function questionDetail(result) {
  const trials = objects(result.trials);
  const scored = trials.filter((t) => t.kind === 'scored');
  const answered = scored.filter((t) => typeof t.chosen === 'string');
  const times = answered.map((t) => t.responseTimeMs).filter(isNumber);
  const correct = answered.filter((t) => t.correct === true).length;

  const pairs = {};
  for (const t of trials) {
    if (t.kind === 'scored' || t.kind === 'repeat') {
      const key = `${t.round}|${t.item}`;
      (pairs[key] = pairs[key] || {})[t.kind] = t;
    }
  }
  let repeatedPairs = 0;
  let different = 0;
  for (const pair of Object.values(pairs)) {
    if (!pair.repeat) continue;
    repeatedPairs++;
    const first = pair.scored && pair.scored.chosen;
    const second = pair.repeat.chosen;
    if (typeof first === 'string' && typeof second === 'string' && first !== second) {
      different++;
    }
  }

  const out = {
    itemsScored: scored.length,
    correctAnswers: correct,
    incorrectAnswers: answered.length - correct,
    skipped: scored.length - answered.length,
    slowAnswers: times.filter((ms) => ms >= thresholds.slowAnswerMs).length,
    slowAnswerSeconds: thresholds.slowAnswerMs / 1000,
  };
  if (isNumber(result.inactivityCount)) out.longPauses = result.inactivityCount;
  if (times.length > 0) {
    out.averageSeconds = seconds(mean(times));
    out.medianSeconds = seconds(median(times));
  }
  out.answersBeforePromptEnded = trials.filter(
    (t) => t.kind !== 'practice' && typeof t.chosen === 'string' && t.early === true,
  ).length;
  out.repeatedPairs = repeatedPairs;
  out.repeatedPairsAnsweredDifferently = different;
  return out;
}

/** Go/no-go with the trial detail (go_no_go_v1). */
function goNoGoDetail(result) {
  const trials = objects(result.trials);
  const stars = trials.filter((t) => t.picture === 'star');
  const others = trials.filter((t) => t.picture === 'moon' || t.picture === 'cloud');
  const hitTimes = (list) =>
    list.filter((t) => t.picture === 'star' && t.tapped === true && isNumber(t.reactionTimeMs))
      .map((t) => t.reactionTimeMs);
  const hits = hitTimes(trials);
  const half = Math.floor(trials.length / 2);
  const firstHalf = hitTimes(trials.slice(0, half));
  const secondHalf = hitTimes(trials.slice(half));

  const out = {
    starsShown: stars.length,
    starsTapped: stars.filter((t) => t.tapped === true).length,
    starsMissed: stars.filter((t) => t.tapped !== true).length,
    moonsAndCloudsShown: others.length,
    moonsAndCloudsTapped: others.filter((t) => t.tapped === true).length,
    // Counted on ANY picture (stars, moons and clouds together).
    fastTapsOnAnyPicture: trials.filter(
      (t) => t.tapped === true && isNumber(t.reactionTimeMs) && t.reactionTimeMs < thresholds.goNoGoFastTapMs,
    ).length,
    fastTapLimitSeconds: thresholds.goNoGoFastTapMs / 1000,
  };
  if (isNumber(result.inactivityCount)) out.longPauses = result.inactivityCount;
  if (hits.length > 0) {
    out.averageSeconds = seconds(mean(hits));
    out.medianSeconds = seconds(median(hits));
  }
  if (firstHalf.length > 0) out.firstHalfAverageSeconds = seconds(mean(firstHalf));
  if (secondHalf.length > 0) out.secondHalfAverageSeconds = seconds(mean(secondHalf));
  return out;
}

/** Older go/no-go results (totals only): derived from the design counts. */
function goNoGoTotals(result) {
  const out = {};
  if (result.totalQuestions === thresholds.goNoGoScoredTrials && isNumber(result.missedPrompts)
      && isNumber(result.incorrectAnswers)) {
    out.starsShown = thresholds.goNoGoStarTrials;
    out.starsTapped = thresholds.goNoGoStarTrials - result.missedPrompts;
    out.starsMissed = result.missedPrompts;
    out.moonsAndCloudsShown = thresholds.goNoGoNoGoTrials;
    out.moonsAndCloudsTapped = result.incorrectAnswers;
  }
  if (isNumber(result.inactivityCount)) out.longPauses = result.inactivityCount;
  if (isNumber(result.averageResponseTimeMs) && result.averageResponseTimeMs > 0) {
    out.averageSeconds = seconds(result.averageResponseTimeMs);
  }
  return out;
}

/** Older question results (totals only). */
function questionTotals(result) {
  const out = {};
  const {totalQuestions: total, correctAnswers: correct, incorrectAnswers: incorrect} = result;
  if (isNumber(total) && isNumber(correct) && isNumber(incorrect) && correct + incorrect <= total) {
    out.itemsScored = total;
    out.correctAnswers = correct;
    out.incorrectAnswers = incorrect;
    out.skipped = total - correct - incorrect;
  }
  if (isNumber(result.inactivityCount)) out.longPauses = result.inactivityCount;
  if (isNumber(result.averageResponseTimeMs) && result.averageResponseTimeMs > 0) {
    out.averageSeconds = seconds(result.averageResponseTimeMs);
  }
  return out;
}

function detailFor(result) {
  if (result.gameDesign === 'go_no_go_v1' && Array.isArray(result.trials)) return goNoGoDetail(result);
  if (result.gameDesign === 'tap_target_v1' && Array.isArray(result.trials)) return questionDetail(result);
  if (result.gameType === 'go_no_go') return goNoGoTotals(result);
  return questionTotals(result);
}

/**
 * @param facts the parsed classification ({overall, reliability, domains})
 * @param gameResults the session's stored gameResults (plain values)
 */
export function buildDomainData(facts, gameResults) {
  const newest = newestByDomain(Array.isArray(gameResults) ? gameResults : []);
  const out = {reliability: facts.reliability, overall: facts.overall};
  for (const domain of DOMAINS) {
    const result = newest[domain];
    const indicator = facts.domains[domain];
    out[domain] = result
      ? {indicator, completed: result.completed === true, ...detailFor(result)}
      : {indicator, completed: false};
  }
  return out;
}

/** Every number in one domain's data (the numbers the AI may use for it). */
export function numbersIn(domainData) {
  return new Set(Object.values(domainData).filter((v) => typeof v === 'number'));
}
