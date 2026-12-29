import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/game_instructions.dart';
import 'package:meekz/game_content/session_scheduler.dart';
import 'package:meekz/game_content/tap_session.dart';
import 'package:meekz/game_content/tap_target_items.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/screens/game/tap_game_session.dart';
import 'package:meekz/services/prompt_audio.dart';
import 'package:meekz/services/app_strings.dart';
import 'package:meekz/widgets/shared_widgets.dart';

const _text = TapGameText(
  startButton: 'Start',
  nextButton: 'Next',
  skipButton: 'Skip',
  practiceLabel: 'Practice',
);

String _say(InstructionKey key) => instructionText(LanguageCode.en, key);

/// Records every clip. With [holdPrompts], a trial prompt does not finish
/// until [finishAudio] is called; instructions always finish at once.
class _FakeAudio implements PromptAudio {
  _FakeAudio({this.holdPrompts = false});

  final bool holdPrompts;
  final played = <String>[];
  Completer<void>? _pending;
  int stops = 0;

  @override
  Future<void> play(String clipId) {
    played.add(clipId);
    if (holdPrompts && !clipId.startsWith('ins_')) {
      _pending = Completer<void>();
      return _pending!.future;
    }
    return Future<void>.value();
  }

  void finishAudio() => _pending?.complete();

  @override
  Future<void> stop() async => stops++;
}

class _Game {
  _Game(this.tester, this.plan, {_FakeAudio? audio})
      : audio = audio ?? _FakeAudio();

  final WidgetTester tester;
  final TapSessionPlan plan;
  final _FakeAudio audio;
  int nowMs = 0;
  final results = <TapSessionResult>[];

  Future<void> start() async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TapGameSession(
          key: UniqueKey(), // a fresh game, even in the same test
          plan: plan,
          text: _text,
          audio: audio,
          clock: () => nowMs,
          onFinished: results.add,
        ),
      ),
    ));
    await tester.pump();
  }

  Future<void> wait(int ms) async {
    nowMs += ms;
    await tester.pump(Duration(milliseconds: ms));
  }

  Future<void> endAudio() async {
    audio.finishAudio();
    await tester.pump();
  }

  Future<void> press(String label) async {
    await tester.tap(find.text(label));
    await tester.pump();
  }

  Finder tile(String id) => find.byKey(ValueKey('tile_$id'));

  Future<void> tapTile(String id) async {
    await tester.tap(tile(id));
    await tester.pump();
  }

  /// Answers [slot]: taps the tile, or for counting taps [count] objects
  /// and then the tick.
  Future<void> answer(TapRoundPlan round, ScheduledItem slot, String? choice) async {
    if (choice == null) {
      await press('Skip');
      return;
    }
    if (round.bank.game == TapGame.tapObjects) {
      final objects = slot.displayedOptions
          .where((id) => id.startsWith('o'))
          .take(int.parse(choice));
      for (final id in objects) {
        await wait(400);
        await tapTile(id);
      }
      await tester.tap(find.byKey(const Key('tap_done')));
      await tester.pump();
    } else {
      await tapTile(choice);
    }
  }

  /// Plays every round to the end. [pick] chooses the answer (null =
  /// skip); the default is the right answer. The child answers [ms] after
  /// each prompt.
  Future<void> playAll({
    String? Function(TapItem item, ScheduledItem slot)? pick,
    int ms = 1000,
  }) async {
    for (final round in plan.rounds) {
      await press('Start'); // round introduction
      var practice = true;
      for (final slot in round.schedule) {
        if (practice && slot.kind != SlotKind.practice) {
          practice = false;
          await press('Start'); // "now it is your turn"
        }
        await wait(ms);
        final item = round.itemFor(slot);
        await answer(round, slot, pick == null ? item.correctAnswer : pick(item, slot));
        await wait(slot.kind == SlotKind.practice ? 1500 : 300);
      }
      await press('Next'); // stars screen
    }
  }
}

TapSessionPlan _plan(ScreeningDomain domain, [int seed = 7]) =>
    TapSessionPlan.build(LanguageCode.en, domain, Random(seed));

void main() {
  group('Sound Catcher (literacy-related)', () {
    testWidgets('opens with the character, the round title and introduction',
        (tester) async {
      final game = _Game(tester, _plan(ScreeningDomain.literacy));
      await game.start();
      expect(find.byKey(const Key('meekz_buddy')), findsOneWidget);
      expect(find.text(_say(InstructionKey.tapLettersTitle)), findsOneWidget);
      expect(find.text(_say(InstructionKey.tapLettersIntro)), findsOneWidget);
      expect(game.audio.played, ['ins_en_tap_letters_intro']);
      // No audio yet: the adult is told to read the introduction aloud.
      expect(find.byType(ReadAloudHint), findsOneWidget);
    });

    testWidgets('shows large letter tiles in the shuffled order, and plays '
        'the prompt clip', (tester) async {
      final plan = _plan(ScreeningDomain.literacy);
      final game = _Game(tester, plan);
      await game.start();
      await game.press('Start');
      final slot = plan.rounds.first.schedule.first; // practice /m/
      expect(find.text('Tap the letter that makes the /m/ sound.'),
          findsOneWidget);
      expect(game.audio.played.last, 'snd_en_p_m');
      // ...and, during a turn, to read the speech bubble aloud.
      expect(find.text(en(AppText.gameReadAloudBubble)), findsOneWidget);
      final xs = [
        for (final id in slot.displayedOptions) tester.getCenter(game.tile(id)),
      ];
      // Two per row, in the scheduler's (shuffled) order.
      expect(xs[0].dy, xs[1].dy);
      expect(xs[0].dx, lessThan(xs[1].dx));
      expect(xs[2].dy, greaterThan(xs[0].dy));
      expect(tester.getSize(game.tile('m')).width, greaterThan(120));
    });

    testWidgets('practice gives feedback and shows the right tile',
        (tester) async {
      final game = _Game(tester, _plan(ScreeningDomain.literacy));
      await game.start();
      await game.press('Start');
      await game.wait(800);
      await game.tapTile('s'); // wrong
      expect(find.text(_say(InstructionKey.questionPracticeTryAgain)),
          findsOneWidget);
      expect(game.audio.played.last, 'ins_en_q_practice_try_again');
      expect(
          tester.widget<TapTargetTile>(find.byKey(const ValueKey('tile_m'))).highlight,
          isTrue);
      await game.wait(1500);
      expect(find.text(_say(InstructionKey.questionScoredIntro)), findsOneWidget);
    });

    testWidgets('scored trials give no right or wrong feedback', (tester) async {
      final plan = _plan(ScreeningDomain.literacy);
      final game = _Game(tester, plan);
      await game.start();
      await game.press('Start');
      await game.wait(500);
      await game.tapTile('m');
      await game.wait(1500);
      await game.press('Start');
      await game.wait(500);
      final first = plan.rounds.first.schedule[1];
      final wrong = first.displayedOptions
          .firstWhere((id) => id != first.item.correctOption);
      await game.tapTile(wrong);
      expect(find.text(_say(InstructionKey.questionPracticeTryAgain)), findsNothing);
      expect(find.text(_say(InstructionKey.questionPracticeCorrect)), findsNothing);
      expect(find.byKey(const Key('tap_feedback')), findsNothing);
    });

    testWidgets('response time starts when the prompt ends; a tap during the '
        'prompt is early (0 ms) and stops the audio', (tester) async {
      final plan = _plan(ScreeningDomain.literacy);
      final audio = _FakeAudio(holdPrompts: true);
      final game = _Game(tester, plan, audio: audio);
      await game.start();
      await game.press('Start');
      await game.wait(2000); // prompt still playing
      await game.tapTile('m'); // early (practice)
      expect(audio.stops, greaterThan(0));
      await game.wait(1500);
      await game.press('Start');
      await game.wait(3000); // prompt playing
      await game.endAudio();
      await game.wait(1500);
      final slot = plan.rounds.first.schedule[1];
      await game.tapTile(slot.item.correctOption);

      // Finish the session quickly to read the records.
      await game.wait(300);
      final rest = plan.allSlots.skip(2).toList();
      for (final s in rest) {
        final round = plan.rounds.firstWhere((r) => r.schedule.contains(s));
        if (s == round.schedule.first) await game.press('Start');
        if (s.kind != SlotKind.practice &&
            round.schedule.indexOf(s) > 0 &&
            round.schedule[round.schedule.indexOf(s) - 1].kind == SlotKind.practice) {
          await game.press('Start');
        }
        await game.endAudio();
        await game.wait(500);
        await game.answer(round, s, round.itemFor(s).correctAnswer);
        await game.wait(s.kind == SlotKind.practice ? 1500 : 300);
        if (s == round.schedule.last) await game.press('Next');
      }
      expect(game.results, hasLength(1));
      final trials = game.results.single.trials;
      expect(trials[0].answeredBeforeAudioEnded, isTrue);
      expect(trials[0].responseTimeMs, 0);
      expect(trials[1].answeredBeforeAudioEnded, isFalse);
      expect(trials[1].responseTimeMs, 1500);
    });

    testWidgets('records which wrong tile was tapped, with its error type',
        (tester) async {
      final plan = _plan(ScreeningDomain.literacy);
      final game = _Game(tester, plan);
      await game.start();
      await game.playAll(pick: (item, slot) =>
          item.id == 'snd_en_b' && slot.kind == SlotKind.scored
              ? 'd'
              : item.correctAnswer);
      final result = game.results.single;
      final b = result.trials.firstWhere(
          (t) => t.tapItem.id == 'snd_en_b' && t.slot.kind == SlotKind.scored);
      expect(b.selected, 'd');
      expect(b.errorType!.id, 'letter_reversal');
      expect(result.errorTypeCounts, {'letter_reversal': 1});
      expect(result.scores.incorrectAnswers, 1);
    });

    testWidgets('stars at the end of each round, then the next round',
        (tester) async {
      final plan = _plan(ScreeningDomain.literacy);
      final game = _Game(tester, plan);
      await game.start();
      final letters = plan.rounds.first;
      await game.press('Start');
      for (final slot in letters.schedule) {
        if (slot.kind != SlotKind.practice &&
            letters.schedule[letters.schedule.indexOf(slot) - 1].kind ==
                SlotKind.practice) {
          await game.press('Start');
        }
        await game.wait(600);
        await game.tapTile(slot.item.correctOption);
        await game.wait(slot.kind == SlotKind.practice ? 1500 : 300);
      }
      expect(find.byKey(const Key('round_stars')), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(3));
      expect(find.text(_say(InstructionKey.tapRoundStars)), findsOneWidget);
      expect(game.results, isEmpty);
      await game.press('Next');
      expect(find.text(_say(InstructionKey.tapPicturesTitle)), findsOneWidget);
    });

    testWidgets('picture round: read-the-word items show the word on a card',
        (tester) async {
      final plan = _plan(ScreeningDomain.literacy);
      final game = _Game(tester, plan);
      await game.start();
      final pictures = plan.rounds[1];
      // Play letters quickly.
      await game.press('Start');
      for (final slot in plan.rounds.first.schedule) {
        if (slot.kind != SlotKind.practice &&
            plan.rounds.first.schedule[plan.rounds.first.schedule.indexOf(slot) - 1]
                    .kind ==
                SlotKind.practice) {
          await game.press('Start');
        }
        await game.tapTile(slot.item.correctOption);
        await game.wait(slot.kind == SlotKind.practice ? 1500 : 300);
      }
      await game.press('Next');
      await game.press('Start');
      for (final slot in pictures.schedule) {
        if (slot.kind != SlotKind.practice &&
            pictures.schedule[pictures.schedule.indexOf(slot) - 1].kind ==
                SlotKind.practice) {
          await game.press('Start');
        }
        final item = pictures.itemFor(slot);
        if (item.cardText != null) {
          expect(find.byKey(const Key('word_card')), findsOneWidget);
          expect(find.text(item.cardText!), findsOneWidget);
          expect(find.text('🐶'), findsWidgets);
          return;
        }
        await game.tapTile(slot.item.correctOption);
        await game.wait(slot.kind == SlotKind.practice ? 1500 : 300);
      }
      fail('no read-the-word item was shown');
    });

    testWidgets('the whole session is reported once, after the last stars',
        (tester) async {
      final game = _Game(tester, _plan(ScreeningDomain.literacy));
      await game.start();
      await game.playAll();
      expect(game.results, hasLength(1));
      final s = game.results.single.scores;
      expect(s.totalQuestions, 11);
      expect(s.correctAnswers, 11);
      expect(s.averageResponseTimeMs, 1000);
      expect(s.inactivityCount, 0);
      // The child sees a friendly ending, not a blank screen.
      expect(find.text(_say(InstructionKey.tapAllDone)), findsOneWidget);
    });

    testWidgets('inactivity: 10 s without an answer on a scored trial counts '
        'once; practice never counts', (tester) async {
      final game = _Game(tester, _plan(ScreeningDomain.literacy));
      await game.start();
      await game.playAll(pick: (item, slot) => item.correctAnswer, ms: 1000);
      expect(game.results.single.scores.inactivityCount, 0);

      final slow = _Game(tester, _plan(ScreeningDomain.literacy, 8));
      await slow.start();
      await slow.playAll(
        pick: (item, slot) => item.correctAnswer,
        ms: 10500,
      );
      // One 10 s period on every scored trial and repeat (14), none in
      // the 2 practice trials.
      expect(slow.results.single.scores.inactivityCount,
          slow.plan.scoredSlotCount);
      expect(slow.plan.scoredSlotCount, 14);
    });
  });

  group('numeracy-related games', () {
    testWidgets('"Which has more?" shows two large tiles side by side; dots '
        'are drawn, numbers written', (tester) async {
      final plan = _plan(ScreeningDomain.numeracy);
      final game = _Game(tester, plan);
      await game.start();
      expect(find.text(_say(InstructionKey.tapMoreTitle)), findsOneWidget);
      await game.press('Start');
      final slot = plan.rounds.first.schedule.first; // practice: 2 vs 6 dots
      final left = tester.getCenter(game.tile(slot.displayedOptions[0]));
      final right = tester.getCenter(game.tile(slot.displayedOptions[1]));
      expect(left.dy, right.dy);
      expect(left.dx, lessThan(right.dx));
      expect(find.byKey(const ValueKey('dots_d6')), findsOneWidget);
      await game.tapTile('d6');
      expect(find.text(_say(InstructionKey.questionPracticeCorrect)), findsOneWidget);
    });

    testWidgets('"Count and tap": objects toggle, the tick submits the count; '
        'response time is the first tap, every tap time is kept',
        (tester) async {
      final plan = _plan(ScreeningDomain.numeracy);
      final game = _Game(tester, plan);
      await game.start();
      await game.playAll(pick: (item, slot) {
        if (item.id == 'count_en_02' && slot.kind == SlotKind.scored) {
          return '6'; // target 5: one too many
        }
        return item.correctAnswer;
      });
      final result = game.results.single;
      final fish = result.trials.firstWhere(
          (t) => t.tapItem.id == 'count_en_02' && t.slot.kind == SlotKind.scored);
      expect(fish.selected, '6');
      expect(fish.errorType!.id, 'count_too_many');
      // The child waited 1000 ms, then tapped every 400 ms.
      expect(fish.responseTimeMs, 1400);
      expect(fish.tapTimesMs, [1400, 1800, 2200, 2600, 3000, 3400]);
      expect(fish.completionTimeMs, 3400);
    });

    testWidgets('"Count and tap": tapping an object again un-selects it',
        (tester) async {
      final plan = _plan(ScreeningDomain.numeracy);
      final game = _Game(tester, plan);
      await game.start();
      // Skip to the counting round.
      final more = plan.rounds.first;
      await game.press('Start');
      for (final slot in more.schedule) {
        if (slot.kind != SlotKind.practice &&
            more.schedule[more.schedule.indexOf(slot) - 1].kind == SlotKind.practice) {
          await game.press('Start');
        }
        await game.tapTile(slot.item.correctOption);
        await game.wait(slot.kind == SlotKind.practice ? 1500 : 300);
      }
      await game.press('Next');
      expect(find.text(_say(InstructionKey.tapCountTitle)), findsOneWidget);
      await game.press('Start');
      final practice = plan.rounds[1].schedule.first; // tap 2 of 4 balloons
      final objects =
          practice.displayedOptions.where((id) => id.startsWith('o')).toList();
      await game.tapTile(objects[0]);
      await game.tapTile(objects[1]);
      await game.tapTile(objects[2]);
      await game.tapTile(objects[2]); // changed their mind
      expect(
          tester.widget<TapTargetTile>(game.tile(objects[2])).selected, isFalse);
      expect(
          tester.widget<TapTargetTile>(game.tile(objects[0])).selected, isTrue);
      await tester.tap(find.byKey(const Key('tap_done')));
      await tester.pump();
      expect(find.text(_say(InstructionKey.questionPracticeCorrect)), findsOneWidget);
    });

    testWidgets('"Find the number" and the full numeracy session', (tester) async {
      final plan = _plan(ScreeningDomain.numeracy);
      final game = _Game(tester, plan);
      await game.start();
      await game.playAll(pick: (item, slot) =>
          item.id == 'findnum_en_02' && slot.kind == SlotKind.scored
              ? '51'
              : item.correctAnswer);
      final result = game.results.single;
      expect(result.scores.totalQuestions, 27);
      expect(result.scores.correctAnswers, 26);
      expect(result.errorTypeCounts, {'digit_order': 1});
      final extra = result.extraFields();
      expect(extra['gameDesign'], 'tap_target_v1');
      expect((extra['trials'] as List), hasLength(plan.allSlots.length));
    });

    testWidgets('a skipped trial is recorded as skipped', (tester) async {
      final plan = _plan(ScreeningDomain.numeracy);
      final game = _Game(tester, plan);
      await game.start();
      await game.playAll(pick: (item, slot) =>
          item.id == 'more_en_05' ? null : item.correctAnswer);
      final skipped = game.results.single.trials
          .firstWhere((t) => t.tapItem.id == 'more_en_05');
      expect(skipped.selected, isNull);
      expect(game.results.single.scores.missedPrompts, 1);
    });
  });
}

String en(AppText key) => appText(LanguageCode.en, key);
