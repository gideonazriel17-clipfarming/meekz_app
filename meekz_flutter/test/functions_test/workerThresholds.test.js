'use strict';

/**
 * The Worker cannot read Dart, so it keeps a copy of the provisional
 * thresholds and go/no-go design counts it needs
 * (explanation_worker/src/provisionalThresholds.js). The Dart files are the
 * originals. These tests read the Dart source and fail if a copy differs.
 */

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const LIB = path.join(__dirname, '..', '..', 'lib', 'game_content');

function dartConst(file, name) {
  const source = fs.readFileSync(path.join(LIB, file), 'utf8');
  const match = new RegExp(`static const (?:int|double) ${name} = ([0-9.]+);`).exec(source);
  assert.ok(match, `${name} not found in ${file}`);
  return Number(match[1]);
}

let copy;
test.before(async () => {
  copy = (await import('../../explanation_worker/src/provisionalThresholds.js')).default;
});

test('slow answer threshold matches the Dart original', () => {
  assert.equal(copy.slowAnswerMs, dartConst('provisional_thresholds.dart', 'slowAnswerMs'));
  assert.equal(copy.slowAnswerMs, 5000);
});

test('too-fast tap threshold matches the Dart original', () => {
  assert.equal(copy.goNoGoFastTapMs, dartConst('provisional_thresholds.dart', 'goNoGoFastTapMs'));
});

test('go/no-go design counts match the Dart original', () => {
  assert.equal(copy.goNoGoStarTrials, dartConst('go_no_go.dart', 'starTrials'));
  assert.equal(
    copy.goNoGoNoGoTrials,
    dartConst('go_no_go.dart', 'moonTrials') + dartConst('go_no_go.dart', 'cloudTrials'),
  );
  assert.equal(copy.goNoGoScoredTrials, dartConst('go_no_go.dart', 'scoredTrials'));
});

test('the copy is frozen, so nothing can change it while running', () => {
  assert.ok(Object.isFrozen(copy));
});
