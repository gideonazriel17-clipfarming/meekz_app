import 'question_flags.dart';
import 'session_scheduler.dart';

/// Design settings for the question games (literacy and numeracy).
abstract final class QuestionDesign {
  /// A scored answer taking this long or longer (counted from the end of the
  /// spoken prompt) is a missed prompt. Same 8 s rule as the earlier game.
  static const int missedPromptMs = 8000;

  /// One inactivity count per full stretch of this long with no answer.
  static const int inactivityMs = 10000;

  /// How long practice feedback stays on screen.
  static const int practiceFeedbackMs = 1500;

  /// Short pause between items, so a double tap cannot answer the next item.
  static const int betweenItemsMs = 300;
}

/// One answer given in a question session.
class RecordedAnswer {
  const RecordedAnswer({
    required this.slot,
    required this.selectedOption,
    required this.responseTimeMs,
    required this.answeredBeforeAudioEnded,
  });

  final ScheduledItem slot;

  /// The option text chosen, or null if skipped.
  final String? selectedOption;

  /// From the end of the spoken prompt to the answer (0 if the answer came
  /// before the prompt ended).
  final int responseTimeMs;
  final bool answeredBeforeAudioEnded;

  bool get skipped => selectedOption == null;
  bool get isCorrect => selectedOption == slot.item.correctOption;

  QuestionAnswer toQuestionAnswer() => QuestionAnswer(
        slot: slot,
        selectedOption: selectedOption,
        answeredBeforeAudioEnded: answeredBeforeAudioEnded,
      );
}

/// A question session's result, mapped onto the existing gameResults fields.
///
/// Mapping (practice answers never count):
/// - totalQuestions: first showings of the scored items (10 per session);
///   repeats check consistency and do not add questions.
/// - correctAnswers / incorrectAnswers: first showings answered right /
///   wrong (a skip is neither).
/// - averageResponseTimeMs: mean over answered first showings (0 if none).
/// - missedPrompts: first showings skipped or answered after 8 s or more.
/// - repeatedErrors: repeat showings not answered correctly (as before).
/// - randomResponseFlag: the approved question-item rule
///   ([questionRandomResponseFlag]).
/// - completionRate: first showings answered within 8 s, out of total.
/// - consistencyScore: share of comparable repeated pairs answered the same
///   way both times (null when none can be compared).
class QuestionSessionResult {
  const QuestionSessionResult({
    required this.totalQuestions,
    required this.correctAnswers,
    required this.incorrectAnswers,
    required this.averageResponseTimeMs,
    required this.missedPrompts,
    required this.inactivityCount,
    required this.repeatedErrors,
    required this.completionRate,
    required this.consistencyScore,
    required this.flag,
  });

  final int totalQuestions;
  final int correctAnswers;
  final int incorrectAnswers;
  final int averageResponseTimeMs;
  final int missedPrompts;
  final int inactivityCount;
  final int repeatedErrors;
  final double completionRate;
  final double? consistencyScore;
  final QuestionFlagResult flag;

  bool get randomResponseFlag => flag.flagged;

  /// The values to pass to `GameResultService.saveGameResult`, by parameter
  /// name (completionRate and consistencyScore are passed separately).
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

/// Scores a finished question session. Throws [ArgumentError] if there is no
/// scored answer, a slot was answered twice, or a time or count is negative.
QuestionSessionResult scoreQuestionSession({
  required List<RecordedAnswer> answers,
  required int inactivityCount,
}) {
  if (inactivityCount < 0) {
    throw ArgumentError.value(inactivityCount, 'inactivityCount');
  }
  final seen = <int>{};
  for (final a in answers) {
    if (!seen.add(a.slot.position)) {
      throw ArgumentError.value(
          a.slot.position, 'answers', 'has more than one answer for this slot');
    }
    if (a.responseTimeMs < 0) {
      throw ArgumentError.value(
          a.responseTimeMs, 'responseTimeMs', 'must not be negative');
    }
  }

  final firsts = answers.where((a) => a.slot.kind == SlotKind.scored).toList();
  final repeats = answers.where((a) => a.slot.kind == SlotKind.repeat).toList();
  if (firsts.isEmpty) {
    throw ArgumentError('A question session needs at least one scored answer.');
  }

  bool late(RecordedAnswer a) =>
      a.responseTimeMs >= QuestionDesign.missedPromptMs;

  final answered = firsts.where((a) => !a.skipped).toList();
  final timeTotal = answered.fold<int>(0, (sum, a) => sum + a.responseTimeMs);

  return QuestionSessionResult(
    totalQuestions: firsts.length,
    correctAnswers: firsts.where((a) => a.isCorrect).length,
    incorrectAnswers: answered.where((a) => !a.isCorrect).length,
    averageResponseTimeMs:
        answered.isEmpty ? 0 : (timeTotal / answered.length).round(),
    missedPrompts: firsts.where((a) => a.skipped || late(a)).length,
    inactivityCount: inactivityCount,
    repeatedErrors: repeats.where((a) => !a.isCorrect).length,
    completionRate:
        answered.where((a) => !late(a)).length / firsts.length,
    consistencyScore: checkRepeatedPairs(
      answers.map((a) => a.toQuestionAnswer()).toList(),
    ).consistencyScore,
    flag: questionRandomResponseFlag(
      answers.map((a) => a.toQuestionAnswer()).toList(),
    ),
  );
}
