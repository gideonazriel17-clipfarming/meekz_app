import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/go_no_go.dart';
import 'package:meekz/game_content/provisional_thresholds.dart';

/// Builds scored trials from a pattern: S = star (go), M = moon, C = cloud.
List<GoNoGoTrial> trialsFrom(String pattern) {
  final map = {
    'S': GoNoGoStimulus.star,
    'M': GoNoGoStimulus.moon,
    'C': GoNoGoStimulus.cloud,
  };
  return [
    for (var i = 0; i < pattern.length; i++)
      GoNoGoTrial(index: i, stimulus: map[pattern[i]]!, isPractice: false),
  ];
}

GoNoGoResponse tap(int index, int ms) =>
    GoNoGoResponse(trialIndex: index, tapped: true, reactionTimeMs: ms);

GoNoGoResponse noTap(int index) =>
    GoNoGoResponse(trialIndex: index, tapped: false);

/// A careful child on any trial list: taps every star at [ms], nothing else.
List<GoNoGoResponse> careful(List<GoNoGoTrial> trials, {int ms = 500}) => [
      for (final t in trials)
        t.stimulus.isGo ? tap(t.index, ms) : noTap(t.index),
    ];

void main() {
  group('provisional thresholds (pinned so any change is deliberate)', () {
    test('go/no-go flag thresholds', () {
      expect(ProvisionalThresholds.goNoGoFastTapMs, 200);
      expect(ProvisionalThresholds.goNoGoFastTapShareOfTrials, 0.20);
      expect(ProvisionalThresholds.goNoGoNoGoTapShare, 0.80);
    });
  });

  test('screen timing settings (pinned so any change is deliberate)', () {
    expect(GoNoGoDesign.trialDurationMs, 1500);
    expect(GoNoGoDesign.interTrialGapMs, 400);
    expect(GoNoGoDesign.practiceFeedbackMs, 1200);
    expect(GoNoGoDesign.inactivityMs, 10000);
  });

  group('buildGoNoGoTrials', () {
    test('3 practice trials (star, moon, cloud), then 30 scored trials', () {
      final trials = buildGoNoGoTrials(Random(1));
      expect(trials, hasLength(33));
      expect(trials.take(3).map((t) => t.stimulus), [
        GoNoGoStimulus.star,
        GoNoGoStimulus.moon,
        GoNoGoStimulus.cloud,
      ]);
      expect(trials.take(3).every((t) => t.isPractice), isTrue);
      expect(trials.skip(3).every((t) => !t.isPractice), isTrue);
      expect(trials.map((t) => t.index), List.generate(33, (i) => i));
    });

    test('scored trials: 21 stars, 5 moons, 4 clouds (about 70% go)', () {
      for (var seed = 0; seed < 500; seed++) {
        final scored =
            buildGoNoGoTrials(Random(seed)).where((t) => !t.isPractice);
        int count(GoNoGoStimulus s) =>
            scored.where((t) => t.stimulus == s).length;
        expect(count(GoNoGoStimulus.star), 21, reason: 'seed $seed');
        expect(count(GoNoGoStimulus.moon), 5, reason: 'seed $seed');
        expect(count(GoNoGoStimulus.cloud), 4, reason: 'seed $seed');
      }
    });

    test('starts with 2 stars and never has 3 no-go trials in a row', () {
      for (var seed = 0; seed < 500; seed++) {
        final scored = buildGoNoGoTrials(Random(seed))
            .where((t) => !t.isPractice)
            .toList();
        expect(scored[0].stimulus.isGo && scored[1].stimulus.isGo, isTrue,
            reason: 'seed $seed');
        var run = 0;
        for (final t in scored) {
          run = t.stimulus.isGo ? 0 : run + 1;
          expect(run, lessThanOrEqualTo(GoNoGoDesign.maxNoGoInARow),
              reason: 'seed $seed');
        }
      }
    });

    test('the same seed gives the same order; different seeds vary', () {
      String order(int seed) =>
          buildGoNoGoTrials(Random(seed)).map((t) => t.stimulus.name).join();
      expect(order(3), order(3));
      expect({for (var s = 0; s < 20; s++) order(s)}.length, greaterThan(1));
    });
  });

  group('balancedAccuracy', () {
    test('perfect performance is 1.0', () {
      expect(
        balancedAccuracy(
            hits: 21, goTrials: 21, correctRejections: 9, noGoTrials: 9),
        1.0,
      );
    });

    test('tapping everything, or nothing, is 0.5 (chance), not 70% or 30%', () {
      expect(
        balancedAccuracy(
            hits: 21, goTrials: 21, correctRejections: 0, noGoTrials: 9),
        0.5,
      );
      expect(
        balancedAccuracy(
            hits: 0, goTrials: 21, correctRejections: 9, noGoTrials: 9),
        0.5,
      );
    });

    test('is the mean of the hit rate and the correct-rejection rate', () {
      expect(
        balancedAccuracy(
            hits: 18, goTrials: 21, correctRejections: 6, noGoTrials: 9),
        closeTo((18 / 21 + 6 / 9) / 2, 1e-12),
      );
    });

    test('rejects impossible counts', () {
      expect(
          () => balancedAccuracy(
              hits: 1, goTrials: 0, correctRejections: 0, noGoTrials: 9),
          throwsArgumentError);
      expect(
          () => balancedAccuracy(
              hits: 0, goTrials: 21, correctRejections: 0, noGoTrials: 0),
          throwsArgumentError);
      expect(
          () => balancedAccuracy(
              hits: 22, goTrials: 21, correctRejections: 0, noGoTrials: 9),
          throwsArgumentError);
      expect(
          () => balancedAccuracy(
              hits: 0, goTrials: 21, correctRejections: -1, noGoTrials: 9),
          throwsArgumentError);
    });
  });

  group('scoreGoNoGo: metric mapping', () {
    // Positions: 0 1 2 3 4 5 6 7 8 9
    //            S S M S C S M S S C   (6 go, 4 no-go)
    final trials = trialsFrom('SSMSCSMSSC');
    final responses = [
      tap(0, 400), // hit
      tap(1, 500), // hit
      tap(2, 250), // commission
      tap(3, 600), // hit
      noTap(4), // correct rejection
      noTap(5), // omission
      tap(6, 350), // commission
      tap(7, 300), // hit
      noTap(8), // omission
      tap(9, 450), // commission
    ];
    final m = scoreGoNoGo(
        trials: trials, responses: responses, inactivityCount: 1);

    test('counts hits, omissions, commissions and correct rejections', () {
      expect(m.goTrials, 6);
      expect(m.noGoTrials, 4);
      expect(m.hits, 4);
      expect(m.omissions, 2);
      expect(m.commissions, 3);
      expect(m.correctRejections, 1);
    });

    test('maps to the existing gameResults fields', () {
      expect(m.totalQuestions, 10);
      expect(m.correctAnswers, 5, reason: 'hits + correct rejections');
      expect(m.incorrectAnswers, 3, reason: 'commissions');
      expect(m.missedPrompts, 2, reason: 'omissions');
      expect(m.averageResponseTimeMs, 450,
          reason: 'mean of hit times only: (400+500+600+300)/4');
      expect(m.inactivityCount, 1, reason: 'passed through from the screen');
      expect(m.accuracy, closeTo((4 / 6 + 1 / 4) / 2, 1e-12),
          reason: 'balanced accuracy');
    });

    test('repeatedErrors: commissions on two successive no-go trials', () {
      // No-go trials in order: 2 (tap), 4 (no tap), 6 (tap), 9 (tap).
      // Only 6 -> 9 are two successive no-go trials both tapped.
      expect(m.repeatedErrors, 1);
    });

    test('keeps each scored trial, in order, for the report (unscored)', () {
      expect(m.trials, hasLength(10));
      expect(m.trials.first.stimulus, GoNoGoStimulus.star);
      expect(m.trials.first.tapped, isTrue);
      expect(m.trials.first.reactionTimeMs, 400);
      expect(m.trials[4].tapped, isFalse, reason: 'correct rejection');
      expect(m.trials[4].reactionTimeMs, isNull);
    });

    test('extraFields: trial detail and counts, no child details', () {
      expect(m.extraFields(), {
        'gameDesign': 'go_no_go_v1',
        'hits': 4,
        'missedStars': 2,
        'noGoTaps': 3,
        'fastTaps': 0,
        'trials': [
          {'picture': 'star', 'tapped': true, 'reactionTimeMs': 400},
          {'picture': 'star', 'tapped': true, 'reactionTimeMs': 500},
          {'picture': 'moon', 'tapped': true, 'reactionTimeMs': 250},
          {'picture': 'star', 'tapped': true, 'reactionTimeMs': 600},
          {'picture': 'cloud', 'tapped': false, 'reactionTimeMs': null},
          {'picture': 'star', 'tapped': false, 'reactionTimeMs': null},
          {'picture': 'moon', 'tapped': true, 'reactionTimeMs': 350},
          {'picture': 'star', 'tapped': true, 'reactionTimeMs': 300},
          {'picture': 'star', 'tapped': false, 'reactionTimeMs': null},
          {'picture': 'cloud', 'tapped': true, 'reactionTimeMs': 450},
        ],
      });
    });

    test('extraFields never replace a scored gameResults field', () {
      final scoredFields = m.toGameResultFields().keys.toSet()
        ..addAll(['accuracy', 'completed', 'completionRate']);
      expect(m.extraFields().keys.toSet().intersection(scoredFields), isEmpty);
    });

    test('toGameResultFields uses the saveGameResult parameter names', () {
      expect(m.toGameResultFields(), {
        'totalQuestions': 10,
        'correctAnswers': 5,
        'incorrectAnswers': 3,
        'averageResponseTimeMs': 450,
        'missedPrompts': 2,
        'inactivityCount': 1,
        'repeatedErrors': 1,
        'randomResponseFlag': false,
      });
    });

    test('a careful child scores perfectly and is not flagged', () {
      final trials = buildGoNoGoTrials(Random(9));
      final m = scoreGoNoGo(
          trials: trials, responses: careful(trials), inactivityCount: 0);
      expect(m.totalQuestions, 30);
      expect(m.correctAnswers, 30);
      expect(m.incorrectAnswers, 0);
      expect(m.missedPrompts, 0);
      expect(m.repeatedErrors, 0);
      expect(m.averageResponseTimeMs, 500);
      expect(m.accuracy, 1.0);
      expect(m.randomResponseFlag, isFalse);
    });

    test('practice trials are not kept in the trial detail', () {
      final trials = [
        const GoNoGoTrial(
            index: 0, stimulus: GoNoGoStimulus.moon, isPractice: true),
        ...trialsFrom('SM').map((t) => GoNoGoTrial(
            index: t.index + 1, stimulus: t.stimulus, isPractice: false)),
      ];
      final m = scoreGoNoGo(
        trials: trials,
        responses: [tap(0, 300), tap(1, 150), noTap(2)],
        inactivityCount: 0,
      );
      expect(m.trials.map((t) => t.stimulus),
          [GoNoGoStimulus.star, GoNoGoStimulus.moon]);
      expect(m.extraFields()['fastTaps'], 1);
    });

    test('practice trials are never scored', () {
      final trials = buildGoNoGoTrials(Random(9));
      final withBadPractice = [
        for (final r in careful(trials))
          r.trialIndex < 3 ? tap(r.trialIndex, 50) : r,
      ];
      final m = scoreGoNoGo(
          trials: trials, responses: withBadPractice, inactivityCount: 0);
      expect(m.commissions, 0);
      expect(m.fastTaps, 0);
      expect(m.totalQuestions, 30);
    });

    test('a trial with no recorded response counts as no tap', () {
      final m = scoreGoNoGo(
        trials: trialsFrom('SSMC'),
        responses: [tap(0, 500)],
        inactivityCount: 0,
      );
      expect(m.hits, 1);
      expect(m.omissions, 1);
      expect(m.correctRejections, 2);
    });

    test('no hits: average response time is 0', () {
      final m = scoreGoNoGo(
          trials: trialsFrom('SSMC'), responses: const [], inactivityCount: 0);
      expect(m.averageResponseTimeMs, 0);
    });

    test('three successive tapped no-go trials make 2 repeated errors', () {
      final m = scoreGoNoGo(
        trials: trialsFrom('SMSCSM'),
        responses: [tap(1, 300), tap(3, 300), tap(5, 300)],
        inactivityCount: 0,
      );
      expect(m.repeatedErrors, 2);
    });

    test('commissions separated by a correct rejection are not repeated', () {
      final m = scoreGoNoGo(
        trials: trialsFrom('SMSCSMSC'),
        responses: [tap(1, 300), tap(5, 300)],
        inactivityCount: 0,
      );
      expect(m.commissions, 2);
      expect(m.repeatedErrors, 0);
    });
  });

  group('scoreGoNoGo: provisional random-response flag', () {
    final trials = buildGoNoGoTrials(Random(4));
    final scored = trials.where((t) => !t.isPractice).toList();
    final goIndexes =
        scored.where((t) => t.stimulus.isGo).map((t) => t.index).toList();
    final noGoIndexes =
        scored.where((t) => !t.stimulus.isGo).map((t) => t.index).toList();

    GoNoGoMetrics score({Set<int> fast = const {}, Set<int> noGoTaps = const {}}) {
      final responses = [
        for (final t in scored)
          if (t.stimulus.isGo)
            tap(t.index, fast.contains(t.index) ? 150 : 500)
          else if (noGoTaps.contains(t.index))
            tap(t.index, fast.contains(t.index) ? 150 : 500)
          else
            noTap(t.index),
      ];
      return scoreGoNoGo(
          trials: trials, responses: responses, inactivityCount: 0);
    }

    test('5 of 30 taps under 200 ms (17%): not flagged', () {
      final m = score(fast: goIndexes.take(5).toSet());
      expect(m.fastTaps, 5);
      expect(m.randomResponseFlag, isFalse);
    });

    test('6 of 30 taps under 200 ms (exactly 20%): flagged', () {
      final m = score(fast: goIndexes.take(6).toSet());
      expect(m.fastTaps, 6);
      expect(m.randomResponseFlag, isTrue);
      expect(m.flagReasons, [GoNoGoFlagReason.fastTaps]);
    });

    test('fast taps on no-go trials count too', () {
      final m = score(
        fast: {...goIndexes.take(3), ...noGoIndexes.take(3)},
        noGoTaps: noGoIndexes.take(3).toSet(),
      );
      expect(m.fastTaps, 6);
      expect(m.randomResponseFlag, isTrue);
    });

    test('a tap at exactly 200 ms is not "under 200 ms"', () {
      final responses = [
        for (final t in scored)
          t.stimulus.isGo ? tap(t.index, 200) : noTap(t.index),
      ];
      final m = scoreGoNoGo(
          trials: trials, responses: responses, inactivityCount: 0);
      expect(m.fastTaps, 0);
    });

    test('taps on 7 of 9 no-go trials (78%): not flagged', () {
      final m = score(noGoTaps: noGoIndexes.take(7).toSet());
      expect(m.commissions, 7);
      expect(m.randomResponseFlag, isFalse);
    });

    test('taps on 8 of 9 no-go trials (89%): flagged', () {
      final m = score(noGoTaps: noGoIndexes.take(8).toSet());
      expect(m.randomResponseFlag, isTrue);
      expect(m.flagReasons, [GoNoGoFlagReason.noGoTaps]);
    });

    test('both reasons are reported when both apply', () {
      final m = score(
        fast: goIndexes.take(6).toSet(),
        noGoTaps: noGoIndexes.toSet(),
      );
      expect(m.flagReasons,
          [GoNoGoFlagReason.fastTaps, GoNoGoFlagReason.noGoTaps]);
    });
  });

  group('scoreGoNoGo: rejects malformed input', () {
    final trials = trialsFrom('SSMC');

    test('a tap without a reaction time', () {
      expect(
        () => scoreGoNoGo(
          trials: trials,
          responses: const [GoNoGoResponse(trialIndex: 0, tapped: true)],
          inactivityCount: 0,
        ),
        throwsArgumentError,
      );
    });

    test('a negative reaction time', () {
      expect(
        () => scoreGoNoGo(
            trials: trials, responses: [tap(0, -5)], inactivityCount: 0),
        throwsArgumentError,
      );
    });

    test('a reaction time on a trial that was not tapped', () {
      expect(
        () => scoreGoNoGo(
          trials: trials,
          responses: const [
            GoNoGoResponse(trialIndex: 0, tapped: false, reactionTimeMs: 300),
          ],
          inactivityCount: 0,
        ),
        throwsArgumentError,
      );
    });

    test('two responses for one trial', () {
      expect(
        () => scoreGoNoGo(
            trials: trials,
            responses: [tap(0, 300), tap(0, 400)],
            inactivityCount: 0),
        throwsArgumentError,
      );
    });

    test('a response for a trial that does not exist', () {
      expect(
        () => scoreGoNoGo(
            trials: trials, responses: [tap(99, 300)], inactivityCount: 0),
        throwsArgumentError,
      );
    });

    test('a negative inactivity count', () {
      expect(
        () => scoreGoNoGo(
            trials: trials, responses: const [], inactivityCount: -1),
        throwsArgumentError,
      );
    });

    test('trials without both go and no-go trials', () {
      expect(
        () => scoreGoNoGo(
            trials: trialsFrom('SSS'), responses: const [], inactivityCount: 0),
        throwsArgumentError,
      );
    });
  });
}
