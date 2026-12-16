import '../models/app_enums.dart';
import 'game_item.dart';

/// English item banks.
///
/// Prompts are written to be read aloud by an adult (and, later, played as
/// pre-generated audio), so they describe sounds as /b/ rather than relying
/// on the child reading. Visuals are emoji or short text.

const englishLiteracyBank = ItemBank(
  language: LanguageCode.en,
  domain: ScreeningDomain.literacy,
  reviewStatus: ContentReviewStatus.reviewed,
  reviewNote: '',
  practiceItems: [
    QuestionItem(
      id: 'lit_en_p1',
      skill: ItemSkill.letterSound,
      prompt: 'Which letter makes the /m/ sound?',
      visual: 'm   s   t',
      options: ['m', 's', 't'],
      correctOption: 'm',
    ),
    QuestionItem(
      id: 'lit_en_p2',
      skill: ItemSkill.wordPicture,
      prompt: 'Which word matches the picture?',
      visual: '🐟',
      options: ['fish', 'fan', 'dog'],
      correctOption: 'fish',
    ),
  ],
  scoredItems: [
    // Letter-sound knowledge
    QuestionItem(
      id: 'lit_en_ls1',
      skill: ItemSkill.letterSound,
      prompt: 'Which letter makes the /b/ sound?',
      visual: 'b   d   p   q',
      options: ['b', 'd', 'p', 'q'],
      correctOption: 'b',
    ),
    QuestionItem(
      id: 'lit_en_ls2',
      skill: ItemSkill.letterSound,
      prompt: 'Which letter makes the /s/ sound?',
      visual: 's   f   h   m',
      options: ['s', 'f', 'h', 'm'],
      correctOption: 's',
    ),
    QuestionItem(
      id: 'lit_en_ls3',
      skill: ItemSkill.letterSound,
      prompt: 'Which letter makes the /t/ sound?',
      visual: 't   f   l   k',
      options: ['t', 'f', 'l', 'k'],
      correctOption: 't',
    ),
    // First sound
    QuestionItem(
      id: 'lit_en_fs1',
      skill: ItemSkill.firstSound,
      prompt: 'Which word starts with the /s/ sound?',
      visual: '☀️   🐶   🍎   🌙',
      options: ['sun', 'dog', 'apple', 'moon'],
      correctOption: 'sun',
    ),
    QuestionItem(
      id: 'lit_en_fs2',
      skill: ItemSkill.firstSound,
      prompt: 'Which word starts with the /k/ sound?',
      visual: '🐱   🎩   🐭',
      options: ['cat', 'hat', 'mouse'],
      correctOption: 'cat',
    ),
    QuestionItem(
      id: 'lit_en_fs3',
      skill: ItemSkill.firstSound,
      prompt: 'Which word starts with the /b/ sound?',
      visual: '⚽   🐟   🌳',
      options: ['ball', 'fish', 'tree'],
      correctOption: 'ball',
    ),
    // Syllable blending
    QuestionItem(
      id: 'lit_en_sb1',
      skill: ItemSkill.syllableBlending,
      prompt: 'Put the parts together: rab – bit. Which word is it?',
      visual: 'rab + bit',
      options: ['rabbit', 'robot', 'ribbon'],
      correctOption: 'rabbit',
    ),
    QuestionItem(
      id: 'lit_en_sb2',
      skill: ItemSkill.syllableBlending,
      prompt: 'Put the parts together: pen – cil. Which word is it?',
      visual: 'pen + cil',
      options: ['pencil', 'pocket', 'penguin'],
      correctOption: 'pencil',
    ),
    // Word-picture matching
    QuestionItem(
      id: 'lit_en_wp1',
      skill: ItemSkill.wordPicture,
      prompt: 'Which word matches the picture?',
      visual: '🐶',
      options: ['dog', 'dig', 'dot', 'log'],
      correctOption: 'dog',
    ),
    QuestionItem(
      id: 'lit_en_wp2',
      skill: ItemSkill.wordPicture,
      prompt: 'Which word matches the picture?',
      visual: '🚗',
      options: ['car', 'cat', 'cap', 'jar'],
      correctOption: 'car',
    ),
  ],
  repeatedItemIds: ['lit_en_ls1', 'lit_en_ls3', 'lit_en_fs1'],
);

const englishNumeracyBank = ItemBank(
  language: LanguageCode.en,
  domain: ScreeningDomain.numeracy,
  reviewStatus: ContentReviewStatus.reviewed,
  reviewNote: '',
  practiceItems: [
    QuestionItem(
      id: 'num_en_p1',
      skill: ItemSkill.counting,
      prompt: 'How many apples are there?',
      visual: '🍎 🍎',
      options: ['1', '2', '3'],
      correctOption: '2',
    ),
    QuestionItem(
      id: 'num_en_p2',
      skill: ItemSkill.numberRecognition,
      prompt: 'Which number is four?',
      visual: '🔢',
      options: ['4', '7', '1'],
      correctOption: '4',
    ),
  ],
  scoredItems: [
    // Number recognition
    QuestionItem(
      id: 'num_en_nr1',
      skill: ItemSkill.numberRecognition,
      prompt: 'Which number is seven?',
      visual: '🔢',
      options: ['1', '7', '4', '9'],
      correctOption: '7',
    ),
    QuestionItem(
      id: 'num_en_nr2',
      skill: ItemSkill.numberRecognition,
      prompt: 'Which number is fifteen?',
      visual: '🔢',
      options: ['15', '51', '50', '5'],
      correctOption: '15',
    ),
    // Counting objects (to 20)
    QuestionItem(
      id: 'num_en_c1',
      skill: ItemSkill.counting,
      prompt: 'How many stars are there?',
      visual: '⭐ ⭐ ⭐\n⭐ ⭐ ⭐',
      options: ['5', '6', '7', '8'],
      correctOption: '6',
    ),
    QuestionItem(
      id: 'num_en_c2',
      skill: ItemSkill.counting,
      prompt: 'How many balls are there?',
      visual: '⚽ ⚽ ⚽ ⚽\n⚽ ⚽ ⚽ ⚽\n⚽ ⚽ ⚽ ⚽',
      options: ['11', '12', '13', '21'],
      correctOption: '12',
    ),
    // Symbolic comparison
    QuestionItem(
      id: 'num_en_sc1',
      skill: ItemSkill.symbolicComparison,
      prompt: 'Which number is bigger?',
      visual: '8      5',
      options: ['8', '5'],
      correctOption: '8',
    ),
    QuestionItem(
      id: 'num_en_sc2',
      skill: ItemSkill.symbolicComparison,
      prompt: 'Which number is smaller?',
      visual: '13      17',
      options: ['13', '17'],
      correctOption: '13',
    ),
    // Dot (non-symbolic) comparison
    QuestionItem(
      id: 'num_en_dc1',
      skill: ItemSkill.dotComparison,
      prompt: 'Which side has more dots?',
      visual: '● ● ● ● ●   |   ● ● ●',
      options: ['Left', 'Right'],
      correctOption: 'Left',
    ),
    QuestionItem(
      id: 'num_en_dc2',
      skill: ItemSkill.dotComparison,
      prompt: 'Which side has more dots?',
      visual: '● ● ● ●   |   ● ● ● ● ● ●',
      options: ['Left', 'Right'],
      correctOption: 'Right',
    ),
    // Sequence
    QuestionItem(
      id: 'num_en_sq1',
      skill: ItemSkill.sequence,
      prompt: 'What number comes next? 2, 3, 4, …',
      visual: '2   3   4   ?',
      options: ['5', '6', '3', '8'],
      correctOption: '5',
    ),
    // Add or subtract within 10
    QuestionItem(
      id: 'num_en_ar1',
      skill: ItemSkill.arithmetic,
      prompt: 'What is 3 add 4?',
      visual: '🍎🍎🍎 + 🍎🍎🍎🍎',
      options: ['6', '7', '8', '5'],
      correctOption: '7',
    ),
  ],
  repeatedItemIds: ['num_en_nr1', 'num_en_c1', 'num_en_sc1'],
);
