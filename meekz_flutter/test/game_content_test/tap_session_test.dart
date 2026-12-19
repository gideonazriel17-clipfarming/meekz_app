import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/session_scheduler.dart';
import 'package:meekz/game_content/tap_errors.dart';
import 'package:meekz/game_content/tap_session.dart';
import 'package:meekz/game_content/tap_target_items.dart';
import 'package:meekz/models/app_enums.dart';

/// Answers every slot of [plan]: [pick] returns the tile ID (or count) to
/// choose, or null to skip; defaults to the right answer.
List<TapTrialRecord> _play(
  TapSessionPlan plan, {
  String? Function(TapItem item, ScheduledItem slot)? pick,
  int responseTimeMs = 1200,
}) {
  return [
    for (final round in plan.rounds)
      for (final slot in round.schedule)
        TapTrialRecord(
          game: round.bank.game,
          slot: slot,
          tapItem: round.itemFor(slot),
          selected: pick == null
              ? round.itemFor(slot).correctAnswer
              : pick(round.itemFor(slot), slot),
          responseTimeMs: responseTimeMs,
          answeredBeforeAudioEnded: false,
        ),
  ];
}

void main() {
  group('TapSessionPlan', () {
    for (final language in LanguageCode.values) {
      for (final domain in [ScreeningDomain.literacy, ScreeningDomain.numeracy]) {
        test('${language.name} ${domain.name}: positions are unique and run '
            '0..n-1 across all rounds (50 seeds)', () {
          for (var seed = 0; seed < 50; seed++) {
            final plan = TapSessionPlan.build(language, domain, Random(seed));
            final positions = plan.allSlots.map((s) => s.position).toList();
            expect(positions, List.generate(positions.length, (i) => i));
          }
        });
      }
    }

    test('literacy has 2 rounds (2 practice + 11 scored + 3 repeats)', () {
      final plan = TapSessionPlan.build(
          LanguageCode.en, ScreeningDomain.literacy, Random(1));
      expect(plan.rounds, hasLength(2));
      expect(plan.practiceCount, 2);
      expect(plan.allSlots.where((s) => s.kind == SlotKind.scored), hasLength(11));
      expect(plan.allSlots.where((s) => s.kind == SlotKind.repeat), hasLength(3));
      expect(plan.scoredSlotCount, 14);
      expect(plan.gameType, 'sound_catcher');
    });

    test('numeracy has 3 rounds (4 practice + 27 scored + 3 repeats)', () {
      final plan = TapSessionPlan.build(
          LanguageCode.en, ScreeningDomain.numeracy, Random(1));
      expect(plan.rounds.map((r) => r.bank.game),
          [TapGame.whichHasMore, TapGame.tapObjects, TapGame.tapNumber]);
      expect(plan.practiceCount, 4);
      expect(plan.allSlots.where((s) => s.kind == SlotKind.scored), hasLength(27));
      expect(plan.allSlots.where((s) => s.kind == SlotKind.repeat), hasLength(3));
      expect(plan.gameType, 'number_games');
    });

    test('tile order is shuffled between children (not always authored order)',
        () {
      final orders = <String>{};
      for (var seed = 0; seed < 20; seed++) {
        final plan = TapSessionPlan.build(
            LanguageCode.en, ScreeningDomain.literacy, Random(seed));
        final b = plan.allSlots.firstWhere((s) => s.item.id == 'snd_en_b');
        orders.add(b.displayedOptions.join());
      }
      expect(orders.length, greaterThan(1));
    });

    test('attention is refused (it keeps go/no-go)', () {
      expect(
          () => TapSessionPlan.build(
              LanguageCode.en, ScreeningDomain.attention, Random(1)),
          throwsArgumentError);
    });
  });

  group('scoreTapSession', () {
    final literacy =
        TapSessionPlan.build(LanguageCode.en, ScreeningDomain.literacy, Random(3));

    test('all correct: the existing gameResults fields come out as before', () {
      final result = scoreTapSession(trials: _play(literacy), inactivityCount: 0);
      final s = result.scores;
      expect(s.totalQuestions, 11);
      expect(s.correctAnswers, 11);
      expect(s.incorrectAnswers, 0);
      expect(s.averageResponseTimeMs, 1200);
      expect(s.missedPrompts, 0);
      expect(s.repeatedErrors, 0);
      expect(s.completionRate, 1.0);
      expect(s.consistencyScore, 1.0);
      expect(s.randomResponseFlag, isFalse);
      expect(result.errorTypeCounts, isEmpty);
    });

    test('practice answers never count', () {
      final result = scoreTapSession(
        trials: _play(literacy,
            pick: (item, slot) => slot.kind == SlotKind.practice
                ? 'wrong'
                : item.correctAnswer),
        inactivityCount: 0,
      );
      expect(result.scores.correctAnswers, 11);
      expect(result.errorTypeCounts, isEmpty);
    });

    test('error types are counted on first showings and add up to the '
        'incorrect answers', () {
      final result = scoreTapSession(
        trials: _play(literacy, pick: (item, slot) {
          if (slot.kind == SlotKind.practice) return item.correctAnswer;
          return switch (item.id) {
            'snd_en_b' => 'd', // reversal (first showing and repeat)
            'snd_en_p' => 'b', // inversion
            'snd_en_s' => 'f', // other letter
            'pic_en_k' => 'hat', // other picture
            _ => item.correctAnswer,
          };
        }),
        inactivityCount: 0,
      );
      expect(result.errorTypeCounts, {
        'letter_reversal': 1,
        'letter_inversion': 1,
        'other_letter': 1,
        'other_picture': 1,
      });
      expect(result.errorTypeCounts.values.fold<int>(0, (a, b) => a + b),
          result.scores.incorrectAnswers);
      // The repeat of snd_en_b was also wrong: it is a repeated error, as
      // before, but it is not counted twice as an error type.
      expect(result.scores.repeatedErrors, 1);
    });

    test('a b/d reversal is weighted exactly like any other error', () {
      ScoresSnapshot scoresWith(String item, String chosen) {
        final r = scoreTapSession(
          trials: _play(literacy,
              pick: (i, slot) => slot.kind == SlotKind.scored && i.id == item
                  ? chosen
                  : i.correctAnswer),
          inactivityCount: 0,
        );
        return ScoresSnapshot(r.scores.toGameResultFields(),
            r.scores.completionRate, r.scores.consistencyScore);
      }

      // None of these items is repeated, so consistency stays the same and
      // only the kind of error differs.
      final reversal = scoresWith('snd_en_p', 'q'); // p tapped as q
      final otherLetter = scoresWith('snd_en_s', 'f'); // s tapped as f
      final otherPicture = scoresWith('pic_en_k', 'hat');
      expect(reversal, otherLetter);
      expect(reversal, otherPicture);
      expect(reversal.fields['incorrectAnswers'], 1);
    });

    test('response times: one per answered first showing, in order', () {
      var t = 1000;
      final trials = [
        for (final r in _play(literacy))
          TapTrialRecord(
            game: r.game,
            slot: r.slot,
            tapItem: r.tapItem,
            selected: r.selected,
            responseTimeMs: t += 100,
            answeredBeforeAudioEnded: false,
          ),
      ];
      final result = scoreTapSession(trials: trials, inactivityCount: 0);
      final expected = [
        for (final r in trials)
          if (r.slot.kind == SlotKind.scored) r.responseTimeMs,
      ];
      expect(result.responseTimesMs, expected);
      expect(result.responseTimesMs, hasLength(11));
    });

    test('extra fields: design tag, error counts, response times and every '
        'trial (unscored detail for the report)', () {
      final result = scoreTapSession(
        trials: _play(literacy,
            pick: (i, slot) =>
                i.id == 'snd_en_d' && slot.kind == SlotKind.scored
                    ? 'b'
                    : i.correctAnswer),
        inactivityCount: 2,
      );
      final extra = result.extraFields();
      expect(extra['gameDesign'], 'tap_target_v1');
      expect(extra['errorTypeCounts'], {'letter_reversal': 1});
      expect(extra['responseTimesMs'], hasLength(11));
      final trials = extra['trials'] as List<Map<String, Object?>>;
      expect(trials, hasLength(literacy.allSlots.length));
      final dTrial = trials.firstWhere(
          (t) => t['item'] == 'snd_en_d' && t['kind'] == 'scored');
      expect(dTrial, {
        'round': 'soundCatcherLetters',
        'item': 'snd_en_d',
        'kind': 'scored',
        'target': 'd',
        'chosen': 'b',
        'correct': false,
        'responseTimeMs': 1200,
        'early': false,
        'errorType': 'letter_reversal',
      });
      // Nothing that identifies a child is stored in a trial.
      for (final t in trials) {
        expect(t.keys, everyElement(isIn([
          'round', 'item', 'kind', 'target', 'chosen', 'correct',
          'responseTimeMs', 'early', 'errorType', 'tapTimesMs',
          'completionTimeMs',
        ])));
      }
      // None of the extra fields has the name of a scored field.
      expect(extra.keys.toSet().intersection(
              result.scores.toGameResultFields().keys.toSet()),
          isEmpty);
    });

    test('counting trials keep every tap time and the time to the tick', () {
      final numeracy = TapSessionPlan.build(
          LanguageCode.en, ScreeningDomain.numeracy, Random(5));
      final trials = [
        for (final r in _play(numeracy))
          if (r.game == TapGame.tapObjects)
            TapTrialRecord(
              game: r.game,
              slot: r.slot,
              tapItem: r.tapItem,
              selected: r.selected,
              responseTimeMs: 900,
              answeredBeforeAudioEnded: false,
              tapTimesMs: const [900, 1500, 2100],
              completionTimeMs: 2800,
            )
          else
            r,
      ];
      final result = scoreTapSession(trials: trials, inactivityCount: 0);
      final counting = (result.extraFields()['trials'] as List<Map<String, Object?>>)
          .where((t) => t['round'] == 'tapObjects')
          .toList();
      expect(counting, isNotEmpty);
      for (final t in counting) {
        expect(t['tapTimesMs'], [900, 1500, 2100]);
        expect(t['completionTimeMs'], 2800);
      }
    });

    test('the approved random-response rule is unchanged: 2 of 3 repeated '
        'pairs answered differently sets the flag', () {
      final pairs = literacy.allSlots
          .where((s) => s.kind == SlotKind.repeat)
          .map((s) => s.item.id)
          .toList();
      expect(pairs, hasLength(3));
      String? wrongOnRepeat(TapItem item, ScheduledItem slot, int howMany) {
        if (slot.kind == SlotKind.repeat && pairs.indexOf(item.id) < howMany) {
          return item.tiles.firstWhere((t) => t.id != item.correctAnswer).id;
        }
        return item.correctAnswer;
      }

      final one = scoreTapSession(
          trials: _play(literacy, pick: (i, s) => wrongOnRepeat(i, s, 1)),
          inactivityCount: 0);
      final two = scoreTapSession(
          trials: _play(literacy, pick: (i, s) => wrongOnRepeat(i, s, 2)),
          inactivityCount: 0);
      expect(one.scores.randomResponseFlag, isFalse);
      expect(two.scores.randomResponseFlag, isTrue);
    });
  });
}

/// Compares the scored outcome of two sessions.
class ScoresSnapshot {
  ScoresSnapshot(this.fields, this.completionRate, this.consistencyScore);

  final Map<String, Object> fields;
  final double completionRate;
  final double? consistencyScore;

  @override
  bool operator ==(Object other) =>
      other is ScoresSnapshot &&
      other.completionRate == completionRate &&
      other.consistencyScore == consistencyScore &&
      other.fields.length == fields.length &&
      fields.entries.every((e) => other.fields[e.key] == e.value);

  @override
  int get hashCode => Object.hash(completionRate, consistencyScore);

  @override
  String toString() => '$fields completion=$completionRate '
      'consistency=$consistencyScore';
}
