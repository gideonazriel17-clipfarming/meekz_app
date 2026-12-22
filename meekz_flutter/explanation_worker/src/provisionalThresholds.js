/**
 * PROVISIONAL THRESHOLDS — NOT VALIDATED.
 *
 * A copy, for the Worker, of values whose originals live in the Dart app:
 *   lib/game_content/provisional_thresholds.dart (slowAnswerMs, goNoGoFastTapMs)
 *   lib/game_content/go_no_go.dart (the go/no-go design counts)
 * test/functions_test/workerThresholds.test.js reads the Dart files and fails
 * if any value here differs. Change the Dart original first, then this copy.
 *
 * None of these numbers has been calibrated or validated against children's
 * data, clinical judgement or teacher ratings. Here they only describe how a
 * child answered, for the AI explanation; they never change an indicator or
 * the reliability flag.
 */
const provisionalThresholds = Object.freeze({
  /** An answered item taking at least this long is a "slow answer". */
  slowAnswerMs: 5000,
  /** A go/no-go tap faster than this (strictly less) is "too fast". */
  goNoGoFastTapMs: 200,
  /** Go/no-go design: scored stars (go) and moons + clouds (no-go). */
  goNoGoStarTrials: 21,
  goNoGoNoGoTrials: 9,
  goNoGoScoredTrials: 30,
});

export default provisionalThresholds;
