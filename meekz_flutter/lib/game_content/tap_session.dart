import 'dart:math';

import '../models/app_enums.dart';
import 'question_session.dart';
import 'session_scheduler.dart';
import 'tap_banks.dart';
import 'tap_errors.dart';
import 'tap_target_items.dart';

/// One round of a tap-target session, as it will be played.
class TapRoundPlan {
  const TapRoundPlan({required this.bank, required this.schedule});

  final TapRoundBank bank;

  /// From [SessionScheduler.build]; positions are unique across the whole
  /// session (not just this round), so all rounds can be scored together.
  final List<ScheduledItem> schedule;

  TapItem itemFor(ScheduledItem slot) => bank.itemById(slot.item.id);

  int get practiceCount =>
      schedule.where((s) => s.kind == SlotKind.practice).length;
}

/// The rounds one child plays for one domain.
class TapSessionPlan {
  const TapSessionPlan._({
    required this.language,
    required this.domain,
    required this.rounds,
  });

  final LanguageCode language;
  final ScreeningDomain domain;
  final List<TapRoundPlan> rounds;

  /// Schedules every round of [domain] in [language] (tile order shuffled,
  /// repeats at least 4 trials later) and numbers the slots 0..n-1 across
  /// rounds. Pass a seeded [random] for repeatable sessions.
  ///
  /// Throws [ArgumentError] for the attention-related domain (go/no-go).
  static TapSessionPlan build(
    LanguageCode language,
    ScreeningDomain domain,
    Random random,
  ) {
    var offset = 0;
    final rounds = <TapRoundPlan>[];
    for (final bank in tapRoundsFor(language, domain)) {
      final schedule = SessionScheduler.build(bank.toItemBank(), random);
      rounds.add(TapRoundPlan(
        bank: bank,
        schedule: [
          for (final s in schedule)
            ScheduledItem(
              position: s.position + offset,
              kind: s.kind,
              item: s.item,
              displayedOptions: s.displayedOptions,
              pairId: s.pairId,
            ),
        ],
      ));
      offset += schedule.length;
    }
    return TapSessionPlan._(language: language, domain: domain, rounds: rounds);
  }

  List<ScheduledItem> get allSlots =>
      [for (final round in rounds) ...round.schedule];

  int get practiceCount =>
      rounds.fold(0, (sum, round) => sum + round.practiceCount);

  /// Scored first showings plus repeats.
  int get scoredSlotCount => allSlots.length - practiceCount;

  /// Stored as `gameType` in gameResults.
  String get gameType =>
      domain == ScreeningDomain.literacy ? 'sound_catcher' : 'number_games';
}

/// What happened on one trial.
class TapTrialRecord {
  const TapTrialRecord({
    required this.game,
    required this.slot,
    required this.tapItem,
    required this.selected,
    required this.responseTimeMs,
    required this.answeredBeforeAudioEnded,
    this.tapTimesMs = const [],
    this.completionTimeMs,
  });

  final TapGame game;
  final ScheduledItem slot;
  final TapItem tapItem;

  /// The tile ID tapped (for counting, the number of objects tapped), or
  /// null if skipped.
  final String? selected;

  /// From the end of the spoken prompt to the answer; 0 if the answer came
  /// before the prompt ended. For counting it is the time to the FIRST
  /// object tap, so slow, careful counting is not a missed prompt.
  final int responseTimeMs;
  final bool answeredBeforeAudioEnded;

  /// Counting only: when each object was tapped (ms after the prompt).
  final List<int> tapTimesMs;

  /// Counting only: when the tick was tapped (ms after the prompt).
  final int? completionTimeMs;

  bool get correct => selected == tapItem.correctAnswer;

  TapErrorType? get errorType => classifyTapError(game, tapItem, selected);

  RecordedAnswer toRecordedAnswer() => RecordedAnswer(
        slot: slot,
        selectedOption: selected,
        responseTimeMs: responseTimeMs,
        answeredBeforeAudioEnded: answeredBeforeAudioEnded,
      );

  /// The trial as stored in gameResults `trials` (no child details).
  Map<String, Object?> toMap() => {
        'round': game.name,
        'item': tapItem.id,
        'kind': slot.kind.name,
        'target': tapItem.correctAnswer,
        'chosen': selected,
        'correct': correct,
        'responseTimeMs': responseTimeMs,
        'early': answeredBeforeAudioEnded,
        'errorType': errorType?.id,
        if (game == TapGame.tapObjects) ...{
          'tapTimesMs': tapTimesMs,
          'completionTimeMs': completionTimeMs,
        },
      };
}

/// A finished tap-target session.
class TapSessionResult {
  const TapSessionResult({required this.scores, required this.trials});

  /// The existing gameResults fields, from the existing question-session
  /// rules (the classifier scores these, exactly as before).
  final QuestionSessionResult scores;
  final List<TapTrialRecord> trials;

  Iterable<TapTrialRecord> get _firsts =>
      trials.where((t) => t.slot.kind == SlotKind.scored);

  /// Error types on first showings (like incorrectAnswers), by ID. They add
  /// up to incorrectAnswers. Unscored.
  Map<String, int> get errorTypeCounts {
    final counts = <String, int>{};
    for (final t in _firsts) {
      final type = t.errorType;
      if (type != null) {
        counts[type.id] = (counts[type.id] ?? 0) + 1;
      }
    }
    return counts;
  }

  /// Response time of each answered first showing, in play order. Unscored.
  List<int> get responseTimesMs => [
        for (final t in _firsts)
          if (t.selected != null) t.responseTimeMs,
      ];

  /// Extra gameResults fields for the report. They are NOT scored: the
  /// classifier reads only the existing fields.
  Map<String, Object> extraFields() => {
        'gameDesign': 'tap_target_v1',
        'errorTypeCounts': errorTypeCounts,
        'responseTimesMs': responseTimesMs,
        'trials': [for (final t in trials) t.toMap()],
      };
}

/// Scores a finished tap-target session with the existing question-session
/// rules ([scoreQuestionSession]): the same gameResults fields, the same
/// 8 s missed-prompt rule and the same approved random-response rule.
TapSessionResult scoreTapSession({
  required List<TapTrialRecord> trials,
  required int inactivityCount,
}) {
  return TapSessionResult(
    scores: scoreQuestionSession(
      answers: [for (final t in trials) t.toRecordedAnswer()],
      inactivityCount: inactivityCount,
    ),
    trials: List.unmodifiable(trials),
  );
}
