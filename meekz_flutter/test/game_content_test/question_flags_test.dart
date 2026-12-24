import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/item_banks.dart';
import 'package:meekz/game_content/provisional_thresholds.dart';
import 'package:meekz/game_content/question_flags.dart';
import 'package:meekz/game_content/session_scheduler.dart';
import 'package:meekz/models/app_enums.dart';

void main() {
  final session = SessionScheduler.build(
    itemBankFor(LanguageCode.en, ScreeningDomain.literacy),
    Random(11),
  );

  /// Answers every slot correctly, after the audio, unless overridden.
  List<QuestionAnswer> answers({
    Map<int, String?> selected = const {},
    Set<int> early = const {},
  }) {
    return [
      for (final slot in session)
        QuestionAnswer(
          slot: slot,
          selectedOption: selected.containsKey(slot.position)
              ? selected[slot.position]
              : slot.item.correctOption,
          answeredBeforeAudioEnded: early.contains(slot.position),
        ),
    ];
  }

  List<ScheduledItem> repeats() =>
      session.where((s) => s.kind == SlotKind.repeat).toList();

  /// A wrong option for [slot].
  String wrong(ScheduledItem slot) =>
      slot.item.options.firstWhere((o) => o != slot.item.correctOption);

  group('provisional thresholds (pinned so any change is deliberate)', () {
    test('question-item flag thresholds', () {
      expect(ProvisionalThresholds.questionPairMismatchesForFlag, 2);
      expect(ProvisionalThresholds.questionAnswersBeforeAudioEndForFlag, 3);
    });

    test('report explanation: slow answer threshold (describes only)', () {
      expect(ProvisionalThresholds.slowAnswerMs, 5000);
    });
  });

  group('checkRepeatedPairs', () {
    test('consistent answers: no mismatches, consistency 1.0', () {
      final check = checkRepeatedPairs(answers());
      expect(check.comparablePairs, 3);
      expect(check.mismatches, 0);
      expect(check.incompletePairs, 0);
      expect(check.consistencyScore, 1.0);
    });

    test('compares the option chosen, not the button position', () {
      // The repeat shows the options in a different order, so the same
      // answer sits at a different position; it must still match.
      final repeat = repeats().first;
      final original = session.firstWhere(
          (s) => s.kind == SlotKind.scored && s.pairId == repeat.pairId);
      expect(repeat.displayedOptions, isNot(original.displayedOptions));
      final check = checkRepeatedPairs(answers());
      expect(check.mismatches, 0);
    });

    test('a changed answer on the repeat is a mismatch', () {
      final r = repeats();
      final check = checkRepeatedPairs(answers(selected: {
        r[0].position: wrong(r[0]),
      }));
      expect(check.mismatches, 1);
      expect(check.consistencyScore, closeTo(2 / 3, 1e-9));
    });

    test('the same wrong answer twice is consistent (not a mismatch)', () {
      final repeat = repeats().first;
      final original = session.firstWhere(
          (s) => s.kind == SlotKind.scored && s.pairId == repeat.pairId);
      final check = checkRepeatedPairs(answers(selected: {
        original.position: wrong(original),
        repeat.position: wrong(repeat),
      }));
      expect(check.mismatches, 0);
    });

    test('a skipped showing makes the pair incomplete, not a mismatch', () {
      final r = repeats();
      final check = checkRepeatedPairs(answers(selected: {r[0].position: null}));
      expect(check.comparablePairs, 2);
      expect(check.incompletePairs, 1);
      expect(check.mismatches, 0);
    });

    test('a repeat that was never reached makes the pair incomplete', () {
      final lastRepeat = repeats().last;
      final cut = answers().where((a) => a.slot.position < lastRepeat.position);
      final check = checkRepeatedPairs(cut.toList());
      expect(check.incompletePairs, 1);
      expect(check.comparablePairs, 2);
    });

    test('no comparable pairs: consistency is unknown (null)', () {
      final r = repeats();
      final check = checkRepeatedPairs(answers(selected: {
        for (final slot in r) slot.position: null,
      }));
      expect(check.comparablePairs, 0);
      expect(check.consistencyScore, isNull);
    });

    test('rejects two answers for the same slot', () {
      final all = answers();
      expect(() => checkRepeatedPairs([...all, all.first]), throwsArgumentError);
    });
  });

  group('questionRandomResponseFlag', () {
    test('careful answering: not flagged', () {
      final result = questionRandomResponseFlag(answers());
      expect(result.flagged, isFalse);
      expect(result.reasons, isEmpty);
    });

    test('ONE mismatched pair is no longer enough (the old rule flagged this)',
        () {
      final r = repeats();
      final result = questionRandomResponseFlag(
          answers(selected: {r[0].position: wrong(r[0])}));
      expect(result.mismatches, 1);
      expect(result.flagged, isFalse);
    });

    test('2 of 3 mismatched pairs: flagged', () {
      final r = repeats();
      final result = questionRandomResponseFlag(answers(selected: {
        r[0].position: wrong(r[0]),
        r[1].position: wrong(r[1]),
      }));
      expect(result.flagged, isTrue);
      expect(result.reasons, [RandomResponseReason.repeatedPairMismatch]);
    });

    test('2 answers before the audio ends: not flagged; 3: flagged', () {
      final scored =
          session.where((s) => s.kind != SlotKind.practice).toList();
      expect(
        questionRandomResponseFlag(answers(early: {
          scored[0].position,
          scored[1].position,
        })).flagged,
        isFalse,
      );
      final result = questionRandomResponseFlag(answers(early: {
        scored[0].position,
        scored[1].position,
        scored[2].position,
      }));
      expect(result.earlyAnswers, 3);
      expect(result.flagged, isTrue);
      expect(result.reasons, [RandomResponseReason.answersBeforeAudioEnded]);
    });

    test('early answers on practice items do not count', () {
      final practice =
          session.where((s) => s.kind == SlotKind.practice).map((s) => s.position);
      final scored = session.firstWhere((s) => s.kind == SlotKind.scored);
      final result = questionRandomResponseFlag(
          answers(early: {...practice, scored.position}));
      expect(result.earlyAnswers, 1);
      expect(result.flagged, isFalse);
    });

    test('a skip is never an early answer', () {
      final scored =
          session.where((s) => s.kind == SlotKind.scored).take(3).toList();
      final result = questionRandomResponseFlag(answers(
        selected: {for (final s in scored) s.position: null},
        early: {for (final s in scored) s.position},
      ));
      expect(result.earlyAnswers, 0);
      expect(result.flagged, isFalse);
    });

    test('both reasons are reported when both apply', () {
      final r = repeats();
      final scored =
          session.where((s) => s.kind == SlotKind.scored).take(3).toList();
      final result = questionRandomResponseFlag(answers(
        selected: {
          r[0].position: wrong(r[0]),
          r[1].position: wrong(r[1]),
        },
        early: {for (final s in scored) s.position},
      ));
      expect(result.reasons, [
        RandomResponseReason.repeatedPairMismatch,
        RandomResponseReason.answersBeforeAudioEnded,
      ]);
    });
  });
}
