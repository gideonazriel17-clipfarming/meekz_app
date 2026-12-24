import 'dart:math';

import 'game_item.dart';
import 'option_shuffler.dart';

/// What a slot in a session is for.
enum SlotKind {
  /// Shown first to teach the task; never scored.
  practice,

  /// A scored item, shown for the first time.
  scored,

  /// A scored item shown a second time to check answer consistency.
  repeat,
}

/// One item as it will be shown in a session.
class ScheduledItem {
  const ScheduledItem({
    required this.position,
    required this.kind,
    required this.item,
    required this.displayedOptions,
    required this.pairId,
  });

  /// 0-based place in the session, practice items included.
  final int position;
  final SlotKind kind;
  final QuestionItem item;

  /// The options in the order they appear on screen (already shuffled).
  final List<String> displayedOptions;

  /// The same explicit ID (`pair_<itemId>`) on an item's first showing and on
  /// its repeat; null for every other slot. This replaces the old trick of
  /// stripping 'r' from IDs to find the original of a repeated item.
  final String? pairId;
}

/// Builds the order of items for one question-based domain session.
///
/// Layout: practice items (bank order), then the scored items (bank order),
/// with each repeated item inserted again at a random place at least
/// [minItemsBetweenRepeat] items after its first showing, never directly
/// next to another repeat. Every showing has freshly shuffled options, and a
/// repeat never uses the same option order as its first showing.
///
/// Scored items keep the bank order so every child gets the same item
/// sequence (standardised administration); only option order and repeat
/// placement vary.
class SessionScheduler {
  SessionScheduler._();

  /// Other items that must sit between an item and its repeat. A design
  /// setting from the Game Content Specification ("at least 4 items later").
  static const minItemsBetweenRepeat = 4;

  /// Builds a session from [bank]. Pass a seeded [random] for repeatable
  /// sessions (tests, or replaying a session for a report).
  ///
  /// Throws [ArgumentError] if a repeated ID is unknown or listed twice, and
  /// [StateError] if a repeat cannot be placed far enough from its original.
  static List<ScheduledItem> build(ItemBank bank, Random random) {
    final scoredIds = bank.scoredItems.map((i) => i.id).toList();
    if (bank.repeatedItemIds.toSet().length != bank.repeatedItemIds.length) {
      throw ArgumentError.value(
          bank.repeatedItemIds, 'repeatedItemIds', 'contains duplicates');
    }
    for (final id in bank.repeatedItemIds) {
      if (!scoredIds.contains(id)) {
        throw ArgumentError.value(id, 'repeatedItemIds', 'is not a scored item');
      }
    }

    final practice = [
      for (final item in bank.practiceItems)
        _Draft(SlotKind.practice, item, shuffleOptions(item.options, random), null),
    ];

    final main = [
      for (final item in bank.scoredItems)
        _Draft(
          SlotKind.scored,
          item,
          shuffleOptions(item.options, random),
          bank.repeatedItemIds.contains(item.id) ? 'pair_${item.id}' : null,
        ),
    ];

    // Place the most constrained repeat first: the one whose original is
    // latest has the fewest legal slots, so it goes in while there is most
    // room. Earlier originals have more slots left even after the "no two
    // repeats side by side" rule removes some. (Placing earliest-first could
    // leave the last repeat with nowhere to go.) Inserting an item never
    // shrinks the gap of a pair already placed.
    final repeatOrder = [...bank.repeatedItemIds]
      ..sort((a, b) => scoredIds.indexOf(b).compareTo(scoredIds.indexOf(a)));

    for (final id in repeatOrder) {
      final originalIndex =
          main.indexWhere((d) => d.kind == SlotKind.scored && d.item.id == id);
      final original = main[originalIndex];

      // Inserting at index p leaves (p - originalIndex - 1) items between.
      final candidates = <int>[];
      for (var p = originalIndex + 1 + minItemsBetweenRepeat;
          p <= main.length;
          p++) {
        final before = main[p - 1];
        final after = p < main.length ? main[p] : null;
        if (before.kind != SlotKind.repeat && after?.kind != SlotKind.repeat) {
          candidates.add(p);
        }
      }
      if (candidates.isEmpty) {
        throw StateError(
          'Cannot repeat $id at least $minItemsBetweenRepeat items later; '
          'choose a repeated item nearer the start of the bank.',
        );
      }

      final at = candidates[random.nextInt(candidates.length)];
      main.insert(
        at,
        _Draft(
          SlotKind.repeat,
          original.item,
          reshuffleOptions(
            original.item.options,
            avoidOrder: original.options,
            random: random,
          ),
          original.pairId,
        ),
      );
    }

    final all = [...practice, ...main];
    return [
      for (var i = 0; i < all.length; i++)
        ScheduledItem(
          position: i,
          kind: all[i].kind,
          item: all[i].item,
          displayedOptions: List.unmodifiable(all[i].options),
          pairId: all[i].pairId,
        ),
    ];
  }
}

class _Draft {
  _Draft(this.kind, this.item, this.options, this.pairId);

  final SlotKind kind;
  final QuestionItem item;
  final List<String> options;
  final String? pairId;
}
