import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/game_item.dart';
import 'package:meekz/game_content/item_banks.dart';
import 'package:meekz/game_content/option_shuffler.dart';
import 'package:meekz/game_content/session_scheduler.dart';
import 'package:meekz/models/app_enums.dart';

void expectPermutation(List<String> actual, List<String> original) {
  expect(actual, hasLength(original.length));
  expect(actual.toSet(), original.toSet());
}

QuestionItem _item(String id) => QuestionItem(
      id: id,
      skill: ItemSkill.counting,
      prompt: 'How many?',
      visual: '⭐',
      options: const ['1', '2', '3'],
      correctOption: '1',
    );

ItemBank _bank({
  required int scored,
  required List<String> repeated,
}) {
  return ItemBank(
    language: LanguageCode.en,
    domain: ScreeningDomain.numeracy,
    reviewStatus: ContentReviewStatus.reviewed,
    reviewNote: '',
    practiceItems: [_item('num_en_p1')],
    scoredItems: [for (var i = 1; i <= scored; i++) _item('num_en_s$i')],
    repeatedItemIds: repeated,
  );
}

void main() {
  group('shuffleOptions', () {
    test('returns a new permutation and leaves the input alone', () {
      final input = List<String>.unmodifiable(['a', 'b', 'c', 'd']);
      final result = shuffleOptions(input, Random(1));
      expectPermutation(result, input);
      expect(input, ['a', 'b', 'c', 'd']);
    });

    test('the same seed gives the same order', () {
      const input = ['a', 'b', 'c', 'd'];
      expect(shuffleOptions(input, Random(7)), shuffleOptions(input, Random(7)));
    });

    test('every position is used for the correct answer, roughly evenly', () {
      const input = ['right', 'x', 'y', 'z'];
      final counts = List<int>.filled(4, 0);
      const runs = 4000;
      final random = Random(42);
      for (var i = 0; i < runs; i++) {
        counts[shuffleOptions(input, random).indexOf('right')]++;
      }
      for (final count in counts) {
        expect(count / runs, inInclusiveRange(0.20, 0.30));
      }
    });
  });

  group('reshuffleOptions', () {
    test('never repeats the order the child already saw', () {
      const input = ['a', 'b', 'c'];
      for (var seed = 0; seed < 500; seed++) {
        final first = shuffleOptions(input, Random(seed));
        final second =
            reshuffleOptions(input, avoidOrder: first, random: Random(seed));
        expectPermutation(second, input);
        expect(second, isNot(first), reason: 'seed $seed');
      }
    });

    test('also works for two options (they must swap)', () {
      final second = reshuffleOptions(
        const ['Left', 'Right'],
        avoidOrder: const ['Left', 'Right'],
        random: Random(3),
      );
      expect(second, ['Right', 'Left']);
    });

    test('a single option is returned as it is', () {
      expect(
        reshuffleOptions(const ['only'],
            avoidOrder: const ['only'], random: Random(1)),
        ['only'],
      );
    });

    test('rejects an order that is not a permutation of the options', () {
      expect(
        () => reshuffleOptions(const ['a', 'b'],
            avoidOrder: const ['a', 'c'], random: Random(1)),
        throwsArgumentError,
      );
    });
  });

  group('SessionScheduler.build on the real banks', () {
    const seeds = 300;

    for (final bank in allItemBanks) {
      final label = '${bank.language.name} ${bank.domain.name}';

      test('$label: practice first, then every scored item once, then 3 repeats',
          () {
        final session = SessionScheduler.build(bank, Random(1));
        expect(session, hasLength(
            bank.practiceItems.length + bank.scoredItems.length + 3));
        expect(
          session.take(bank.practiceItems.length).map((s) => s.item.id),
          bank.practiceItems.map((i) => i.id),
        );
        for (final slot in session.take(bank.practiceItems.length)) {
          expect(slot.kind, SlotKind.practice);
          expect(slot.pairId, isNull);
        }
        final scored = session.where((s) => s.kind == SlotKind.scored);
        expect(scored.map((s) => s.item.id), bank.scoredItems.map((i) => i.id),
            reason: 'scored items keep the bank order');
        final repeats = session.where((s) => s.kind == SlotKind.repeat);
        expect(repeats.map((s) => s.item.id).toSet(),
            bank.repeatedItemIds.toSet());
        expect(session.map((s) => s.position),
            List.generate(session.length, (i) => i));
      });

      test('$label: explicit pair IDs link each original to its repeat', () {
        final session = SessionScheduler.build(bank, Random(2));
        for (final id in bank.repeatedItemIds) {
          final pair = session.where((s) => s.pairId == 'pair_$id').toList();
          expect(pair.map((s) => s.kind), [SlotKind.scored, SlotKind.repeat]);
          expect(pair.every((s) => s.item.id == id), isTrue);
        }
        final unpaired = session.where((s) =>
            s.kind == SlotKind.scored && !bank.repeatedItemIds.contains(s.item.id));
        expect(unpaired.every((s) => s.pairId == null), isTrue);
      });

      test('$label: at least 4 other items sit between an item and its repeat '
          '($seeds seeds)', () {
        for (var seed = 0; seed < seeds; seed++) {
          final session = SessionScheduler.build(bank, Random(seed));
          for (final repeat in session.where((s) => s.kind == SlotKind.repeat)) {
            final original = session.firstWhere(
                (s) => s.kind == SlotKind.scored && s.pairId == repeat.pairId);
            final between = repeat.position - original.position - 1;
            expect(between,
                greaterThanOrEqualTo(SessionScheduler.minItemsBetweenRepeat),
                reason: 'seed $seed ${repeat.item.id}');
          }
        }
      });

      test('$label: two repeats are never next to each other ($seeds seeds)', () {
        for (var seed = 0; seed < seeds; seed++) {
          final kinds =
              SessionScheduler.build(bank, Random(seed)).map((s) => s.kind).toList();
          for (var i = 1; i < kinds.length; i++) {
            expect(kinds[i] == SlotKind.repeat && kinds[i - 1] == SlotKind.repeat,
                isFalse,
                reason: 'seed $seed position $i');
          }
        }
      });

      test('$label: options are shuffled, and a repeat shows a new order '
          '($seeds seeds)', () {
        for (var seed = 0; seed < seeds; seed++) {
          final session = SessionScheduler.build(bank, Random(seed));
          for (final slot in session) {
            expectPermutation(slot.displayedOptions, slot.item.options);
          }
          for (final repeat in session.where((s) => s.kind == SlotKind.repeat)) {
            final original = session.firstWhere(
                (s) => s.kind == SlotKind.scored && s.pairId == repeat.pairId);
            expect(repeat.displayedOptions, isNot(original.displayedOptions),
                reason: 'seed $seed ${repeat.item.id}');
          }
        }
      });
    }

    test('the same seed gives the same session; different seeds vary', () {
      final bank = itemBankFor(LanguageCode.en, ScreeningDomain.literacy);
      String fingerprint(int seed) => SessionScheduler.build(bank, Random(seed))
          .map((s) => '${s.item.id}:${s.displayedOptions.join(",")}')
          .join('|');
      expect(fingerprint(5), fingerprint(5));
      final distinct = {for (var seed = 0; seed < 20; seed++) fingerprint(seed)};
      expect(distinct.length, greaterThan(1));
    });

    test('repeat positions vary between seeds (not always the same slots)', () {
      final bank = itemBankFor(LanguageCode.en, ScreeningDomain.numeracy);
      final layouts = {
        for (var seed = 0; seed < 50; seed++)
          SessionScheduler.build(bank, Random(seed))
              .where((s) => s.kind == SlotKind.repeat)
              .map((s) => s.position)
              .join(','),
      };
      expect(layouts.length, greaterThan(1));
    });
  });

  group('SessionScheduler.build rejects banks it cannot schedule', () {
    test('a repeated ID that is not a scored item', () {
      expect(
        () => SessionScheduler.build(
            _bank(scored: 10, repeated: ['num_en_nope']), Random(1)),
        throwsArgumentError,
      );
    });

    test('a repeated ID listed twice', () {
      expect(
        () => SessionScheduler.build(
            _bank(scored: 10, repeated: ['num_en_s1', 'num_en_s1']), Random(1)),
        throwsArgumentError,
      );
    });

    test('an item too near the end to be repeated 4 items later', () {
      expect(
        () => SessionScheduler.build(
            _bank(scored: 10, repeated: ['num_en_s8']), Random(1)),
        throwsStateError,
      );
    });

    test('an item exactly far enough from the end is accepted', () {
      // s6 has s7..s10 (4 items) after it, so its repeat goes last.
      final session = SessionScheduler.build(
          _bank(scored: 10, repeated: ['num_en_s6']), Random(1));
      expect(session.last.kind, SlotKind.repeat);
      expect(session.last.item.id, 'num_en_s6');
    });
  });
}
