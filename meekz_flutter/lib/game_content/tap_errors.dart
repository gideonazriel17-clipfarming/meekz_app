import 'tap_target_items.dart';

/// What kind of wrong tile was tapped, stored for the report only.
///
/// Error types are DESCRIPTIVE and UNSCORED: every wrong answer counts as
/// one incorrect answer, whatever its type. In particular a b/d reversal is
/// not weighted more than any other error (user requirement, 19 Dec 2026),
/// and nothing in lib/classification/ reads these types.
enum TapErrorType {
  /// b/d or p/q: the letter flipped left to right.
  letterReversal('letter_reversal'),

  /// b/p or d/q: the letter flipped top to bottom.
  letterInversion('letter_inversion'),

  /// b/q or d/p: the letter turned half a circle.
  letterRotation('letter_rotation'),

  otherLetter('other_letter'),
  otherPicture('other_picture'),

  /// "Which has more?": the smaller amount was tapped.
  choseSmaller('chose_smaller'),

  /// "Count and tap": more objects than asked for.
  countTooMany('count_too_many'),

  /// "Count and tap": fewer objects than asked for.
  countTooFew('count_too_few'),

  /// "Find the number": the same digits in another order (15 / 51).
  digitOrder('digit_order'),

  /// "Find the number": one more or one less than the target.
  nearNumber('near_number'),

  otherNumber('other_number');

  const TapErrorType(this.id);

  /// Stable ID stored in Firestore. Never rename.
  final String id;
}

const Set<String> _bdpq = {'b', 'd', 'p', 'q'};

const Map<String, TapErrorType> _letterPairs = {
  'bd': TapErrorType.letterReversal,
  'pq': TapErrorType.letterReversal,
  'bp': TapErrorType.letterInversion,
  'dq': TapErrorType.letterInversion,
  'bq': TapErrorType.letterRotation,
  'dp': TapErrorType.letterRotation,
};

/// The error type of choosing [chosen] for [item] in [game], or null when
/// the answer is right or the trial was skipped ([chosen] is null).
TapErrorType? classifyTapError(TapGame game, TapItem item, String? chosen) {
  if (chosen == null || chosen == item.correctAnswer) {
    return null;
  }
  final target = item.correctAnswer;
  switch (game) {
    case TapGame.soundCatcherLetters:
      if (_bdpq.contains(target) && _bdpq.contains(chosen)) {
        final pair = ([target, chosen]..sort()).join();
        return _letterPairs[pair]!;
      }
      return TapErrorType.otherLetter;
    case TapGame.soundCatcherPictures:
      return TapErrorType.otherPicture;
    case TapGame.whichHasMore:
      return TapErrorType.choseSmaller;
    case TapGame.tapObjects:
      final count = int.tryParse(chosen) ?? 0;
      return count > item.targetCount!
          ? TapErrorType.countTooMany
          : TapErrorType.countTooFew;
    case TapGame.tapNumber:
      final sortedTarget = (target.split('')..sort()).join();
      final sortedChosen = (chosen.split('')..sort()).join();
      if (target.length > 1 && sortedTarget == sortedChosen) {
        return TapErrorType.digitOrder;
      }
      final a = int.tryParse(target);
      final b = int.tryParse(chosen);
      if (a != null && b != null && (a - b).abs() == 1) {
        return TapErrorType.nearNumber;
      }
      return TapErrorType.otherNumber;
  }
}
