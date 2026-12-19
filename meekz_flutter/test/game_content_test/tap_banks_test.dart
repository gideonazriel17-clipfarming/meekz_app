import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/game_item.dart';
import 'package:meekz/game_content/session_scheduler.dart';
import 'package:meekz/game_content/tap_banks.dart';
import 'package:meekz/game_content/tap_target_items.dart';
import 'package:meekz/models/app_enums.dart';

const _forbiddenWords = [
  'diagnos',
  'disorder',
  'dyslexia',
  'dyscalculia',
  'adhd',
  'disability',
  'normal',
  'abnormal',
  'severe',
];

final _cjk = RegExp(r'[\u4e00-\u9fff]');

void main() {
  group('round order per domain', () {
    for (final language in LanguageCode.values) {
      test('${language.name} literacy is Sound Catcher: letters, then pictures',
          () {
        expect(
          tapRoundsFor(language, ScreeningDomain.literacy).map((b) => b.game),
          [TapGame.soundCatcherLetters, TapGame.soundCatcherPictures],
        );
      });

      test('${language.name} numeracy: which has more, count, find the number',
          () {
        expect(
          tapRoundsFor(language, ScreeningDomain.numeracy).map((b) => b.game),
          [TapGame.whichHasMore, TapGame.tapObjects, TapGame.tapNumber],
        );
      });
    }

    test('the attention-related domain has no tap rounds (it keeps go/no-go)',
        () {
      expect(() => tapRoundsFor(LanguageCode.en, ScreeningDomain.attention),
          throwsArgumentError);
    });
  });

  test('every bank belongs to the domain of its game', () {
    for (final bank in allTapRoundBanks) {
      expect(bank.domain, bank.game.domain, reason: bank.game.name);
    }
    expect(allTapRoundBanks, hasLength(LanguageCode.values.length * 5));
  });

  test('item IDs are unique across every bank and file-system safe', () {
    final ids = [
      for (final bank in allTapRoundBanks)
        for (final item in [...bank.practiceItems, ...bank.scoredItems]) item.id,
    ];
    expect(ids.toSet(), hasLength(ids.length));
    for (final id in ids) {
      expect(id, matches(RegExp(r'^[a-z0-9_]+$')), reason: id);
    }
  });

  test('prompt clip IDs are file-system safe and name the language', () {
    for (final bank in allTapRoundBanks) {
      for (final item in [...bank.practiceItems, ...bank.scoredItems]) {
        expect(item.promptClipId, matches(RegExp(r'^[a-z0-9_]+$')));
        expect(item.promptClipId, contains('_${bank.language.name}_'),
            reason: item.id);
      }
    }
  });

  test('a shared prompt clip always has the same text', () {
    final textByClip = <String, String>{};
    for (final bank in allTapRoundBanks) {
      for (final item in [...bank.practiceItems, ...bank.scoredItems]) {
        final previous = textByClip.putIfAbsent(item.promptClipId, () => item.prompt);
        expect(previous, item.prompt, reason: item.promptClipId);
      }
    }
  });

  test('tiles are unique within an item and the answer is well formed', () {
    for (final bank in allTapRoundBanks) {
      for (final item in [...bank.practiceItems, ...bank.scoredItems]) {
        final tileIds = item.tiles.map((t) => t.id).toList();
        expect(tileIds.toSet(), hasLength(tileIds.length), reason: item.id);
        if (bank.game == TapGame.tapObjects) {
          final objects =
              item.tiles.where((t) => t.kind == TileKind.object).length;
          expect(item.targetCount, isNotNull, reason: item.id);
          expect(item.correctAnswer, '${item.targetCount}', reason: item.id);
          // There must be more objects than asked for, so the child has to
          // count out the right number rather than tap everything.
          expect(objects, greaterThan(item.targetCount!), reason: item.id);
        } else {
          expect(tileIds, contains(item.correctAnswer), reason: item.id);
          expect(item.targetCount, isNull, reason: item.id);
        }
      }
    }
  });

  test('tile kinds match the game', () {
    const expected = {
      TapGame.soundCatcherLetters: {TileKind.letter},
      TapGame.soundCatcherPictures: {TileKind.picture},
      TapGame.whichHasMore: {TileKind.dots, TileKind.numeral},
      TapGame.tapObjects: {TileKind.object, TileKind.blank},
      TapGame.tapNumber: {TileKind.numeral},
    };
    for (final bank in allTapRoundBanks) {
      for (final item in [...bank.practiceItems, ...bank.scoredItems]) {
        expect(expected[bank.game]!.containsAll(item.tiles.map((t) => t.kind)),
            isTrue,
            reason: item.id);
      }
    }
  });

  test('"Which has more?" compares two tiles of one kind, never equal, and '
      'the answer is the larger', () {
    for (final bank in allTapRoundBanks.where((b) => b.game == TapGame.whichHasMore)) {
      for (final item in [...bank.practiceItems, ...bank.scoredItems]) {
        expect(item.tiles, hasLength(2), reason: item.id);
        expect(item.tiles.first.kind, item.tiles.last.kind, reason: item.id);
        final a = item.tiles.first.quantity!;
        final b = item.tiles.last.quantity!;
        expect(a, isNot(b), reason: item.id);
        final larger = a > b ? item.tiles.first : item.tiles.last;
        expect(item.correctAnswer, larger.id, reason: item.id);
      }
    }
  });

  test('"Which has more?" has about 20 trials, half dots and half numbers', () {
    for (final bank in allTapRoundBanks.where((b) => b.game == TapGame.whichHasMore)) {
      final trials = bank.practiceItems.length +
          bank.scoredItems.length +
          bank.repeatedItemIds.length;
      expect(trials, inInclusiveRange(18, 22), reason: bank.language.name);
      final dots = bank.scoredItems
          .where((i) => i.tiles.first.kind == TileKind.dots)
          .length;
      expect(dots, bank.scoredItems.length ~/ 2, reason: bank.language.name);
    }
  });

  test('letter rounds use b, d, p and q together as targets and distractors',
      () {
    for (final bank in allTapRoundBanks.where((b) => b.game == TapGame.soundCatcherLetters)) {
      final bdpq = bank.scoredItems
          .where((i) => {'b', 'd', 'p', 'q'}
              .every((l) => i.tiles.any((t) => t.id == l)))
          .map((i) => i.correctAnswer)
          .toSet();
      expect(bdpq, containsAll(['b', 'd', 'p']), reason: bank.language.name);
      // Both b and d are shown twice, so a b/d mix-up can be seen twice.
      final repeatedTargets = bank.repeatedItemIds
          .map((id) => bank.itemById(id).correctAnswer)
          .toSet();
      expect(repeatedTargets, {'b', 'd'}, reason: bank.language.name);
    }
  });

  test('picture tiles show a picture, not a word', () {
    for (final bank in allTapRoundBanks.where((b) => b.game == TapGame.soundCatcherPictures)) {
      for (final item in [...bank.practiceItems, ...bank.scoredItems]) {
        for (final tile in item.tiles) {
          expect(tile.label, isNot(matches(RegExp(r'[A-Za-z\u4e00-\u9fff]'))),
              reason: '${item.id} ${tile.id}');
        }
      }
    }
  });

  test('read-the-word items show the word on a card, not in the spoken prompt',
      () {
    for (final bank in allTapRoundBanks.where((b) => b.game == TapGame.soundCatcherPictures)) {
      final readItems =
          bank.scoredItems.where((i) => i.cardText != null).toList();
      expect(readItems, hasLength(2), reason: bank.language.name);
      for (final item in readItems) {
        expect(item.prompt, isNot(contains(item.cardText!)), reason: item.id);
      }
    }
  });

  test('"Find the number" prompts name the number in words, not digits', () {
    for (final bank in allTapRoundBanks.where((b) => b.game == TapGame.tapNumber)) {
      for (final item in [...bank.practiceItems, ...bank.scoredItems]) {
        expect(item.prompt, isNot(contains(RegExp(r'[0-9]'))), reason: item.id);
      }
    }
  });

  group('session design', () {
    for (final language in LanguageCode.values) {
      for (final domain in [ScreeningDomain.literacy, ScreeningDomain.numeracy]) {
        final rounds = tapRoundsFor(language, domain);

        test('${language.name} ${domain.name}: exactly 3 repeated pairs in all '
            '(the approved flag rule counts mismatches out of 3)', () {
          expect(rounds.expand((b) => b.repeatedItemIds), hasLength(3));
        });

        test('${language.name} ${domain.name}: every round has practice', () {
          for (final bank in rounds) {
            expect(bank.practiceItems, isNotEmpty, reason: bank.game.name);
          }
        });

        test('${language.name} ${domain.name}: every round can be scheduled '
            'with repeats at least 4 trials later (200 seeds)', () {
          for (final bank in rounds) {
            for (var seed = 0; seed < 200; seed++) {
              final schedule = SessionScheduler.build(bank.toItemBank(), Random(seed));
              for (final repeat in schedule.where((s) => s.kind == SlotKind.repeat)) {
                final first = schedule.firstWhere(
                    (s) => s.kind == SlotKind.scored && s.pairId == repeat.pairId);
                expect(repeat.position - first.position - 1,
                    greaterThanOrEqualTo(SessionScheduler.minItemsBetweenRepeat));
              }
            }
          }
        });
      }
    }
  });

  test('English is reviewed; Malay and Mandarin are DRAFT with a review note',
      () {
    for (final bank in allTapRoundBanks) {
      if (bank.language == LanguageCode.en) {
        expect(bank.reviewStatus, ContentReviewStatus.reviewed);
      } else {
        expect(bank.reviewStatus, ContentReviewStatus.draft);
        expect(bank.reviewNote, isNotEmpty);
      }
    }
  });

  test('Mandarin prompts use Chinese characters; English and Malay do not', () {
    for (final bank in allTapRoundBanks) {
      for (final item in [...bank.practiceItems, ...bank.scoredItems]) {
        if (bank.language == LanguageCode.zh) {
          expect(item.prompt, contains(_cjk), reason: item.id);
        } else {
          expect(item.prompt, isNot(contains(_cjk)), reason: item.id);
        }
      }
    }
  });

  test('no prompt uses diagnostic or labelling words', () {
    for (final bank in allTapRoundBanks) {
      for (final item in [...bank.practiceItems, ...bank.scoredItems]) {
        for (final word in _forbiddenWords) {
          expect(item.prompt.toLowerCase(), isNot(contains(word)),
              reason: item.id);
        }
      }
    }
  });

  test('toItemBank keeps IDs, prompts, tile order and the answer', () {
    final bank = tapRoundsFor(LanguageCode.en, ScreeningDomain.literacy).first;
    final itemBank = bank.toItemBank();
    expect(itemBank.domain, ScreeningDomain.literacy);
    expect(itemBank.scoredItems.map((i) => i.id),
        bank.scoredItems.map((i) => i.id));
    final first = bank.scoredItems.first;
    expect(itemBank.scoredItems.first.options, first.tiles.map((t) => t.id));
    expect(itemBank.scoredItems.first.correctOption, first.correctAnswer);
    expect(itemBank.repeatedItemIds, bank.repeatedItemIds);
  });
}
