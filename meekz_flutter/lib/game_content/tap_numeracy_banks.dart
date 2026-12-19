import '../models/app_enums.dart';
import 'game_item.dart';
import 'tap_target_items.dart';

/// Numeracy-related tap games: "Which has more?" (speeded comparison of dot
/// groups or numbers), "Count and tap" (tap exactly N objects, then the
/// tick) and "Find the number" (tap the numeral that was said).
///
/// The amounts and numbers are the same in every language (one shared list
/// below, so the languages cannot drift apart); only the spoken prompts
/// differ. Malay and Mandarin prompts are a DRAFT.

const String _malayNote =
    'DRAFT: Malay prompts need a native Malay speaker to check them '
    '(number words, object names and the word for the tick).';

const String _mandarinNote =
    'DRAFT: Mandarin prompts need a native speaker to check them (number '
    'words, measure words such as 个/条/朵 and the word for the tick).';

/// Spoken wording for the numeracy games in one language.
class _Words {
  const _Words({
    required this.moreDots,
    required this.moreNumber,
    required this.countPrompt,
    required this.numberPrompt,
    required this.numberWords,
    required this.objects,
  });

  /// "Which side has more dots?" (one shared clip).
  final String moreDots;

  /// "Which number is bigger?" (one shared clip).
  final String moreNumber;

  /// Builds "Tap {n} {objects}, then tap the tick." from n and the object
  /// name in [objects].
  final String Function(int n, String objectName) countPrompt;

  /// Builds "Tap the number {word}."
  final String Function(String word) numberPrompt;

  /// Number words from zero to twenty (index = number).
  final List<String> numberWords;

  /// Object names (with a Mandarin measure word) by object key.
  final Map<String, String> objects;
}

const _english = _Words(
  moreDots: 'Which side has more dots? Tap it quickly.',
  moreNumber: 'Which number is bigger? Tap it quickly.',
  countPrompt: _englishCount,
  numberPrompt: _englishNumber,
  numberWords: [
    'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight',
    'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen',
    'sixteen', 'seventeen', 'eighteen', 'nineteen', 'twenty',
  ],
  objects: {
    'balloon': 'balloons',
    'apple': 'apples',
    'fish': 'fish',
    'flower': 'flowers',
    'chick': 'chicks',
    'car': 'cars',
  },
);

String _englishCount(int n, String objectName) =>
    'Tap $n $objectName, then tap the tick.';
String _englishNumber(String word) => 'Tap the number $word.';

const _malay = _Words(
  moreDots: 'Belah mana ada lebih banyak titik? Ketik dengan cepat.',
  moreNumber: 'Nombor mana lebih besar? Ketik dengan cepat.',
  countPrompt: _malayCount,
  numberPrompt: _malayNumber,
  numberWords: [
    'kosong', 'satu', 'dua', 'tiga', 'empat', 'lima', 'enam', 'tujuh',
    'lapan', 'sembilan', 'sepuluh', 'sebelas', 'dua belas', 'tiga belas',
    'empat belas', 'lima belas', 'enam belas', 'tujuh belas', 'lapan belas',
    'sembilan belas', 'dua puluh',
  ],
  objects: {
    'balloon': 'belon',
    'apple': 'epal',
    'fish': 'ikan',
    'flower': 'bunga',
    'chick': 'anak ayam',
    'car': 'kereta',
  },
);

String _malayCount(int n, String objectName) =>
    'Ketik $n $objectName, kemudian ketik tanda betul.';
String _malayNumber(String word) => 'Ketik nombor $word.';

const _mandarin = _Words(
  moreDots: '哪一边的点比较多？快点一点。',
  moreNumber: '哪个数字比较大？快点一点。',
  countPrompt: _mandarinCount,
  numberPrompt: _mandarinNumber,
  numberWords: [
    '零', '一', '二', '三', '四', '五', '六', '七', '八', '九', '十',
    '十一', '十二', '十三', '十四', '十五', '十六', '十七', '十八', '十九', '二十',
  ],
  objects: {
    'balloon': '个气球',
    'apple': '个苹果',
    'fish': '条鱼',
    'flower': '朵花',
    'chick': '只小鸡',
    'car': '辆汽车',
  },
);

String _mandarinCount(int n, String objectName) => '点$n$objectName，然后点一下勾。';
String _mandarinNumber(String word) => '点一点数字$word。';

// ── Shared trial lists ──────────────────────────────────────────────────

/// One comparison: dots (true) or numerals (false), and the two amounts in
/// authored order (the screen order is shuffled).
typedef _Compare = (bool dots, int a, int b);

const List<_Compare> _comparePractice = [(true, 2, 6), (false, 3, 9)];

/// 16 scored comparisons, alternating dots and numerals. Dot ratios run from
/// easy (1:2) to harder (4:5); numerals stay within 20.
const List<_Compare> _compareScored = [
  (true, 4, 8),
  (false, 5, 2),
  (true, 9, 6),
  (false, 7, 4),
  (true, 3, 6),
  (false, 12, 18),
  (true, 8, 6),
  (false, 9, 6),
  (true, 5, 10),
  (false, 15, 11),
  (true, 12, 9),
  (false, 8, 3),
  (true, 6, 9),
  (false, 13, 17),
  (true, 10, 8),
  (false, 20, 14),
];

/// One counting trial: object key, emoji, how many to tap, how many are
/// shown, and the grid size.
typedef _Count = (String object, String emoji, int target, int shown, int cells);

const _Count _countPractice = ('balloon', '🎈', 2, 4, 6);

const List<_Count> _countScored = [
  ('apple', '🍎', 3, 6, 12),
  ('fish', '🐟', 5, 8, 12),
  ('flower', '🌸', 4, 7, 12),
  ('chick', '🐤', 6, 9, 12),
  ('car', '🚗', 7, 10, 12),
];

/// One "find the number" trial: the target and the numerals shown. The
/// distractors include digit-order swaps (15/51), neighbours (8/9) and
/// look-alikes (6/9).
typedef _Find = (int target, List<int> shown);

const _Find _findPractice = (4, [4, 7, 1, 9]);

const List<_Find> _findScored = [
  (7, [1, 7, 4, 9]),
  (15, [15, 51, 50, 5]),
  (12, [12, 21, 13, 2]),
  (9, [6, 9, 8, 19]),
  (20, [20, 2, 12, 10]),
  (18, [18, 81, 8, 16]),
];

// ── Builders ────────────────────────────────────────────────────────────

String _two(int n) => n.toString().padLeft(2, '0');

TapItem _compareItem(String lang, String id, _Words w, _Compare c) {
  final (dots, a, b) = c;
  TapTile tile(int n) => dots
      ? TapTile.dots('d$n', n)
      : TapTile.compareNumeral('n$n', '$n', n);
  final larger = a > b ? a : b;
  return TapItem(
    id: id,
    skill: dots ? ItemSkill.dotComparison : ItemSkill.symbolicComparison,
    prompt: dots ? w.moreDots : w.moreNumber,
    promptClipId: dots ? 'more_${lang}_dots' : 'more_${lang}_number',
    tiles: [tile(a), tile(b)],
    correctAnswer: dots ? 'd$larger' : 'n$larger',
  );
}

TapItem _countItem(String lang, String id, _Words w, _Count c) {
  final (object, emoji, target, shown, cells) = c;
  return TapItem(
    id: id,
    skill: ItemSkill.counting,
    prompt: w.countPrompt(target, w.objects[object]!),
    promptClipId: id,
    tiles: [
      for (var i = 1; i <= shown; i++) TapTile.object('o$i', emoji),
      for (var i = 1; i <= cells - shown; i++) TapTile.blank('e$i'),
    ],
    correctAnswer: '$target',
    targetCount: target,
  );
}

TapItem _findItem(String lang, String id, _Words w, _Find f) {
  final (target, shown) = f;
  return TapItem(
    id: id,
    skill: ItemSkill.numberRecognition,
    prompt: w.numberPrompt(w.numberWords[target]),
    promptClipId: id,
    tiles: [for (final n in shown) TapTile.numeral('$n', n)],
    correctAnswer: '$target',
  );
}

List<TapRoundBank> _numeracyRounds(
  LanguageCode language,
  _Words w,
  ContentReviewStatus status,
  String note,
) {
  final l = language.name;
  return [
    TapRoundBank(
      game: TapGame.whichHasMore,
      language: language,
      reviewStatus: status,
      reviewNote: note,
      practiceItems: [
        for (var i = 0; i < _comparePractice.length; i++)
          _compareItem(l, 'more_${l}_p${i + 1}', w, _comparePractice[i]),
      ],
      scoredItems: [
        for (var i = 0; i < _compareScored.length; i++)
          _compareItem(l, 'more_${l}_${_two(i + 1)}', w, _compareScored[i]),
      ],
      repeatedItemIds: ['more_${l}_01'],
    ),
    TapRoundBank(
      game: TapGame.tapObjects,
      language: language,
      reviewStatus: status,
      reviewNote: note,
      practiceItems: [_countItem(l, 'count_${l}_p1', w, _countPractice)],
      scoredItems: [
        for (var i = 0; i < _countScored.length; i++)
          _countItem(l, 'count_${l}_${_two(i + 1)}', w, _countScored[i]),
      ],
      repeatedItemIds: ['count_${l}_01'],
    ),
    TapRoundBank(
      game: TapGame.tapNumber,
      language: language,
      reviewStatus: status,
      reviewNote: note,
      practiceItems: [_findItem(l, 'findnum_${l}_p1', w, _findPractice)],
      scoredItems: [
        for (var i = 0; i < _findScored.length; i++)
          _findItem(l, 'findnum_${l}_${_two(i + 1)}', w, _findScored[i]),
      ],
      repeatedItemIds: ['findnum_${l}_02'],
    ),
  ];
}

/// English numeracy rounds, in play order.
final List<TapRoundBank> englishNumeracyRounds = _numeracyRounds(
    LanguageCode.en, _english, ContentReviewStatus.reviewed, '');

/// Malay numeracy rounds (DRAFT), in play order.
final List<TapRoundBank> malayNumeracyRounds = _numeracyRounds(
    LanguageCode.ms, _malay, ContentReviewStatus.draft, _malayNote);

/// Mandarin numeracy rounds (DRAFT), in play order.
final List<TapRoundBank> mandarinNumeracyRounds = _numeracyRounds(
    LanguageCode.zh, _mandarin, ContentReviewStatus.draft, _mandarinNote);
