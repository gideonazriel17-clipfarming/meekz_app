import 'provisional_thresholds.dart';
import 'session_scheduler.dart';

/// One answer given to one scheduled slot.
class QuestionAnswer {
  const QuestionAnswer({
    required this.slot,
    required this.selectedOption,
    required this.answeredBeforeAudioEnded,
  });

  final ScheduledItem slot;

  /// The option text chosen, or null if skipped or timed out.
  final String? selectedOption;

  /// True if the answer arrived before the spoken prompt finished.
  final bool answeredBeforeAudioEnded;
}

/// How consistently the repeated items were answered.
class RepeatedPairCheck {
  const RepeatedPairCheck({
    required this.comparablePairs,
    required this.mismatches,
    required this.incompletePairs,
  });

  /// Pairs where both showings were answered.
  final int comparablePairs;

  /// Comparable pairs where the two answers differ.
  final int mismatches;

  /// Pairs that cannot be compared: a showing was skipped or not reached.
  final int incompletePairs;

  /// Share of comparable pairs answered the same way both times, or null
  /// when there is nothing to compare.
  double? get consistencyScore => comparablePairs == 0
      ? null
      : (comparablePairs - mismatches) / comparablePairs;
}

/// Compares each repeated item with its first showing, using the explicit
/// `pairId` (not the item ID), by the option text chosen (not the button
/// position, because a repeat shows the options in a new order).
///
/// Answering the same wrong option twice is consistent, not a mismatch.
/// Throws [ArgumentError] if a slot was answered more than once.
RepeatedPairCheck checkRepeatedPairs(List<QuestionAnswer> answers) {
  _requireOneAnswerPerSlot(answers);

  final byPair = <String, Map<SlotKind, QuestionAnswer>>{};
  final allPairs = <String>{};
  for (final answer in answers) {
    final pairId = answer.slot.pairId;
    if (pairId == null) {
      continue;
    }
    allPairs.add(pairId);
    (byPair[pairId] ??= {})[answer.slot.kind] = answer;
  }

  var comparable = 0;
  var mismatches = 0;
  var incomplete = 0;
  for (final pairId in allPairs) {
    final first = byPair[pairId]![SlotKind.scored]?.selectedOption;
    final second = byPair[pairId]![SlotKind.repeat]?.selectedOption;
    if (first == null || second == null) {
      incomplete++;
    } else {
      comparable++;
      if (first != second) {
        mismatches++;
      }
    }
  }
  return RepeatedPairCheck(
    comparablePairs: comparable,
    mismatches: mismatches,
    incompletePairs: incomplete,
  );
}

/// Why a result was marked as possibly random responding.
enum RandomResponseReason {
  repeatedPairMismatch,
  answersBeforeAudioEnded,
}

class QuestionFlagResult {
  const QuestionFlagResult({
    required this.mismatches,
    required this.earlyAnswers,
    required this.reasons,
  });

  final int mismatches;
  final int earlyAnswers;
  final List<RandomResponseReason> reasons;

  bool get flagged => reasons.isNotEmpty;
}

/// The revised (approved, provisional) random-response rule for question
/// items: flag if at least [ProvisionalThresholds.questionPairMismatchesForFlag]
/// repeated pairs mismatch, or at least
/// [ProvisionalThresholds.questionAnswersBeforeAudioEndForFlag] scored
/// answers arrive before the spoken prompt ends. Practice answers and skips
/// never count as early answers.
QuestionFlagResult questionRandomResponseFlag(List<QuestionAnswer> answers) {
  final pairs = checkRepeatedPairs(answers);
  final early = answers
      .where((a) =>
          a.slot.kind != SlotKind.practice &&
          a.selectedOption != null &&
          a.answeredBeforeAudioEnded)
      .length;

  return QuestionFlagResult(
    mismatches: pairs.mismatches,
    earlyAnswers: early,
    reasons: [
      if (pairs.mismatches >=
          ProvisionalThresholds.questionPairMismatchesForFlag)
        RandomResponseReason.repeatedPairMismatch,
      if (early >= ProvisionalThresholds.questionAnswersBeforeAudioEndForFlag)
        RandomResponseReason.answersBeforeAudioEnded,
    ],
  );
}

void _requireOneAnswerPerSlot(List<QuestionAnswer> answers) {
  final seen = <int>{};
  for (final answer in answers) {
    if (!seen.add(answer.slot.position)) {
      throw ArgumentError.value(
        answer.slot.position,
        'answers',
        'has more than one answer for this slot',
      );
    }
  }
}
