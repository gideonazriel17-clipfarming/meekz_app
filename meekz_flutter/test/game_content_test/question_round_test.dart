import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/game_instructions.dart';
import 'package:meekz/game_content/item_banks.dart';
import 'package:meekz/game_content/question_flags.dart';
import 'package:meekz/game_content/question_session.dart';
import 'package:meekz/game_content/session_scheduler.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/screens/game/question_round.dart';
import 'package:meekz/services/prompt_audio.dart';

const _text = QuestionRoundText(
  startButton: 'Start',
  skipButton: 'Skip',
  practiceLabel: 'Practice',
);

/// Records every clip. With [holdItemAudio], an item prompt's audio does not
/// finish until the test calls [finishAudio]; instructions finish at once.
class _FakeAudio implements PromptAudio {
  _FakeAudio({this.holdItemAudio = false});

  final bool holdItemAudio;
  final played = <String>[];
  Completer<void>? _pending;
  int stops = 0;

  @override
  Future<void> play(String clipId) {
    played.add(clipId);
    if (holdItemAudio && !clipId.startsWith('ins_')) {
      _pending = Completer<void>();
      return _pending!.future;
    }
    return Future<void>.value();
  }

  void finishAudio() => _pending?.complete();

  @override
  Future<void> stop() async => stops++;
}

class _Round {
  _Round(this.tester, this.schedule, this.language, this.audio);

  final WidgetTester tester;
  final List<ScheduledItem> schedule;
  final LanguageCode language;
  final _FakeAudio audio;
  int nowMs = 0;
  final results = <QuestionSessionResult>[];

  Future<void> start() async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: QuestionRound(
          schedule: schedule,
          language: language,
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

  /// Ends the held item audio and lets the app see it before time moves on.
  Future<void> endAudio() async {
    audio.finishAudio();
    await tester.pump();
  }

  Future<void> pressStart() async {
    await tester.tap(find.text('Start'));
    await tester.pump();
  }

  Future<void> choose(String option) async {
    await tester.tap(find.byKey(ValueKey('option_$option')));
    await tester.pump();
  }

  Future<void> skip() async {
    await tester.tap(find.text('Skip'));
    await tester.pump();
  }

  /// Plays the whole round. [pick] chooses the option (null = skip) for
  /// each slot; the child answers [ms] after the audio ends.
  Future<void> playAll({
    String? Function(ScheduledItem slot)? pick,
    int ms = 1000,
  }) async {
    await pressStart(); // practice introduction
    for (final slot in schedule) {
      if (slot.kind != SlotKind.practice &&
          find.text(instructionText(language, InstructionKey.questionScoredIntro))
              .evaluate()
              .isNotEmpty) {
        await pressStart(); // scored introduction
      }
      await wait(ms);
      final option = pick == null ? slot.item.correctOption : pick(slot);
      if (option == null) {
        await skip();
      } else {
        await choose(option);
      }
      await wait(slot.kind == SlotKind.practice
          ? QuestionDesign.practiceFeedbackMs
          : QuestionDesign.betweenItemsMs);
    }
  }
}

List<ScheduledItem> _schedule(LanguageCode language, {int seed = 4}) =>
    SessionScheduler.build(
        itemBankFor(language, ScreeningDomain.literacy), Random(seed));

void main() {
  testWidgets('starts with the practice introduction in the session language',
      (tester) async {
    final audio = _FakeAudio();
    final r = _Round(tester, _schedule(LanguageCode.ms), LanguageCode.ms, audio);
    await r.start();

    expect(
        find.text(instructionText(
            LanguageCode.ms, InstructionKey.questionPracticeIntro)),
        findsOneWidget);
    expect(audio.played, ['ins_ms_q_practice_intro']);
  });

  testWidgets('shows the prompt and the options in their shuffled order',
      (tester) async {
    final schedule = _schedule(LanguageCode.en);
    final r = _Round(tester, schedule, LanguageCode.en, _FakeAudio());
    await r.start();
    await r.pressStart();

    final slot = schedule.first;
    expect(find.text(slot.item.prompt), findsOneWidget);
    final ys = [
      for (final o in slot.displayedOptions)
        tester.getTopLeft(find.byKey(ValueKey('option_$o'))).dy,
    ];
    expect(ys, orderedEquals([...ys]..sort()));
  });

  testWidgets('practice gives right / try-again feedback', (tester) async {
    final schedule = _schedule(LanguageCode.en);
    final r = _Round(tester, schedule, LanguageCode.en, _FakeAudio());
    await r.start();
    await r.pressStart();

    final p1 = schedule[0];
    await r.choose(p1.item.correctOption);
    expect(
        find.text(instructionText(
            LanguageCode.en, InstructionKey.questionPracticeCorrect)),
        findsOneWidget);
    await r.wait(QuestionDesign.practiceFeedbackMs);

    final p2 = schedule[1];
    await r.choose(
        p2.item.options.firstWhere((o) => o != p2.item.correctOption));
    expect(
        find.text(instructionText(
            LanguageCode.en, InstructionKey.questionPracticeTryAgain)),
        findsOneWidget);
    await r.wait(QuestionDesign.practiceFeedbackMs);

    expect(
        find.text(instructionText(
            LanguageCode.en, InstructionKey.questionScoredIntro)),
        findsOneWidget);
  });

  testWidgets('scored answers get no right/wrong feedback', (tester) async {
    final schedule = _schedule(LanguageCode.en);
    final r = _Round(tester, schedule, LanguageCode.en, _FakeAudio());
    await r.start();
    await r.pressStart();
    for (final p in schedule.take(2)) {
      await r.choose(p.item.correctOption);
      await r.wait(QuestionDesign.practiceFeedbackMs);
    }
    await r.pressStart();

    final first = schedule[2];
    await r.choose(
        first.item.options.firstWhere((o) => o != first.item.correctOption));
    for (final key in [
      InstructionKey.questionPracticeCorrect,
      InstructionKey.questionPracticeTryAgain,
    ]) {
      expect(find.text(instructionText(LanguageCode.en, key)), findsNothing);
    }
  });

  testWidgets(
      'a full correct round reports 10 questions once, practice excluded, '
      'and plays every prompt by item ID', (tester) async {
    final schedule = _schedule(LanguageCode.en);
    final audio = _FakeAudio();
    final r = _Round(tester, schedule, LanguageCode.en, audio);
    await r.start();
    await r.playAll(ms: 1234);

    expect(r.results, hasLength(1));
    final result = r.results.single;
    expect(result.totalQuestions, 10);
    expect(result.correctAnswers, 10);
    expect(result.averageResponseTimeMs, 1234);
    expect(result.consistencyScore, 1.0);
    expect(result.randomResponseFlag, isFalse);
    expect(
        find.text(
            instructionText(LanguageCode.en, InstructionKey.questionFinished)),
        findsOneWidget);

    final itemClips = audio.played.where((c) => !c.startsWith('ins_')).toList();
    expect(itemClips, [for (final s in schedule) s.item.id]);
    expect(audio.played.last, 'ins_en_q_finished');

    await r.wait(20000);
    expect(r.results, hasLength(1));
  });

  testWidgets('a skip counts as a missed prompt', (tester) async {
    final schedule = _schedule(LanguageCode.en);
    final r = _Round(tester, schedule, LanguageCode.en, _FakeAudio());
    await r.start();
    final skipped = schedule.firstWhere((s) => s.kind == SlotKind.scored);
    await r.playAll(
        pick: (s) => identical(s, skipped) ? null : s.item.correctOption);

    expect(r.results.single.missedPrompts, 1);
    expect(r.results.single.correctAnswers, 9);
  });

  testWidgets(
      'answers before the spoken prompt ends are marked early; three set the '
      'flag', (tester) async {
    final schedule = _schedule(LanguageCode.en);
    final audio = _FakeAudio(holdItemAudio: true);
    final r = _Round(tester, schedule, LanguageCode.en, audio);
    await r.start();
    await r.pressStart();

    // Practice: answer after the audio ends.
    for (final p in schedule.take(2)) {
      await r.endAudio();
      await r.wait(500);
      await r.choose(p.item.correctOption);
      await r.wait(QuestionDesign.practiceFeedbackMs);
    }
    await r.pressStart();

    var early = 0;
    for (final s in schedule.skip(2)) {
      if (early < 3) {
        await r.wait(200); // audio still playing
        early++;
      } else {
        await r.endAudio();
        await r.wait(900);
      }
      await r.choose(s.item.correctOption);
      await r.wait(QuestionDesign.betweenItemsMs);
    }

    final result = r.results.single;
    expect(result.flag.earlyAnswers, 3);
    expect(result.flag.reasons, [RandomResponseReason.answersBeforeAudioEnded]);
    // Early answers count as 0 ms; the other 7 first showings took 900 ms.
    expect(result.averageResponseTimeMs, ((7 * 900) / 10).round());
    expect(audio.stops, greaterThanOrEqualTo(3));
  });

  testWidgets('response time starts when the spoken prompt ends',
      (tester) async {
    final schedule = _schedule(LanguageCode.en);
    final audio = _FakeAudio(holdItemAudio: true);
    final r = _Round(tester, schedule, LanguageCode.en, audio);
    await r.start();
    await r.pressStart();
    for (final p in schedule.take(2)) {
      await r.endAudio();
      await r.wait(10);
      await r.choose(p.item.correctOption);
      await r.wait(QuestionDesign.practiceFeedbackMs);
    }
    await r.pressStart();
    for (final s in schedule.skip(2)) {
      await r.wait(3000); // prompt still speaking: not counted
      await r.endAudio();
      await r.wait(700);
      await r.choose(s.item.correctOption);
      await r.wait(QuestionDesign.betweenItemsMs);
    }
    expect(r.results.single.averageResponseTimeMs, 700);
    expect(r.results.single.flag.earlyAnswers, 0);
  });

  testWidgets('answering within 10 s gives no inactivity counts',
      (tester) async {
    final schedule = _schedule(LanguageCode.en);
    final r = _Round(tester, schedule, LanguageCode.en, _FakeAudio());
    await r.start();
    await r.playAll(ms: 9999);
    expect(r.results.single.inactivityCount, 0);
  });

  testWidgets('a 25 s wait on one scored item gives 2 inactivity counts',
      (tester) async {
    final schedule = _schedule(LanguageCode.en);
    final r = _Round(tester, schedule, LanguageCode.en, _FakeAudio());
    await r.start();
    await r.pressStart();
    for (final p in schedule.take(2)) {
      await r.wait(30000); // practice waits do not count
      await r.choose(p.item.correctOption);
      await r.wait(QuestionDesign.practiceFeedbackMs);
    }
    await r.pressStart();
    var first = true;
    for (final s in schedule.skip(2)) {
      await r.wait(first ? 25000 : 1000);
      first = false;
      await r.choose(s.item.correctOption);
      await r.wait(QuestionDesign.betweenItemsMs);
    }
    final result = r.results.single;
    expect(result.inactivityCount, 2);
    // 25 s is also past the 8 s rule.
    expect(result.missedPrompts, 1);
  });

  testWidgets('Mandarin sessions show the Mandarin prompts', (tester) async {
    final schedule = _schedule(LanguageCode.zh);
    final r = _Round(tester, schedule, LanguageCode.zh, _FakeAudio());
    await r.start();
    await r.pressStart();
    expect(find.text(schedule.first.item.prompt), findsOneWidget);
    expect(schedule.first.item.id, startsWith('lit_zh_'));
  });
}
