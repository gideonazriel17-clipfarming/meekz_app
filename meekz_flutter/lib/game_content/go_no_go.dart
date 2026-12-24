import 'dart:math';

import 'provisional_thresholds.dart';

/// Go/no-go task for the attention-related task-behaviour domain.
///
/// The child taps when a star appears (go) and does not tap for a moon or a
/// cloud (no-go). This file is pure logic: the trial order, scoring, the
/// mapping onto the existing gameResults fields, and the provisional
/// random-response flag. The screen that runs it is
/// `lib/screens/game/go_no_go_game.dart`.

enum GoNoGoStimulus {
  star,
  moon,
  cloud;

  bool get isGo => this == GoNoGoStimulus.star;
}

/// Design settings from the Game Content Specification (Draft v0.1).
abstract final class GoNoGoDesign {
  static const int scoredTrials = 30;
  static const int starTrials = 21; // 70% go
  static const int moonTrials = 5;
  static const int cloudTrials = 4; // 9 no-go in total, 30%
  static const List<GoNoGoStimulus> practice = [
    GoNoGoStimulus.star,
    GoNoGoStimulus.moon,
    GoNoGoStimulus.cloud,
  ];

  /// How long each picture stays on screen.
  static const int trialDurationMs = 1500;

  /// Blank screen between scored pictures, so two stars in a row are seen
  /// as two separate pictures. Taps in the gap are not counted.
  static const int interTrialGapMs = 400;

  /// How long practice feedback ("Well done!") stays on screen.
  static const int practiceFeedbackMs = 1200;

  /// One inactivity count per full stretch of this long with no touch
  /// during the scored block (same 10 s rule as the question games).
  static const int inactivityMs = 10000;

  /// The scored block starts with this many stars so the child gets going.
  static const int leadingStars = 2;

  /// Never more than this many no-go pictures in a row.
  static const int maxNoGoInARow = 2;
}

class GoNoGoTrial {
  const GoNoGoTrial({
    required this.index,
    required this.stimulus,
    required this.isPractice,
  });

  /// 0-based position in the whole run, practice trials included.
  final int index;
  final GoNoGoStimulus stimulus;
  final bool isPractice;
}

/// Builds the practice trials followed by the 30 scored trials in a random
/// order that starts with [GoNoGoDesign.leadingStars] stars and never shows
/// more than [GoNoGoDesign.maxNoGoInARow] no-go pictures in a row.
List<GoNoGoTrial> buildGoNoGoTrials(Random random) {
  final scored = _scoredOrder(random);
  final all = [...GoNoGoDesign.practice, ...scored];
  return [
    for (var i = 0; i < all.length; i++)
      GoNoGoTrial(
        index: i,
        stimulus: all[i],
        isPractice: i < GoNoGoDesign.practice.length,
      ),
  ];
}

List<GoNoGoStimulus> _scoredOrder(Random random) {
  // Spread the no-go pictures into the gaps between stars: there are
  // (stars - leadingStars + 1) gaps after the leading stars, and each gap
  // takes at most maxNoGoInARow pictures. This always succeeds (no retry
  // loop), and the gaps are chosen at random.
  final noGo = [
    for (var i = 0; i < GoNoGoDesign.moonTrials; i++) GoNoGoStimulus.moon,
    for (var i = 0; i < GoNoGoDesign.cloudTrials; i++) GoNoGoStimulus.cloud,
  ]..shuffle(random);

  final freeStars = GoNoGoDesign.starTrials - GoNoGoDesign.leadingStars;
  final gapCount = freeStars + 1; // a gap after each leading/free star run
  final gaps = List<int>.filled(gapCount, 0);
  for (var placed = 0; placed < noGo.length; placed++) {
    final open = [
      for (var g = 0; g < gapCount; g++)
        if (gaps[g] < GoNoGoDesign.maxNoGoInARow) g,
    ];
    gaps[open[random.nextInt(open.length)]]++;
  }

  final order = <GoNoGoStimulus>[
    for (var i = 0; i < GoNoGoDesign.leadingStars; i++) GoNoGoStimulus.star,
  ];
  var next = 0;
  for (var g = 0; g < gapCount; g++) {
    for (var k = 0; k < gaps[g]; k++) {
      order.add(noGo[next++]);
    }
    if (g < freeStars) {
      order.add(GoNoGoStimulus.star);
    }
  }
  return order;
}

/// What happened on one trial.
class GoNoGoResponse {
  const GoNoGoResponse({
    required this.trialIndex,
    required this.tapped,
    this.reactionTimeMs,
  });

  final int trialIndex;
  final bool tapped;

  /// Time from the picture appearing to the tap. Required when [tapped],
  /// and must be null otherwise.
  final int? reactionTimeMs;
}

/// Balanced accuracy: the mean of the hit rate (stars tapped) and the
/// correct-rejection rate (moons and clouds left alone).
///
/// Plain accuracy would reward a child who taps everything with 70%; balanced
/// accuracy gives 50% (chance) for tapping everything or nothing.
double balancedAccuracy({
  required int hits,
  required int goTrials,
  required int correctRejections,
  required int noGoTrials,
}) {
  if (goTrials <= 0 || noGoTrials <= 0) {
    throw ArgumentError('Need at least one go and one no-go trial.');
  }
  if (hits < 0 || hits > goTrials) {
    throw ArgumentError.value(hits, 'hits', 'must be 0..$goTrials');
  }
  if (correctRejections < 0 || correctRejections > noGoTrials) {
    throw ArgumentError.value(
        correctRejections, 'correctRejections', 'must be 0..$noGoTrials');
  }
  return (hits / goTrials + correctRejections / noGoTrials) / 2;
}

enum GoNoGoFlagReason { fastTaps, noGoTaps }

/// One scored trial as stored in gameResults `trials` (no child details).
/// Kept for the report explanation only; it is not scored.
class GoNoGoTrialRecord {
  const GoNoGoTrialRecord({
    required this.stimulus,
    required this.tapped,
    this.reactionTimeMs,
  });

  final GoNoGoStimulus stimulus;
  final bool tapped;
  final int? reactionTimeMs;

  Map<String, Object?> toMap() => {
        'picture': stimulus.name,
        'tapped': tapped,
        'reactionTimeMs': reactionTimeMs,
      };
}

/// Scored go/no-go results, mapped onto the existing gameResults fields.
class GoNoGoMetrics {
  const GoNoGoMetrics({
    required this.goTrials,
    required this.noGoTrials,
    required this.hits,
    required this.omissions,
    required this.commissions,
    required this.correctRejections,
    required this.averageResponseTimeMs,
    required this.repeatedErrors,
    required this.inactivityCount,
    required this.fastTaps,
    required this.flagReasons,
    this.trials = const [],
  });

  final int goTrials;
  final int noGoTrials;
  final int hits;
  final int omissions;
  final int commissions;
  final int correctRejections;

  /// Mean reaction time on hits only (0 when there are none).
  final int averageResponseTimeMs;

  /// Commissions on two successive no-go trials (successive among the no-go
  /// trials, even if stars came in between).
  final int repeatedErrors;
  final int inactivityCount;

  /// Taps (on any scored trial) faster than the provisional threshold.
  final int fastTaps;
  final List<GoNoGoFlagReason> flagReasons;

  /// Each scored trial in play order, for the report explanation. Unscored.
  final List<GoNoGoTrialRecord> trials;

  /// Extra gameResults fields for the report explanation. They are NOT
  /// scored: the classifier reads only the existing fields.
  Map<String, Object> extraFields() => {
        'gameDesign': 'go_no_go_v1',
        'hits': hits,
        'missedStars': omissions,
        'noGoTaps': commissions,
        'fastTaps': fastTaps,
        'trials': [for (final t in trials) t.toMap()],
      };

  // ── The approved mapping onto gameResults fields ──────────────────────
  int get totalQuestions => goTrials + noGoTrials;
  int get correctAnswers => hits + correctRejections;
  int get incorrectAnswers => commissions;
  int get missedPrompts => omissions;
  double get accuracy => balancedAccuracy(
        hits: hits,
        goTrials: goTrials,
        correctRejections: correctRejections,
        noGoTrials: noGoTrials,
      );
  bool get randomResponseFlag => flagReasons.isNotEmpty;

  /// The values to pass to `GameResultService.saveGameResult`, by parameter
  /// name. Accuracy is not included: saveGameResult (and the classifier)
  /// currently compute accuracy as correctAnswers / totalQuestions
  /// themselves, so balanced accuracy cannot be passed through yet.
  Map<String, Object> toGameResultFields() => {
        'totalQuestions': totalQuestions,
        'correctAnswers': correctAnswers,
        'incorrectAnswers': incorrectAnswers,
        'averageResponseTimeMs': averageResponseTimeMs,
        'missedPrompts': missedPrompts,
        'inactivityCount': inactivityCount,
        'repeatedErrors': repeatedErrors,
        'randomResponseFlag': randomResponseFlag,
      };
}

/// Scores the scored (non-practice) [trials]. A trial with no response
/// counts as "not tapped". [inactivityCount] (10 s or more with no touch) is
/// measured by the screen and passed through.
///
/// Throws [ArgumentError] on malformed input: a tap without a reaction time,
/// a reaction time without a tap, a negative time or count, two responses
/// for one trial, a response for an unknown trial, or trials without both
/// go and no-go pictures.
GoNoGoMetrics scoreGoNoGo({
  required List<GoNoGoTrial> trials,
  required List<GoNoGoResponse> responses,
  required int inactivityCount,
}) {
  if (inactivityCount < 0) {
    throw ArgumentError.value(inactivityCount, 'inactivityCount');
  }
  final known = {for (final t in trials) t.index};
  final byTrial = <int, GoNoGoResponse>{};
  for (final r in responses) {
    if (!known.contains(r.trialIndex)) {
      throw ArgumentError.value(r.trialIndex, 'responses', 'unknown trial');
    }
    if (byTrial.containsKey(r.trialIndex)) {
      throw ArgumentError.value(
          r.trialIndex, 'responses', 'more than one response for this trial');
    }
    final ms = r.reactionTimeMs;
    if (r.tapped && ms == null) {
      throw ArgumentError.value(
          r.trialIndex, 'responses', 'a tap needs a reaction time');
    }
    if (!r.tapped && ms != null) {
      throw ArgumentError.value(
          r.trialIndex, 'responses', 'a reaction time needs a tap');
    }
    if (ms != null && ms < 0) {
      throw ArgumentError.value(ms, 'reactionTimeMs', 'must not be negative');
    }
    byTrial[r.trialIndex] = r;
  }

  final scored = trials.where((t) => !t.isPractice).toList()
    ..sort((a, b) => a.index.compareTo(b.index));

  var hits = 0, omissions = 0, commissions = 0, correctRejections = 0;
  var fastTaps = 0, repeatedErrors = 0, hitTimeTotal = 0;
  bool? previousNoGoTapped;
  final records = <GoNoGoTrialRecord>[];

  for (final trial in scored) {
    final response = byTrial[trial.index];
    final tapped = response?.tapped ?? false;
    records.add(GoNoGoTrialRecord(
      stimulus: trial.stimulus,
      tapped: tapped,
      reactionTimeMs: tapped ? response!.reactionTimeMs : null,
    ));
    if (tapped && response!.reactionTimeMs! < ProvisionalThresholds.goNoGoFastTapMs) {
      fastTaps++;
    }
    if (trial.stimulus.isGo) {
      if (tapped) {
        hits++;
        hitTimeTotal += response!.reactionTimeMs!;
      } else {
        omissions++;
      }
    } else {
      if (tapped) {
        commissions++;
        if (previousNoGoTapped == true) {
          repeatedErrors++;
        }
      } else {
        correctRejections++;
      }
      previousNoGoTapped = tapped;
    }
  }

  final goTrials = hits + omissions;
  final noGoTrials = commissions + correctRejections;
  if (goTrials == 0 || noGoTrials == 0) {
    throw ArgumentError('Need at least one go and one no-go scored trial.');
  }

  // A tiny tolerance so that, for example, exactly 6 of 30 (20%) counts as
  // reaching a 0.20 threshold despite floating-point rounding.
  const tolerance = 1e-9;
  final reasons = [
    if (fastTaps / scored.length >=
        ProvisionalThresholds.goNoGoFastTapShareOfTrials - tolerance)
      GoNoGoFlagReason.fastTaps,
    if (commissions / noGoTrials >=
        ProvisionalThresholds.goNoGoNoGoTapShare - tolerance)
      GoNoGoFlagReason.noGoTaps,
  ];

  return GoNoGoMetrics(
    goTrials: goTrials,
    noGoTrials: noGoTrials,
    hits: hits,
    omissions: omissions,
    commissions: commissions,
    correctRejections: correctRejections,
    averageResponseTimeMs: hits == 0 ? 0 : (hitTimeTotal / hits).round(),
    repeatedErrors: repeatedErrors,
    inactivityCount: inactivityCount,
    fastTaps: fastTaps,
    flagReasons: reasons,
    trials: List.unmodifiable(records),
  );
}
