import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/game_instructions.dart';
import 'package:meekz/game_content/go_no_go.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/screens/game/go_no_go_game.dart';
import 'package:meekz/services/app_strings.dart';

const _start = 'Start';
final _text = GoNoGoText.forLanguage(LanguageCode.en, startButton: _start);

const _trialMs = GoNoGoDesign.trialDurationMs;
const _gapMs = GoNoGoDesign.interTrialGapMs;
const _feedbackMs = GoNoGoDesign.practiceFeedbackMs;

/// A hand-made run: the 3 practice trials, then [scored] stimuli.
List<GoNoGoTrial> _run(List<GoNoGoStimulus> scored) {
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

/// Drives the widget with a fake millisecond clock that moves in step with
/// the test's fake time.
class _Harness {
  _Harness(this.tester, this.trials);

  final WidgetTester tester;
  final List<GoNoGoTrial> trials;
  int nowMs = 0;
  final finished = <GoNoGoMetrics>[];
  final instructions = <InstructionKey>[];

  Future<void> pumpGame() async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: GoNoGoGame(
          trials: trials,
          text: _text,
          clock: () => nowMs,
          onFinished: finished.add,
          onInstructionShown: instructions.add,
        ),
      ),
    ));
  }

  Future<void> wait(int ms) async {
    nowMs += ms;
    await tester.pump(Duration(milliseconds: ms));
  }

  Future<void> tapScreen() async {
    await tester.tap(find.byKey(const Key('gng_tap_area')),
        warnIfMissed: false);
    await tester.pump();
  }

  Future<void> pressStart() async {
    await tester.tap(find.text(_start));
    await tester.pump();
  }

  /// Skips practice: no taps, so each practice trial times out.
  Future<void> skipPractice() async {
    await pressStart();
    for (var i = 0; i < GoNoGoDesign.practice.length; i++) {
      await wait(_trialMs);
      await wait(_feedbackMs);
    }
  }

  /// Plays the scored block. [tapAfterMs] says, per stimulus, how many ms
  /// after the picture appears the child taps, or null for no tap.
  Future<void> playScored(int? Function(GoNoGoStimulus) tapAfterMs) async {
    await pressStart();
    final scored = trials.where((t) => !t.isPractice).toList();
    for (var i = 0; i < scored.length; i++) {
      final tapAt = tapAfterMs(scored[i].stimulus);
      if (tapAt == null) {
        await wait(_trialMs);
      } else {
        await wait(tapAt);
        await tapScreen();
        await wait(_trialMs - tapAt);
      }
      if (i < scored.length - 1) {
        await wait(_gapMs);
      }
    }
  }
}

Finder _stimulus(GoNoGoStimulus s) => find.byKey(ValueKey('gng_stimulus_${s.name}'));

void main() {
  testWidgets('starts on the practice introduction with no picture showing',
      (tester) async {
    final h = _Harness(tester, buildGoNoGoTrials(Random(1)));
    await h.pumpGame();

    expect(find.text(_text.practiceIntro), findsOneWidget);
    expect(find.text(_start), findsOneWidget);
    for (final s in GoNoGoStimulus.values) {
      expect(_stimulus(s), findsNothing);
    }
    expect(h.instructions, [InstructionKey.goNoGoPracticeIntro]);
    // No audio yet: the adult is told to read the introduction aloud.
    expect(find.text(en(AppText.gameReadAloudText)), findsOneWidget);
  });

  testWidgets('practice gives feedback for each kind of response',
      (tester) async {
    final h = _Harness(tester, buildGoNoGoTrials(Random(1)));
    await h.pumpGame();
    await h.pressStart();

    // Practice 1: star, tapped -> "Well done!"
    expect(_stimulus(GoNoGoStimulus.star), findsOneWidget);
    await h.wait(500);
    await h.tapScreen();
    expect(find.text(_text.wellDone), findsOneWidget);
    expect(_stimulus(GoNoGoStimulus.star), findsNothing);
    await h.wait(_feedbackMs);

    // Practice 2: moon, left alone -> "Well done!"
    expect(_stimulus(GoNoGoStimulus.moon), findsOneWidget);
    await h.wait(_trialMs);
    expect(find.text(_text.wellDone), findsOneWidget);
    await h.wait(_feedbackMs);

    // Practice 3: cloud, tapped -> reminder not to tap
    expect(_stimulus(GoNoGoStimulus.cloud), findsOneWidget);
    await h.wait(300);
    await h.tapScreen();
    expect(find.text(_text.tappedNoGo), findsOneWidget);
    await h.wait(_feedbackMs);

    // Then the scored-block introduction.
    expect(find.text(_text.scoredIntro), findsOneWidget);
    expect(h.instructions, [
      InstructionKey.goNoGoPracticeIntro,
      InstructionKey.goNoGoWellDone,
      InstructionKey.goNoGoWellDone,
      InstructionKey.goNoGoTappedNoGo,
      InstructionKey.goNoGoScoredIntro,
    ]);
    expect(h.finished, isEmpty);
  });

  testWidgets('a missed practice star gets the "tap the star" reminder',
      (tester) async {
    final h = _Harness(tester, buildGoNoGoTrials(Random(1)));
    await h.pumpGame();
    await h.pressStart();
    await h.wait(_trialMs);
    expect(find.text(_text.missedStar), findsOneWidget);
  });

  testWidgets(
      'all 30 scored trials run; tapping only the stars gives a clean result',
      (tester) async {
    final h = _Harness(tester, buildGoNoGoTrials(Random(7)));
    await h.pumpGame();
    await h.skipPractice();
    await h.playScored((s) => s.isGo ? 400 : null);

    expect(h.finished, hasLength(1));
    final m = h.finished.single;
    expect(m.totalQuestions, GoNoGoDesign.scoredTrials);
    expect(m.hits, GoNoGoDesign.starTrials);
    expect(m.omissions, 0);
    expect(m.commissions, 0);
    expect(m.correctRejections,
        GoNoGoDesign.moonTrials + GoNoGoDesign.cloudTrials);
    expect(m.averageResponseTimeMs, 400);
    expect(m.fastTaps, 0);
    expect(m.inactivityCount, 0);
    expect(m.randomResponseFlag, isFalse);
    expect(find.text(_text.finished), findsOneWidget);
    expect(h.instructions.last, InstructionKey.goNoGoFinished);
  });

  testWidgets('tapping every picture very fast raises both provisional flags',
      (tester) async {
    final h = _Harness(tester, buildGoNoGoTrials(Random(3)));
    await h.pumpGame();
    await h.skipPractice();
    await h.playScored((_) => 150);

    final m = h.finished.single;
    expect(m.hits, GoNoGoDesign.starTrials);
    expect(m.commissions, GoNoGoDesign.moonTrials + GoNoGoDesign.cloudTrials);
    expect(m.fastTaps, GoNoGoDesign.scoredTrials);
    expect(m.flagReasons,
        [GoNoGoFlagReason.fastTaps, GoNoGoFlagReason.noGoTaps]);
  });

  testWidgets(
      'no taps at all: every star is an omission and long gaps count as '
      'inactivity', (tester) async {
    final h = _Harness(tester, buildGoNoGoTrials(Random(5)));
    await h.pumpGame();
    await h.skipPractice();
    await h.playScored((_) => null);

    final m = h.finished.single;
    expect(m.hits, 0);
    expect(m.omissions, GoNoGoDesign.starTrials);
    expect(m.commissions, 0);
    expect(m.averageResponseTimeMs, 0);
    // One count per full 10 s without a touch, checked at the end of each
    // trial: the run lasts 30 x 1.9 s - 0.4 s = 56.6 s, giving 5 counts
    // (at 11.0, 22.4, 33.8, 45.2 and 56.6 s).
    expect(m.inactivityCount, 5);
  });

  testWidgets('reaction time is measured from the moment the picture appears',
      (tester) async {
    final h = _Harness(tester, _run([GoNoGoStimulus.star, GoNoGoStimulus.moon]));
    await h.pumpGame();
    await h.skipPractice();
    await h.playScored((s) => s.isGo ? 730 : null);

    final m = h.finished.single;
    expect(m.hits, 1);
    expect(m.averageResponseTimeMs, 730);
  });

  testWidgets('only the first tap in a trial counts', (tester) async {
    final h = _Harness(tester, _run([GoNoGoStimulus.star, GoNoGoStimulus.moon]));
    await h.pumpGame();
    await h.skipPractice();
    await h.pressStart();

    await h.wait(300);
    await h.tapScreen();
    await h.wait(200);
    await h.tapScreen(); // second tap on the same star: ignored
    await h.wait(_trialMs - 500);
    await h.wait(_gapMs);
    await h.wait(_trialMs); // moon, left alone

    final m = h.finished.single;
    expect(m.hits, 1);
    expect(m.averageResponseTimeMs, 300);
    expect(m.commissions, 0);
  });

  testWidgets('a tap in the gap between pictures is not counted for any trial',
      (tester) async {
    final h = _Harness(tester, _run([GoNoGoStimulus.star, GoNoGoStimulus.moon]));
    await h.pumpGame();
    await h.skipPractice();
    await h.pressStart();

    await h.wait(_trialMs); // star missed
    await h.wait(100);
    expect(_stimulus(GoNoGoStimulus.moon), findsNothing);
    await h.tapScreen(); // in the gap
    await h.wait(_gapMs - 100);
    expect(_stimulus(GoNoGoStimulus.moon), findsOneWidget);
    await h.wait(_trialMs); // moon left alone

    final m = h.finished.single;
    expect(m.hits, 0);
    expect(m.omissions, 1);
    expect(m.commissions, 0);
    expect(m.correctRejections, 1);
  });

  testWidgets('the result is reported exactly once', (tester) async {
    final h = _Harness(tester, _run([GoNoGoStimulus.star, GoNoGoStimulus.moon]));
    await h.pumpGame();
    await h.skipPractice();
    await h.playScored((_) => null);
    await h.wait(10000);
    // The play area is gone; a stray tap on the "All done" message changes
    // nothing.
    expect(find.byKey(const Key('gng_tap_area')), findsNothing);
    await tester.tap(find.text(_text.finished));
    await h.wait(10000);
    expect(h.finished, hasLength(1));
  });

  test('GoNoGoText.forLanguage uses the instruction text of that language', () {
    for (final language in LanguageCode.values) {
      final text = GoNoGoText.forLanguage(language, startButton: 'x');
      expect(text.practiceIntro,
          instructionText(language, InstructionKey.goNoGoPracticeIntro));
      expect(text.scoredIntro,
          instructionText(language, InstructionKey.goNoGoScoredIntro));
      expect(text.finished,
          instructionText(language, InstructionKey.goNoGoFinished));
      expect(text.startButton, 'x');
    }
  });
}

String en(AppText key) => appText(LanguageCode.en, key);
