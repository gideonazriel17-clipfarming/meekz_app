import '../models/app_enums.dart';
import 'game_item.dart';

/// Bahasa Melayu item banks.
///
/// DRAFT CONTENT. Written by a non-native author following early LINUS
/// literacy and numeracy constructs (letter sounds, syllables "suku kata",
/// word-picture matching, number sense). Every prompt, option and word
/// choice must be checked by a native Bahasa Melayu speaker, ideally a
/// Year 1 teacher, before use with children.

const _draftNote =
    'DRAFT: Bahasa Melayu wording not yet reviewed. Needs a native-speaker '
    'check (ideally a Year 1 LINUS teacher) before use with children.';

const malayLiteracyBank = ItemBank(
  language: LanguageCode.ms,
  domain: ScreeningDomain.literacy,
  reviewStatus: ContentReviewStatus.draft,
  reviewNote: _draftNote,
  practiceItems: [
    QuestionItem(
      id: 'lit_ms_p1',
      skill: ItemSkill.letterSound,
      prompt: 'Huruf manakah berbunyi /m/?',
      visual: 'm   s   t',
      options: ['m', 's', 't'],
      correctOption: 'm',
    ),
    QuestionItem(
      id: 'lit_ms_p2',
      skill: ItemSkill.wordPicture,
      prompt: 'Perkataan manakah sepadan dengan gambar ini?',
      visual: '🐟',
      options: ['ikan', 'itik', 'ibu'],
      correctOption: 'ikan',
    ),
  ],
  scoredItems: [
    // Bunyi huruf (letter sounds)
    QuestionItem(
      id: 'lit_ms_ls1',
      skill: ItemSkill.letterSound,
      prompt: 'Huruf manakah berbunyi /b/?',
      visual: 'b   d   p   q',
      options: ['b', 'd', 'p', 'q'],
      correctOption: 'b',
    ),
    QuestionItem(
      id: 'lit_ms_ls2',
      skill: ItemSkill.letterSound,
      prompt: 'Huruf manakah berbunyi /s/?',
      visual: 's   f   h   m',
      options: ['s', 'f', 'h', 'm'],
      correctOption: 's',
    ),
    QuestionItem(
      id: 'lit_ms_ls3',
      skill: ItemSkill.letterSound,
      prompt: 'Huruf manakah berbunyi /t/?',
      visual: 't   f   l   k',
      options: ['t', 'f', 'l', 'k'],
      correctOption: 't',
    ),
    // Bunyi atau suku kata awal (first sound or syllable)
    QuestionItem(
      id: 'lit_ms_fs1',
      skill: ItemSkill.firstSound,
      prompt: 'Perkataan manakah bermula dengan suku kata "ba"?',
      visual: '👕   🦶   🏠   🪑',
      options: ['baju', 'kaki', 'rumah', 'meja'],
      correctOption: 'baju',
    ),
    QuestionItem(
      id: 'lit_ms_fs2',
      skill: ItemSkill.firstSound,
      prompt: 'Perkataan manakah bermula dengan bunyi /k/?',
      visual: '🐱   ⚽   🐔',
      options: ['kucing', 'bola', 'ayam'],
      correctOption: 'kucing',
    ),
    QuestionItem(
      id: 'lit_ms_fs3',
      skill: ItemSkill.firstSound,
      prompt: 'Perkataan manakah bermula dengan suku kata "bu"?',
      visual: '📖   👁️   🚪',
      options: ['buku', 'mata', 'pintu'],
      correctOption: 'buku',
    ),
    // Membatang suku kata (syllable blending)
    QuestionItem(
      id: 'lit_ms_sb1',
      skill: ItemSkill.syllableBlending,
      prompt: 'Cantumkan suku kata: ru – mah. Apakah perkataannya?',
      visual: 'ru + mah',
      options: ['rumah', 'rambut', 'rusa'],
      correctOption: 'rumah',
    ),
    QuestionItem(
      id: 'lit_ms_sb2',
      skill: ItemSkill.syllableBlending,
      prompt: 'Cantumkan suku kata: ka – ki. Apakah perkataannya?',
      visual: 'ka + ki',
      options: ['kaki', 'kayu', 'kuku'],
      correctOption: 'kaki',
    ),
    // Padankan perkataan dengan gambar (word-picture matching)
    QuestionItem(
      id: 'lit_ms_wp1',
      skill: ItemSkill.wordPicture,
      prompt: 'Perkataan manakah sepadan dengan gambar ini?',
      visual: '🐶',
      options: ['anjing', 'angin', 'anggur', 'ayam'],
      correctOption: 'anjing',
    ),
    QuestionItem(
      id: 'lit_ms_wp2',
      skill: ItemSkill.wordPicture,
      prompt: 'Perkataan manakah sepadan dengan gambar ini?',
      visual: '🚗',
      options: ['kereta', 'ketam', 'kerusi', 'kertas'],
      correctOption: 'kereta',
    ),
  ],
  repeatedItemIds: ['lit_ms_ls1', 'lit_ms_ls3', 'lit_ms_fs1'],
);

const malayNumeracyBank = ItemBank(
  language: LanguageCode.ms,
  domain: ScreeningDomain.numeracy,
  reviewStatus: ContentReviewStatus.draft,
  reviewNote: _draftNote,
  practiceItems: [
    QuestionItem(
      id: 'num_ms_p1',
      skill: ItemSkill.counting,
      prompt: 'Berapakah bilangan epal?',
      visual: '🍎 🍎',
      options: ['1', '2', '3'],
      correctOption: '2',
    ),
    QuestionItem(
      id: 'num_ms_p2',
      skill: ItemSkill.numberRecognition,
      prompt: 'Nombor manakah empat?',
      visual: '🔢',
      options: ['4', '7', '1'],
      correctOption: '4',
    ),
  ],
  scoredItems: [
    QuestionItem(
      id: 'num_ms_nr1',
      skill: ItemSkill.numberRecognition,
      prompt: 'Nombor manakah tujuh?',
      visual: '🔢',
      options: ['1', '7', '4', '9'],
      correctOption: '7',
    ),
    QuestionItem(
      id: 'num_ms_nr2',
      skill: ItemSkill.numberRecognition,
      prompt: 'Nombor manakah lima belas?',
      visual: '🔢',
      options: ['15', '51', '50', '5'],
      correctOption: '15',
    ),
    QuestionItem(
      id: 'num_ms_c1',
      skill: ItemSkill.counting,
      prompt: 'Berapakah bilangan bintang?',
      visual: '⭐ ⭐ ⭐\n⭐ ⭐ ⭐',
      options: ['5', '6', '7', '8'],
      correctOption: '6',
    ),
    QuestionItem(
      id: 'num_ms_c2',
      skill: ItemSkill.counting,
      prompt: 'Berapakah bilangan bola?',
      visual: '⚽ ⚽ ⚽ ⚽\n⚽ ⚽ ⚽ ⚽\n⚽ ⚽ ⚽ ⚽',
      options: ['11', '12', '13', '21'],
      correctOption: '12',
    ),
    QuestionItem(
      id: 'num_ms_sc1',
      skill: ItemSkill.symbolicComparison,
      prompt: 'Nombor manakah lebih besar?',
      visual: '8      5',
      options: ['8', '5'],
      correctOption: '8',
    ),
    QuestionItem(
      id: 'num_ms_sc2',
      skill: ItemSkill.symbolicComparison,
      prompt: 'Nombor manakah lebih kecil?',
      visual: '13      17',
      options: ['13', '17'],
      correctOption: '13',
    ),
    QuestionItem(
      id: 'num_ms_dc1',
      skill: ItemSkill.dotComparison,
      prompt: 'Bahagian manakah ada lebih banyak titik?',
      visual: '● ● ● ● ●   |   ● ● ●',
      options: ['Kiri', 'Kanan'],
      correctOption: 'Kiri',
    ),
    QuestionItem(
      id: 'num_ms_dc2',
      skill: ItemSkill.dotComparison,
      prompt: 'Bahagian manakah ada lebih banyak titik?',
      visual: '● ● ● ●   |   ● ● ● ● ● ●',
      options: ['Kiri', 'Kanan'],
      correctOption: 'Kanan',
    ),
    QuestionItem(
      id: 'num_ms_sq1',
      skill: ItemSkill.sequence,
      prompt: 'Apakah nombor seterusnya? 2, 3, 4, …',
      visual: '2   3   4   ?',
      options: ['5', '6', '3', '8'],
      correctOption: '5',
    ),
    QuestionItem(
      id: 'num_ms_ar1',
      skill: ItemSkill.arithmetic,
      prompt: 'Berapakah 3 tambah 4?',
      visual: '🍎🍎🍎 + 🍎🍎🍎🍎',
      options: ['6', '7', '8', '5'],
      correctOption: '7',
    ),
  ],
  repeatedItemIds: ['num_ms_nr1', 'num_ms_c1', 'num_ms_sc1'],
);
