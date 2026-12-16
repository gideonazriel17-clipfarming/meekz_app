import '../models/app_enums.dart';
import 'game_item.dart';

/// Mandarin (simplified Chinese) item banks.
///
/// DRAFT CONTENT. The literacy skills here (pinyin initials, first-sound
/// matching, pinyin blending and high-frequency Year 1 characters) are the
/// author's proposal and have NOT been confirmed by a Chinese-language
/// teacher. Which skills SJK(C) Year 1 pupils are actually taught at this
/// point, and every prompt and option, must be checked before use with
/// children.

const _literacyNote =
    'DRAFT: Mandarin wording not yet reviewed, and the literacy skills '
    '(pinyin initials, first sounds, pinyin blending, Year 1 characters) '
    'must be confirmed by a Chinese-language teacher before use with children.';

const _numeracyNote =
    'DRAFT: Mandarin wording not yet reviewed. Needs a native-speaker check '
    'before use with children.';

const mandarinLiteracyBank = ItemBank(
  language: LanguageCode.zh,
  domain: ScreeningDomain.literacy,
  reviewStatus: ContentReviewStatus.draft,
  reviewNote: _literacyNote,
  practiceItems: [
    QuestionItem(
      id: 'lit_zh_p1',
      skill: ItemSkill.letterSound,
      prompt: '哪个声母读 /m/？',
      visual: 'm   s   t',
      options: ['m', 's', 't'],
      correctOption: 'm',
    ),
    QuestionItem(
      id: 'lit_zh_p2',
      skill: ItemSkill.wordPicture,
      prompt: '哪个字和图片一样？',
      visual: '🐟',
      options: ['鱼', '鸟', '马'],
      correctOption: '鱼',
    ),
  ],
  scoredItems: [
    // 声母 (pinyin initials)
    QuestionItem(
      id: 'lit_zh_ls1',
      skill: ItemSkill.letterSound,
      prompt: '哪个声母读 /b/？',
      visual: 'b   d   p   q',
      options: ['b', 'd', 'p', 'q'],
      correctOption: 'b',
    ),
    QuestionItem(
      id: 'lit_zh_ls2',
      skill: ItemSkill.letterSound,
      prompt: '哪个声母读 /f/？',
      visual: 'f   t   l   h',
      options: ['f', 't', 'l', 'h'],
      correctOption: 'f',
    ),
    QuestionItem(
      id: 'lit_zh_ls3',
      skill: ItemSkill.letterSound,
      prompt: '哪个声母读 /h/？',
      visual: 'h   k   g   n',
      options: ['h', 'k', 'g', 'n'],
      correctOption: 'h',
    ),
    // 首音 (first sound of a character)
    QuestionItem(
      id: 'lit_zh_fs1',
      skill: ItemSkill.firstSound,
      prompt: '哪个字的声母是 b？',
      visual: '👨   👩   🧑',
      options: ['爸', '妈', '他', '你'],
      correctOption: '爸',
    ),
    QuestionItem(
      id: 'lit_zh_fs2',
      skill: ItemSkill.firstSound,
      prompt: '哪个字的声母是 m？',
      visual: '🐴   🐮   🐔',
      options: ['马', '牛', '鸡'],
      correctOption: '马',
    ),
    QuestionItem(
      id: 'lit_zh_fs3',
      skill: ItemSkill.firstSound,
      prompt: '哪个字的声母是 d？',
      visual: '⬆️   ⬇️   🧍',
      options: ['大', '小', '人'],
      correctOption: '大',
    ),
    // 拼读 (pinyin blending)
    QuestionItem(
      id: 'lit_zh_sb1',
      skill: ItemSkill.syllableBlending,
      prompt: '拼一拼：m – ā，读什么？',
      visual: 'm + ā',
      options: ['mā', 'mī', 'mū'],
      correctOption: 'mā',
    ),
    QuestionItem(
      id: 'lit_zh_sb2',
      skill: ItemSkill.syllableBlending,
      prompt: '拼一拼：h – uā，读什么？',
      visual: 'h + uā',
      options: ['huā', 'hē', 'hū'],
      correctOption: 'huā',
    ),
    // 看图认字 (character-picture matching)
    QuestionItem(
      id: 'lit_zh_wp1',
      skill: ItemSkill.wordPicture,
      prompt: '哪个字和图片一样？',
      visual: '⛰️',
      options: ['山', '水', '火', '木'],
      correctOption: '山',
    ),
    QuestionItem(
      id: 'lit_zh_wp2',
      skill: ItemSkill.wordPicture,
      prompt: '哪个字和图片一样？',
      visual: '☀️',
      options: ['日', '月', '目', '田'],
      correctOption: '日',
    ),
  ],
  repeatedItemIds: ['lit_zh_ls1', 'lit_zh_ls3', 'lit_zh_fs1'],
);

const mandarinNumeracyBank = ItemBank(
  language: LanguageCode.zh,
  domain: ScreeningDomain.numeracy,
  reviewStatus: ContentReviewStatus.draft,
  reviewNote: _numeracyNote,
  practiceItems: [
    QuestionItem(
      id: 'num_zh_p1',
      skill: ItemSkill.counting,
      prompt: '有几个苹果？',
      visual: '🍎 🍎',
      options: ['1', '2', '3'],
      correctOption: '2',
    ),
    QuestionItem(
      id: 'num_zh_p2',
      skill: ItemSkill.numberRecognition,
      prompt: '哪个数字是四？',
      visual: '🔢',
      options: ['4', '7', '1'],
      correctOption: '4',
    ),
  ],
  scoredItems: [
    QuestionItem(
      id: 'num_zh_nr1',
      skill: ItemSkill.numberRecognition,
      prompt: '哪个数字是七？',
      visual: '🔢',
      options: ['1', '7', '4', '9'],
      correctOption: '7',
    ),
    QuestionItem(
      id: 'num_zh_nr2',
      skill: ItemSkill.numberRecognition,
      prompt: '哪个数字是十五？',
      visual: '🔢',
      options: ['15', '51', '50', '5'],
      correctOption: '15',
    ),
    QuestionItem(
      id: 'num_zh_c1',
      skill: ItemSkill.counting,
      prompt: '有几颗星星？',
      visual: '⭐ ⭐ ⭐\n⭐ ⭐ ⭐',
      options: ['5', '6', '7', '8'],
      correctOption: '6',
    ),
    QuestionItem(
      id: 'num_zh_c2',
      skill: ItemSkill.counting,
      prompt: '有几个球？',
      visual: '⚽ ⚽ ⚽ ⚽\n⚽ ⚽ ⚽ ⚽\n⚽ ⚽ ⚽ ⚽',
      options: ['11', '12', '13', '21'],
      correctOption: '12',
    ),
    QuestionItem(
      id: 'num_zh_sc1',
      skill: ItemSkill.symbolicComparison,
      prompt: '哪个数字比较大？',
      visual: '8      5',
      options: ['8', '5'],
      correctOption: '8',
    ),
    QuestionItem(
      id: 'num_zh_sc2',
      skill: ItemSkill.symbolicComparison,
      prompt: '哪个数字比较小？',
      visual: '13      17',
      options: ['13', '17'],
      correctOption: '13',
    ),
    QuestionItem(
      id: 'num_zh_dc1',
      skill: ItemSkill.dotComparison,
      prompt: '哪一边的点比较多？',
      visual: '● ● ● ● ●   |   ● ● ●',
      options: ['左边', '右边'],
      correctOption: '左边',
    ),
    QuestionItem(
      id: 'num_zh_dc2',
      skill: ItemSkill.dotComparison,
      prompt: '哪一边的点比较多？',
      visual: '● ● ● ●   |   ● ● ● ● ● ●',
      options: ['左边', '右边'],
      correctOption: '右边',
    ),
    QuestionItem(
      id: 'num_zh_sq1',
      skill: ItemSkill.sequence,
      prompt: '下一个数字是什么？2, 3, 4, …',
      visual: '2   3   4   ?',
      options: ['5', '6', '3', '8'],
      correctOption: '5',
    ),
    QuestionItem(
      id: 'num_zh_ar1',
      skill: ItemSkill.arithmetic,
      prompt: '3 加 4 等于几？',
      visual: '🍎🍎🍎 + 🍎🍎🍎🍎',
      options: ['6', '7', '8', '5'],
      correctOption: '7',
    ),
  ],
  repeatedItemIds: ['num_zh_nr1', 'num_zh_c1', 'num_zh_sc1'],
);
