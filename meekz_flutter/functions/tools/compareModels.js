'use strict';

/**
 * Meekz model comparison tool. DEVELOPMENT ONLY: it is never deployed
 * (firebase.json ignores the tools folder) and never touches Firebase.
 *
 * It sends 12 test cases (4 scenarios x 3 languages) to each OpenRouter model
 * you name, using the SAME prompt, the SAME time limit and the SAME checks as
 * the real generateExplanation function, then prints a comparison table.
 *
 * Usage (from the meekz_flutter folder):
 *   node functions/tools/compareModels.js <model-id> [<model-id> ...] [--out report.md]
 *
 * API key: read from the OPENROUTER_API_KEY environment variable, or from
 * functions/.secret.local (a git-ignored file containing OPENROUTER_API_KEY=...).
 * The key is never printed or saved.
 */

const fs = require('fs');
const path = require('path');

const {_testing: core} = require('../index');

const {buildMessages, validateAiText, callOpenRouter, AI_TIMEOUT_MS} = core;

const LANGUAGES = ['en', 'ms', 'zh'];
const MAX_MODELS = 4;

// Sample results. Inconclusive/invalid results never reach the AI in the real
// function, so they are not tested here.
const SCENARIOS = [
  {
    name: 'low',
    facts: {
      overall: 'low',
      reliability: 'valid',
      domains: {literacy: 'low', numeracy: 'low', attention: 'low'},
      observations: [],
    },
  },
  {
    name: 'moderate',
    facts: {
      overall: 'moderate',
      reliability: 'valid',
      domains: {literacy: 'moderate', numeracy: 'low', attention: 'moderate'},
      observations: ['Answer accuracy in at least one activity was moderate.'],
    },
  },
  {
    name: 'high',
    facts: {
      overall: 'high',
      reliability: 'valid',
      domains: {literacy: 'high', numeracy: 'moderate', attention: 'high'},
      observations: [
        'Answer accuracy in at least one activity was very low.',
        'Several prompts were missed.',
      ],
    },
  },
  {
    name: 'caution',
    facts: {
      overall: 'moderate',
      reliability: 'caution',
      domains: {literacy: 'moderate', numeracy: 'moderate', attention: 'low'},
      observations: [
        'Some answers looked rushed or random, which can reduce reliability.',
        'There were long pauses during the activities.',
      ],
    },
  },
];

function buildCases() {
  const cases = [];
  for (const scenario of SCENARIOS) {
    for (const language of LANGUAGES) {
      cases.push({
        id: `${scenario.name}-${language}`,
        scenario: scenario.name,
        language,
        messages: buildMessages(scenario.facts, language),
      });
    }
  }
  return cases;
}

/** Reads the key from the environment, then from a local secret file. */
function loadApiKey({env = process.env, secretFile} = {}) {
  const fromEnv = (env.OPENROUTER_API_KEY || '').trim();
  if (fromEnv) {
    return fromEnv;
  }
  const file = secretFile || path.join(__dirname, '..', '.secret.local');
  try {
    const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/);
    for (const line of lines) {
      const match = line.match(/^\s*OPENROUTER_API_KEY\s*=\s*(.*)\s*$/);
      if (match) {
        return match[1].trim().replace(/^["']|["']$/g, '');
      }
    }
  } catch (error) {
    // No local file: fall through.
  }
  return '';
}

async function runCase({model, apiKey, testCase, fetchImpl, timeoutMs}) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  const startedAt = Date.now();
  try {
    const raw = await callOpenRouter({
      apiKey,
      model,
      messages: testCase.messages,
      signal: controller.signal,
      fetchImpl,
    });
    const checked = validateAiText(raw, testCase.language);
    return {
      ok: checked.ok,
      reason: checked.ok ? null : `rejected_${checked.reason}`,
      latencyMs: Date.now() - startedAt,
      text: checked.ok ? checked.text : String(raw).slice(0, 400),
    };
  } catch (error) {
    let detail = String((error && error.message) || error);
    if (apiKey) {
      detail = detail.split(apiKey).join('***');
    }
    return {
      ok: false,
      reason: error && error.name === 'AbortError' ? 'timeout' : 'request_failed',
      detail,
      latencyMs: Date.now() - startedAt,
      text: '',
    };
  } finally {
    clearTimeout(timer);
  }
}

async function runComparison({
  models,
  apiKey,
  fetchImpl = fetch,
  timeoutMs = AI_TIMEOUT_MS,
  onProgress = () => {},
}) {
  const cases = buildCases();
  const runs = [];
  for (const model of models) {
    const results = [];
    for (const testCase of cases) {
      const result = await runCase({model, apiKey, testCase, fetchImpl, timeoutMs});
      results.push({...result, id: testCase.id, scenario: testCase.scenario, language: testCase.language});
      onProgress(result.ok);
    }
    runs.push({model, results});
  }
  return runs;
}

function median(values) {
  if (values.length === 0) {
    return null;
  }
  const sorted = [...values].sort((a, b) => a - b);
  const mid = Math.floor(sorted.length / 2);
  return sorted.length % 2 ? sorted[mid] : Math.round((sorted[mid - 1] + sorted[mid]) / 2);
}

function summarise(run) {
  const total = run.results.length;
  const passed = run.results.filter((r) => r.ok).length;
  const byLanguage = {};
  for (const language of LANGUAGES) {
    const inLanguage = run.results.filter((r) => r.language === language);
    byLanguage[language] = {
      passed: inLanguage.filter((r) => r.ok).length,
      total: inLanguage.length,
    };
  }
  const reasons = {};
  for (const r of run.results.filter((x) => !x.ok)) {
    reasons[r.reason] = (reasons[r.reason] || 0) + 1;
  }
  const latencies = run.results.filter((r) => r.ok).map((r) => r.latencyMs);
  return {
    model: run.model,
    total,
    passed,
    byLanguage,
    reasons,
    medianMs: median(latencies),
    slowestMs: latencies.length ? Math.max(...latencies) : null,
  };
}

function formatReport(runs) {
  const lines = [];
  lines.push('# Meekz model comparison');
  lines.push('');
  lines.push(
    `Each model answered ${runs[0] ? runs[0].results.length : 0} test cases ` +
      `(4 scenarios x 3 languages) with the production prompt and a ${AI_TIMEOUT_MS / 1000}s limit.`
  );
  lines.push('A case passes only if the answer is in the right language, a sensible length,');
  lines.push('plain text, and passes the safety filter.');
  lines.push('');
  lines.push('| Model | Passed | en | ms | zh | Median ms | Slowest ms | Failures |');
  lines.push('|---|---|---|---|---|---|---|---|');
  const summaries = runs.map(summarise);
  for (const s of summaries) {
    const failures = Object.entries(s.reasons)
      .map(([reason, count]) => `${reason} x${count}`)
      .join(', ') || 'none';
    lines.push(
      `| ${s.model} | ${s.passed}/${s.total} | ${s.byLanguage.en.passed}/${s.byLanguage.en.total} ` +
        `| ${s.byLanguage.ms.passed}/${s.byLanguage.ms.total} | ${s.byLanguage.zh.passed}/${s.byLanguage.zh.total} ` +
        `| ${s.medianMs === null ? '-' : s.medianMs} | ${s.slowestMs === null ? '-' : s.slowestMs} | ${failures} |`
    );
  }

  for (const run of runs) {
    const s = summarise(run);
    lines.push('');
    lines.push(`## ${run.model}`);
    const requestFailures = run.results.filter((r) => r.reason === 'request_failed');
    if (requestFailures.length > 0) {
      lines.push('');
      lines.push(`Request errors (${requestFailures.length}): ${[...new Set(requestFailures.map((r) => r.detail))].join('; ')}`);
      if (requestFailures.some((r) => /HTTP 404/.test(r.detail))) {
        lines.push(
          'Hint: HTTP 404 often means no provider for this model satisfies the privacy setting ' +
            '(data_collection: deny) that the real function also uses. Such a model cannot be used as is.'
        );
      }
    }
    lines.push('');
    lines.push('Samples to read (a fluent reader should judge the Malay and Mandarin ones):');
    for (const r of run.results.filter((x) => x.scenario === 'moderate' || x.scenario === 'caution')) {
      const tag = r.ok ? 'PASS' : `FAIL ${r.reason}`;
      lines.push('');
      lines.push(`- **${r.id}** [${tag}, ${r.latencyMs} ms]`);
      if (r.text) {
        lines.push(`  ${r.text}`);
      }
    }
    const failedCases = run.results.filter((x) => !x.ok);
    if (failedCases.length > 0) {
      lines.push('');
      lines.push('Failed cases:');
      for (const r of failedCases) {
        const detail = r.detail ? ` (${r.detail})` : '';
        const snippet = r.text ? ` | ${r.text.replace(/\s+/g, ' ').slice(0, 160)}` : '';
        lines.push(`- ${r.id}: ${r.reason}${detail}${snippet}`);
      }
    }
    if (s.passed === 0) {
      lines.push('');
      lines.push('No case passed for this model.');
    }
  }
  lines.push('');
  return lines.join('\n');
}

function parseArgs(argv) {
  const models = [];
  let out = null;
  for (let i = 0; i < argv.length; i += 1) {
    if (argv[i] === '--out') {
      out = argv[i + 1] || null;
      i += 1;
    } else if (!argv[i].startsWith('--')) {
      models.push(argv[i]);
    }
  }
  return {models, out};
}

async function main() {
  const {models, out} = parseArgs(process.argv.slice(2));
  if (models.length === 0) {
    console.log('Usage: node functions/tools/compareModels.js <model-id> [<model-id> ...] [--out report.md]');
    console.log('Example model id format: vendor/model-name (copy it from https://openrouter.ai/models)');
    process.exitCode = 1;
    return;
  }
  if (models.length > MAX_MODELS) {
    console.log(`Please compare at most ${MAX_MODELS} models at a time (you gave ${models.length}).`);
    process.exitCode = 1;
    return;
  }
  const apiKey = loadApiKey();
  if (!apiKey) {
    console.log('No API key found. Provide it in one of these ways (never paste it into chat or commit it):');
    console.log('  - set the OPENROUTER_API_KEY environment variable, or');
    console.log('  - create functions/.secret.local containing the line: OPENROUTER_API_KEY=your-key');
    process.exitCode = 1;
    return;
  }

  const total = models.length * buildCases().length;
  console.log(`Running ${total} requests (${models.length} model(s) x 12 cases). "." = passed, "x" = failed.`);
  const runs = await runComparison({
    models,
    apiKey,
    onProgress: (ok) => process.stdout.write(ok ? '.' : 'x'),
  });
  console.log('\n');
  const report = formatReport(runs);
  console.log(report);
  if (out) {
    fs.writeFileSync(out, report, 'utf8');
    console.log(`Report saved to ${out}`);
  }
}

module.exports = {
  SCENARIOS,
  buildCases,
  loadApiKey,
  runComparison,
  summarise,
  formatReport,
  parseArgs,
  median,
};

if (require.main === module) {
  main().catch((error) => {
    console.error('Comparison failed:', error && error.message);
    process.exitCode = 1;
  });
}
