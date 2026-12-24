/**
 * Meekz per-domain explanation: model comparison. DEVELOPMENT ONLY: it is
 * never deployed (wrangler bundles only what src/index.js imports) and never
 * touches Firebase.
 *
 * It sends 12 test cases (4 scenarios x 3 languages) to each OpenRouter model
 * you name, using the SAME prompt, the SAME 6 second limit, the SAME request
 * settings (data_collection: deny) and the SAME 9 checks as the Worker, then
 * reports pass counts per scenario and language, which check failed for each
 * failure, and the median time. The data is made up: no child's data is used.
 *
 * Usage (from the meekz_flutter folder):
 *   node explanation_worker/tools/compareDomainExplanations.js <model> [<model> ...] [--out report.md] [--reasoning <effort>]
 *
 * Requests use the Worker's domain call (callDomainModel: max_tokens 1200,
 * reasoning effort "low"). --reasoning tries another effort for a test run
 * only; the Worker itself is not changed by it.
 *
 * Token use (added 22 Dec 2026): for every case the report also lists the
 * thinking (reasoning) tokens, answer tokens, total tokens, OpenRouter's
 * finish_reason and the time, to find out why answers were cut off. These
 * are numbers only, read from OpenRouter's "usage" block; callOpenRouter
 * itself is unchanged (the tool only listens to its answer).
 *
 * API key: read from the OPENROUTER_API_KEY environment variable, or from
 * functions/.secret.local (git-ignored, containing OPENROUTER_API_KEY=...).
 * The key is never printed or saved.
 */

import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath, pathToFileURL} from 'node:url';

import {AI_TIMEOUT_MS} from '../src/explain.js';
import {
  DOMAIN_MAX_TOKENS,
  DOMAIN_REASONING,
  buildDomainMessages,
  callDomainModel,
  validateDomainExplanation,
} from '../src/domainExplain.js';

// Efforts OpenRouter lists for the two candidate models (22 Dec 2026).
const EFFORTS = ['none', 'low', 'medium', 'high', 'xhigh', 'max'];

const LANGUAGES = ['en', 'ms', 'zh'];
const MAX_MODELS = 4;
const HERE = path.dirname(fileURLToPath(import.meta.url));

const FULL_LOW_LITERACY = {
  indicator: 'low', completed: true, itemsScored: 30, correctAnswers: 28, incorrectAnswers: 1, skipped: 1,
  slowAnswers: 2, slowAnswerSeconds: 5, longPauses: 0, averageSeconds: 2.3, medianSeconds: 2.1,
  answersBeforePromptEnded: 0, repeatedPairs: 6, repeatedPairsAnsweredDifferently: 0,
};
const FULL_LOW_NUMERACY = {
  indicator: 'low', completed: true, itemsScored: 30, correctAnswers: 27, incorrectAnswers: 2, skipped: 1,
  slowAnswers: 3, slowAnswerSeconds: 5, longPauses: 0, averageSeconds: 2.8, medianSeconds: 2.5,
  answersBeforePromptEnded: 1, repeatedPairs: 6, repeatedPairsAnsweredDifferently: 1,
};

export const SCENARIOS = [
  {
    name: 'all_low',
    data: {
      reliability: 'valid', overall: 'low',
      literacy: FULL_LOW_LITERACY,
      numeracy: FULL_LOW_NUMERACY,
      attention: {
        indicator: 'low', completed: true, starsShown: 21, starsTapped: 20, starsMissed: 1,
        moonsAndCloudsShown: 9, moonsAndCloudsTapped: 1, fastTapsOnAnyPicture: 0, fastTapLimitSeconds: 0.2,
        longPauses: 0, averageSeconds: 0.6, medianSeconds: 0.6, firstHalfAverageSeconds: 0.6,
        secondHalfAverageSeconds: 0.6,
      },
    },
  },
  {
    name: 'moderate_attention',
    data: {
      reliability: 'caution', overall: 'moderate',
      literacy: FULL_LOW_LITERACY,
      numeracy: FULL_LOW_NUMERACY,
      attention: {
        indicator: 'moderate', completed: true, starsShown: 21, starsTapped: 17, starsMissed: 4,
        moonsAndCloudsShown: 9, moonsAndCloudsTapped: 4, fastTapsOnAnyPicture: 3, fastTapLimitSeconds: 0.2,
        longPauses: 1, averageSeconds: 0.6, medianSeconds: 0.5, firstHalfAverageSeconds: 0.5,
        secondHalfAverageSeconds: 0.7,
      },
    },
  },
  {
    name: 'ended_early',
    data: {
      reliability: 'caution', overall: 'moderate',
      literacy: {
        indicator: 'moderate', completed: true, itemsScored: 30, correctAnswers: 20, incorrectAnswers: 7, skipped: 3,
        slowAnswers: 6, slowAnswerSeconds: 5, longPauses: 1, averageSeconds: 3.9, medianSeconds: 3.4,
        answersBeforePromptEnded: 2, repeatedPairs: 6, repeatedPairsAnsweredDifferently: 2,
      },
      numeracy: {indicator: 'inconclusive', completed: false},
      attention: {indicator: 'inconclusive', completed: false},
    },
  },
  {
    name: 'invalid_nothing_usable',
    data: {
      reliability: 'invalid', overall: 'inconclusive',
      literacy: {indicator: 'inconclusive', completed: false},
      numeracy: {indicator: 'inconclusive', completed: false},
      attention: {indicator: 'inconclusive', completed: false},
    },
  },
];

export function buildCases() {
  const cases = [];
  for (const scenario of SCENARIOS) {
    for (const language of LANGUAGES) {
      cases.push({
        id: `${scenario.name}-${language}`,
        scenario: scenario.name,
        language,
        data: scenario.data,
        messages: buildDomainMessages(scenario.data, language),
      });
    }
  }
  return cases;
}

/** Reads the key from the environment, then from the git-ignored local file. */
export function loadApiKey({env = process.env, secretFile} = {}) {
  const fromEnv = (env.OPENROUTER_API_KEY || '').trim();
  if (fromEnv) return fromEnv;
  const file = secretFile || path.join(HERE, '..', '..', 'functions', '.secret.local');
  try {
    for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
      const match = line.match(/^\s*OPENROUTER_API_KEY\s*=\s*(.*)\s*$/);
      if (match) return match[1].trim().replace(/^["']|["']$/g, '');
    }
  } catch {
    // No local file: fall through.
  }
  return '';
}

/** Token counts from OpenRouter's answer; a missing number stays null. */
export function readTokens(json) {
  const usage = (json && json.usage) || {};
  const choice = json && json.choices && json.choices[0];
  const number = (value) => (Number.isFinite(value) ? value : null);
  const completion = number(usage.completion_tokens);
  const details = usage.completion_tokens_details || {};
  const thinking = number(details.reasoning_tokens);
  return {
    thinking,
    answer: completion !== null && thinking !== null ? completion - thinking : null,
    completion,
    prompt: number(usage.prompt_tokens),
    total: number(usage.total_tokens),
    finishReason: (choice && typeof choice.finish_reason === 'string') ? choice.finish_reason : null,
  };
}

/**
 * Wraps fetch so the tool can read the token counts of OpenRouter's answer
 * while callOpenRouter reads the answer as usual. Nothing is changed.
 */
function listeningFetch(fetchImpl, onAnswer) {
  return async (url, init) => {
    const response = await fetchImpl(url, init);
    if (!response.ok) return response;
    const json = await response.json();
    onAnswer(json);
    return {ok: response.ok, status: response.status, json: async () => json};
  };
}

/** One case against one model, exactly as the Worker would run it. */
export async function runCase({model, apiKey, testCase, fetchImpl = fetch, timeoutMs = AI_TIMEOUT_MS, reasoning = DOMAIN_REASONING}) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  const startedAt = Date.now();
  let raw = '';
  let tokens = null;
  const listening = listeningFetch(fetchImpl, (json) => { tokens = readTokens(json); });
  try {
    raw = await callDomainModel({apiKey, model, messages: testCase.messages, signal: controller.signal, fetchImpl: listening, reasoning});
    const checked = validateDomainExplanation(raw, testCase.data, testCase.language);
    return {
      ok: checked.ok,
      reason: checked.ok ? null : checked.reason,
      domain: checked.ok ? null : checked.domain || null,
      latencyMs: Date.now() - startedAt,
      sections: checked.ok ? checked.sections : null,
      raw: checked.ok ? null : String(raw).slice(0, 1200),
      tokens,
    };
  } catch (error) {
    let reason = 'request_failed';
    if (error && error.name === 'AbortError') reason = 'timeout';
    else if (error && /cut off/.test(error.message || '')) reason = 'cut_off';
    return {ok: false, reason, domain: null, latencyMs: Date.now() - startedAt, sections: null,
      raw: error && error.message ? error.message.slice(0, 200) : null, tokens};
  } finally {
    clearTimeout(timer);
  }
}

function median(values) {
  if (values.length === 0) return null;
  const sorted = [...values].sort((a, b) => a - b);
  const mid = Math.floor(sorted.length / 2);
  return sorted.length % 2 ? sorted[mid] : Math.round((sorted[mid - 1] + sorted[mid]) / 2);
}

function countBy(results, key) {
  const out = {};
  for (const r of results) {
    const [pass, total] = (out[r[key]] || '0/0').split('/').map(Number);
    out[r[key]] = `${pass + (r.ok ? 1 : 0)}/${total + 1}`;
  }
  return out;
}

/** The three sections of an answer: the checked ones, or the raw JSON if it parses. */
function answerSections(result) {
  if (result.sections) return result.sections;
  if (typeof result.raw !== 'string') return null;
  try {
    const parsed = JSON.parse(result.raw.trim().replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/, ''));
    if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
      const values = Object.values(parsed);
      if (values.length > 0 && values.every((v) => typeof v === 'string')) return parsed;
    }
  } catch {
    // Not JSON (for example a timeout message): no length.
  }
  return null;
}

/** Total answer length: words (en, ms) or characters without spaces (zh). */
function answerSize(result) {
  const sections = answerSections(result);
  if (!sections) return null;
  const values = Object.values(sections);
  if (result.language === 'zh') return values.join('').replace(/\s/g, '').length;
  return values.join(' ').split(/\s+/).filter(Boolean).length;
}

function largest(values) {
  const found = values.filter((v) => v !== null);
  return found.length ? Math.max(...found) : null;
}

export function summarise(run) {
  const results = run.results;
  return {
    model: run.model,
    passed: results.filter((r) => r.ok).length,
    total: results.length,
    medianMs: median(results.map((r) => r.latencyMs)),
    slowestMs: largest(results.map((r) => r.latencyMs)),
    longestWords: largest(results.filter((r) => r.language !== 'zh').map(answerSize)),
    longestZhChars: largest(results.filter((r) => r.language === 'zh').map(answerSize)),
    byScenario: countBy(results, 'scenario'),
    byLanguage: countBy(results, 'language'),
    failures: results.filter((r) => !r.ok)
      .map((r) => ({scenario: r.scenario, language: r.language, reason: r.reason, domain: r.domain})),
  };
}

/** Token use per case: numbers and finish reasons only (no text, no key). */
export function formatTokenTable(runs) {
  const show = (value) => (value === null || value === undefined ? '-' : String(value));
  const lines = [
    '| Model | Case | Thinking tokens | Answer tokens | Completion total | Total incl. prompt | finish_reason | Time |',
    '|---|---|---|---|---|---|---|---|',
  ];
  for (const run of runs) {
    for (const r of run.results) {
      const t = r.tokens || {};
      lines.push(`| ${run.model} | ${r.scenario}-${r.language} | ${show(t.thinking)} | ${show(t.answer)} | `
        + `${show(t.completion)} | ${show(t.total)} | ${show(t.finishReason)} | ${r.latencyMs} ms |`);
    }
  }
  return lines.join('\n');
}

function tokenLine(tokens) {
  if (!tokens) return 'tokens: - (no answer received)';
  const show = (value) => (value === null ? '?' : value);
  return `tokens: thinking ${show(tokens.thinking)}, answer ${show(tokens.answer)}, `
    + `total ${show(tokens.completion)}, finish ${show(tokens.finishReason)}`;
}

export function formatReport(runs, {reasoning = DOMAIN_REASONING} = {}) {
  const lines = [
    '# Per-domain explanation: model comparison',
    '',
    `Run: ${new Date().toISOString()}. 4 made-up scenarios x 3 languages per model, with the Worker's prompt, `
      + `6 s limit, data_collection: deny and all 9 checks (none loosened). `
      + `Request: max_tokens ${DOMAIN_MAX_TOKENS}, reasoning effort "${reasoning.effort}".`,
    '',
    'Longest answer = all three sections together (checks: under 120 words; Chinese under 240 characters).',
    '',
    '| Model | Passed | Median time | Slowest time | Longest answer (en/ms) | Longest answer (zh) |',
    '|---|---|---|---|---|---|',
  ];
  const summaries = runs.map(summarise);
  const show = (value, unit) => (value === null || value === undefined ? '-' : `${value} ${unit}`);
  for (const s of summaries) {
    lines.push(`| ${s.model} | ${s.passed}/${s.total} | ${show(s.medianMs, 'ms')} | ${show(s.slowestMs, 'ms')} | `
      + `${show(s.longestWords, 'words')} | ${show(s.longestZhChars, 'characters')} |`);
  }
  for (const s of summaries) {
    lines.push('', `## ${s.model}`, '', '| Scenario | Passed |', '|---|---|');
    for (const [k, v] of Object.entries(s.byScenario)) lines.push(`| ${k} | ${v} |`);
    lines.push('', '| Language | Passed |', '|---|---|');
    for (const [k, v] of Object.entries(s.byLanguage)) lines.push(`| ${k} | ${v} |`);
    lines.push('', s.failures.length ? '| Failed case | Check | Section |' : 'No failures.');
    if (s.failures.length) {
      lines.push('|---|---|---|');
      for (const f of s.failures) lines.push(`| ${f.scenario}-${f.language} | ${f.reason} | ${f.domain || '-'} |`);
    }
  }
  lines.push('', '## Token use', '',
    'Thinking = reasoning tokens reported by OpenRouter; answer = completion minus thinking; '
      + 'completion total is what counts towards max_tokens; "-" means OpenRouter did not report it '
      + '(or no answer arrived, for example after the 6 s limit).', '',
    formatTokenTable(runs));
  lines.push('', '## Outputs', '');
  for (const run of runs) {
    for (const r of run.results) {
      lines.push(`### ${run.model} · ${r.scenario}-${r.language} · ${r.ok ? 'PASS' : `FAIL (${r.reason}${r.domain ? `, ${r.domain}` : ''})`} · ${r.latencyMs} ms`, '');
      if (r.sections) {
        for (const [domain, text] of Object.entries(r.sections)) lines.push(`- **${domain}:** ${text}`);
      } else {
        lines.push('```', r.raw || '(no text)', '```');
      }
      lines.push('');
    }
  }
  return lines.join('\n');
}

export function parseArgs(argv) {
  const models = [];
  let out = null;
  let reasoning = DOMAIN_REASONING;
  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === '--out') {
      out = argv[++i];
    } else if (argv[i] === '--reasoning') {
      const effort = argv[++i];
      if (!EFFORTS.includes(effort)) throw new Error(`--reasoning effort must be one of: ${EFFORTS.join(', ')}`);
      reasoning = {effort};
    } else {
      models.push(argv[i]);
    }
  }
  return {models, out, reasoning};
}

async function main() {
  let parsed;
  try {
    parsed = parseArgs(process.argv.slice(2));
  } catch (error) {
    console.log(error.message);
    process.exitCode = 1;
    return;
  }
  const {models, out, reasoning} = parsed;
  if (models.length === 0 || models.length > MAX_MODELS) {
    console.log(`Name 1 to ${MAX_MODELS} OpenRouter models, for example:`);
    console.log('  node explanation_worker/tools/compareDomainExplanations.js openai/gpt-6-luna anthropic/claude-haiku-5.5 --out report.md');
    process.exitCode = 1;
    return;
  }
  const apiKey = loadApiKey();
  if (!apiKey) {
    console.log('No OpenRouter key found. Either:');
    console.log('  - set OPENROUTER_API_KEY in this window only, or');
    console.log('  - create functions/.secret.local containing the line: OPENROUTER_API_KEY=your-key');
    process.exitCode = 1;
    return;
  }
  const cases = buildCases();
  const runs = [];
  for (const model of models) {
    const results = [];
    for (const testCase of cases) {
      const result = await runCase({model, apiKey, testCase, reasoning});
      results.push({scenario: testCase.scenario, language: testCase.language, ...result});
      console.log(`${model} ${testCase.id}: ${result.ok ? 'PASS' : `FAIL ${result.reason}${result.domain ? ` (${result.domain})` : ''}`} ${result.latencyMs} ms; ${tokenLine(result.tokens)}`);
    }
    runs.push({model, results});
  }
  for (const s of runs.map(summarise)) {
    console.log(`\n${s.model}: ${s.passed}/${s.total} passed, median ${s.medianMs} ms, slowest ${s.slowestMs} ms, `
      + `longest ${s.longestWords ?? '-'} words (en/ms), ${s.longestZhChars ?? '-'} characters (zh)`);
    console.log(`  by scenario: ${JSON.stringify(s.byScenario)}`);
    console.log(`  by language: ${JSON.stringify(s.byLanguage)}`);
  }
  if (out) {
    fs.writeFileSync(out, formatReport(runs, {reasoning}), 'utf8');
    console.log(`\nReport written to ${out}`);
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main();
}
