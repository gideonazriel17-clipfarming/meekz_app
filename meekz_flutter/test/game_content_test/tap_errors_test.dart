import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/game_item.dart';
import 'package:meekz/game_content/tap_errors.dart';
import 'package:meekz/game_content/tap_target_items.dart';

TapItem _letters(String target, List<String> letters) => TapItem(
      id: 'x',
      skill: ItemSkill.letterSound,
      prompt: 'p',
      promptClipId: 'x',
      tiles: [for (final l in letters) TapTile.letter(l)],
      correctAnswer: target,
    );

TapItem _numbers(String target, List<int> numbers) => TapItem(
      id: 'x',
      skill: ItemSkill.numberRecognition,
      prompt: 'p',
      promptClipId: 'x',
      tiles: [for (final n in numbers) TapTile.numeral('$n', n)],
      correctAnswer: target,
    );

void main() {
  group('letters (Sound Catcher)', () {
    final b = _letters('b', ['b', 'd', 'p', 'q']);
    final d = _letters('d', ['b', 'd', 'p', 'q']);
    final s = _letters('s', ['s', 'f', 'h', 'm']);
    TapErrorType? err(TapItem item, String? chosen) =>
        classifyTapError(TapGame.soundCatcherLetters, item, chosen);

    test('a correct tap or a skip has no error type', () {
      expect(err(b, 'b'), isNull);
      expect(err(b, null), isNull);
    });

    test('b/d and p/q mix-ups are reversals (left-right)', () {
      expect(err(b, 'd'), TapErrorType.letterReversal);
      expect(err(d, 'b'), TapErrorType.letterReversal);
      expect(err(_letters('p', ['b', 'd', 'p', 'q']), 'q'),
          TapErrorType.letterReversal);
    });

    test('b/p and d/q mix-ups are inversions (up-down)', () {
      expect(err(b, 'p'), TapErrorType.letterInversion);
      expect(err(d, 'q'), TapErrorType.letterInversion);
    });

    test('b/q and d/p mix-ups are rotations', () {
      expect(err(b, 'q'), TapErrorType.letterRotation);
      expect(err(d, 'p'), TapErrorType.letterRotation);
    });

    test('any other wrong letter is "other letter"', () {
      expect(err(s, 'f'), TapErrorType.otherLetter);
      expect(err(_letters('n', ['n', 'm', 'u', 'h']), 'u'),
          TapErrorType.otherLetter);
    });
  });

  test('a wrong picture is "other picture"', () {
    const item = TapItem(
      id: 'x',
      skill: ItemSkill.firstSound,
      prompt: 'p',
      promptClipId: 'x',
      tiles: [TapTile.picture('sun', '☀️'), TapTile.picture('dog', '🐶')],
      correctAnswer: 'sun',
    );
    expect(classifyTapError(TapGame.soundCatcherPictures, item, 'dog'),
        TapErrorType.otherPicture);
  });

  test('a wrong comparison chose the smaller amount', () {
    const item = TapItem(
      id: 'x',
      skill: ItemSkill.dotComparison,
      prompt: 'p',
      promptClipId: 'x',
      tiles: [TapTile.dots('d4', 4), TapTile.dots('d8', 8)],
      correctAnswer: 'd8',
    );
    expect(classifyTapError(TapGame.whichHasMore, item, 'd4'),
        TapErrorType.choseSmaller);
    expect(classifyTapError(TapGame.whichHasMore, item, 'd8'), isNull);
  });

  test('counting: too many or too few', () {
    const item = TapItem(
      id: 'x',
      skill: ItemSkill.counting,
      prompt: 'p',
      promptClipId: 'x',
      tiles: [TapTile.object('o1', '🍎'), TapTile.object('o2', '🍎')],
      correctAnswer: '3',
      targetCount: 3,
    );
    expect(classifyTapError(TapGame.tapObjects, item, '5'),
        TapErrorType.countTooMany);
    expect(classifyTapError(TapGame.tapObjects, item, '0'),
        TapErrorType.countTooFew);
    expect(classifyTapError(TapGame.tapObjects, item, '3'), isNull);
  });

  group('find the number', () {
    TapErrorType? err(TapItem item, String chosen) =>
        classifyTapError(TapGame.tapNumber, item, chosen);

    test('same digits in another order (15 / 51) is a digit-order error', () {
      expect(err(_numbers('15', [15, 51, 50, 5]), '51'),
          TapErrorType.digitOrder);
      expect(err(_numbers('12', [12, 21, 13, 2]), '21'),
          TapErrorType.digitOrder);
    });

    test('one more or one less is a near number', () {
      expect(err(_numbers('12', [12, 21, 13, 2]), '13'),
          TapErrorType.nearNumber);
      expect(err(_numbers('9', [6, 9, 8, 19]), '8'), TapErrorType.nearNumber);
    });

    test('anything else is another number', () {
      expect(err(_numbers('9', [6, 9, 8, 19]), '6'), TapErrorType.otherNumber);
      expect(err(_numbers('15', [15, 51, 50, 5]), '5'),
          TapErrorType.otherNumber);
    });
  });

  test('error type IDs are unique snake_case (they are stored in Firestore)',
      () {
    final ids = TapErrorType.values.map((t) => t.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
    for (final id in ids) {
      expect(id, matches(RegExp(r'^[a-z]+(_[a-z]+)*$')));
    }
    expect(TapErrorType.letterReversal.id, 'letter_reversal');
  });
}
