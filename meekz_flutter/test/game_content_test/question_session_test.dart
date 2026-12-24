import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/item_banks.dart';
import 'package:meekz/game_content/question_flags.dart';
import 'package:meekz/game_content/question_session.dart';
import 'package:meekz/game_content/session_scheduler.dart';
import 'package:meekz/models/app_enums.dart';

void main() {
  final session = SessionScheduler.build(
    itemBankFor(LanguageCode.en, ScreeningDomain.literacy),
    Random(21),
  );
  final practice = session.where((s) => s.kind == SlotKind.practice).toList();
  final firsts = session.where((s) => s.kind == SlotKind.scored).toList();
  final repeats = session.where((s) => s.kind == SlotKind.repeat).toList();

  String wrong(ScheduledItem slot) =>
      slot.item.options.firstWhere((o) => o != slot.item.correctOption);

  /// Every slot answered correctly in 1000 ms after the audio, unless
  /// overridden by position.
  List<RecordedAnswer> answers({
    Map<int, String?> selected = const {},
    Map<int, int> ms = const {},
    Set<int> early = const {},
  }) =>
      [
        for (final slot in session)
          RecordedAnswer(
            slot: slot,
            selectedOption: selected.containsKey(slot.position)
                ? selected[slot.position]
                : slot.item.correctOption,
            responseTimeMs: ms[slot.position] ?? 1000,
            answeredBeforeAudioEnded: early.contains(slot.position),
          ),
      ];

  QuestionSessionResult score(List<RecordedAnswer> a, {int inactivity = 0}) =>
      scoreQuestionSession(answers: a, inactivityCount: inactivity);

  test('design settings are pinned', () {
    expect(QuestionDesign.missedPromptMs, 8000);
    expect(QuestionDesign.inactivityMs, 10000);
    expect(QuestionDesign.practiceFeedbackMs, 1500);
    expect(QuestionDesign.betweenItemsMs, 300);
  });

  test('the test session has 2 practice, 10 first showings and 3 repeats', () {
    expect(practice, hasLength(2));
    expect(firsts, hasLength(10));
    expect(repeats, hasLength(3));
  });

  test('a fully correct session: 10 questions, all correct, consistent', () {
    final r = score(answers());
    expect(r.totalQuestions, 10);
    expect(r.correctAnswers, 10);
    expect(r.incorrectAnswers, 0);
    expect(r.missedPrompts, 0);
    expect(r.repeatedErrors, 0);
    expect(r.averageResponseTimeMs, 1000);
    expect(r.completionRate, 1.0);
    expect(r.consistencyScore, 1.0);
    expect(r.randomResponseFlag, isFalse);
  });

  test('practice answers never count, however they were answered', () {
    final r = score(answers(
      selected: {for (final p in practice) p.position: null},
      ms: {for (final p in practice) p.position: 60000},
      early: {for (final p in practice) p.position},
    ));
    expect(r.totalQuestions, 10);
    expect(r.correctAnswers, 10);
    expect(r.missedPrompts, 0);
    expect(r.randomResponseFlag, isFalse);
  });

  test('counts come from first showings only; repeats do not add questions',
      () {
    final r = score(answers(selected: {
      firsts[0].position: wrong(firsts[0]),
      firsts[1].position: null, // skipped
      repeats[0].position: wrong(repeats[0]),
    }));
    expect(r.totalQuestions, 10);
    expect(r.correctAnswers, 8);
    expect(r.incorrectAnswers, 1); // a skip is not an incorrect answer
    expect(r.missedPrompts, 1); // the skip
  });

  test('a skip or an answer taking 8 s or more is a missed prompt', () {
    final r = score(answers(
      selected: {firsts[0].position: null},
      ms: {firsts[1].position: 8000, firsts[2].position: 7999},
    ));
    expect(r.missedPrompts, 2);
    // Completion: answered within 8 s, out of 10.
    expect(r.completionRate, 0.8);
  });

  test('average response time uses answered first showings only', () {
    final r = score(answers(
      selected: {firsts[0].position: null},
      ms: {
        firsts[0].position: 90000, // skipped: ignored
        firsts[1].position: 2001,
        repeats[0].position: 90000, // repeat: ignored
      },
    ));
    // (8 x 1000 + 2001) / 9 = 1111.2 -> 1111
    expect(r.averageResponseTimeMs, 1111);
  });

  test('average response time is 0 when every first showing is skipped', () {
    final r = score(
        answers(selected: {for (final f in firsts) f.position: null}));
    expect(r.averageResponseTimeMs, 0);
    expect(r.correctAnswers, 0);
    expect(r.completionRate, 0.0);
  });

  test('repeatedErrors counts repeat showings not answered correctly', () {
    final r = score(answers(selected: {
      repeats[0].position: wrong(repeats[0]),
      repeats[1].position: null,
    }));
    expect(r.repeatedErrors, 2);
  });

  test('one changed answer does not set the flag; two do (approved rule)', () {
    final one = score(answers(selected: {repeats[0].position: wrong(repeats[0])}));
    expect(one.consistencyScore, closeTo(2 / 3, 1e-9));
    expect(one.randomResponseFlag, isFalse);

    final two = score(answers(selected: {
      repeats[0].position: wrong(repeats[0]),
      repeats[1].position: wrong(repeats[1]),
    }));
    expect(two.randomResponseFlag, isTrue);
    expect(two.flag.reasons, [RandomResponseReason.repeatedPairMismatch]);
  });

  test('the same wrong answer twice is consistent', () {
    final pairId = repeats[0].pairId;
    final first = firsts.firstWhere((f) => f.pairId == pairId);
    final r = score(answers(selected: {
      first.position: wrong(first),
      repeats[0].position: wrong(first),
    }));
    expect(r.consistencyScore, 1.0);
  });

  test('three scored answers before the audio ends set the flag', () {
    final two = score(answers(early: {firsts[0].position, firsts[1].position}));
    expect(two.randomResponseFlag, isFalse);
    final three = score(answers(early: {
      firsts[0].position,
      firsts[1].position,
      repeats[0].position,
    }));
    expect(three.flag.reasons, [RandomResponseReason.answersBeforeAudioEnded]);
  });

  test('consistency is null when no pair can be compared', () {
    final r = score(
        answers(selected: {for (final x in repeats) x.position: null}));
    expect(r.consistencyScore, isNull);
  });

  test('inactivity is passed through', () {
    expect(score(answers(), inactivity: 3).inactivityCount, 3);
  });

  test('the result maps onto the saveGameResult fields', () {
    final r = score(answers(selected: {firsts[0].position: wrong(firsts[0])}));
    expect(r.correctAnswers + r.incorrectAnswers,
        lessThanOrEqualTo(r.totalQuestions));
    expect(r.toGameResultFields(), {
      'totalQuestions': 10,
      'correctAnswers': 9,
      'incorrectAnswers': 1,
      'averageResponseTimeMs': 1000,
      'missedPrompts': 0,
      'inactivityCount': 0,
      'repeatedErrors': 0,
      'randomResponseFlag': false,
    });
  });

  group('rejects malformed input', () {
    test('no scored answers', () {
      expect(
        () => score([
          for (final p in practice)
            RecordedAnswer(
              slot: p,
              selectedOption: null,
              responseTimeMs: 0,
              answeredBeforeAudioEnded: false,
            ),
        ]),
        throwsArgumentError,
      );
    });

    test('negative inactivity', () {
      expect(() => score(answers(), inactivity: -1), throwsArgumentError);
    });

    test('negative response time', () {
      expect(() => score(answers(ms: {firsts[0].position: -1})),
          throwsArgumentError);
    });

    test('two answers for one slot', () {
      final a = answers();
      expect(() => score([...a, a.last]), throwsArgumentError);
    });
  });
}
