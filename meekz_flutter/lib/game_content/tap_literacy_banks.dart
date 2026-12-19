import '../models/app_enums.dart';
import 'game_item.dart';
import 'tap_target_items.dart';

/// Sound Catcher (literacy-related) trials, adapted from the question item
/// banks: letter-sound knowledge (with b, d, p and q shown together as
/// targets and distractors), first sounds with picture tiles, and reading a
/// word on a card to tap the matching picture.
///
/// Sound notation such as /b/ means the sound, not the letter name. Picture
/// tiles are emoji, so they need no image files. Malay and Mandarin wording
/// and pictures are a DRAFT.

const String _malayNote =
    'DRAFT: Malay prompts and picture choices need a native Malay speaker '
    '(ideally a Year 1 teacher) to check wording and that each picture is '
    'recognised as the intended word.';

const String _mandarinNote =
    'DRAFT: Mandarin prompts, Hanyu Pinyin initials and picture choices need '
    'a native speaker and a Chinese-language teacher to check them. Pinyin '
    'initials are used as the "letters".';

// ── English ─────────────────────────────────────────────────────────────

const englishLetterRound = TapRoundBank(
  game: TapGame.soundCatcherLetters,
  language: LanguageCode.en,
  reviewStatus: ContentReviewStatus.reviewed,
  reviewNote: '',
  practiceItems: [
    TapItem(
      id: 'snd_en_p_m',
      skill: ItemSkill.letterSound,
      prompt: 'Tap the letter that makes the /m/ sound.',
      promptClipId: 'snd_en_p_m',
      tiles: [TapTile.letter('m'), TapTile.letter('s'), TapTile.letter('t'), TapTile.letter('a')],
      correctAnswer: 'm',
    ),
  ],
  scoredItems: [
    TapItem(
      id: 'snd_en_b',
      skill: ItemSkill.letterSound,
      prompt: 'Tap the letter that makes the /b/ sound.',
      promptClipId: 'snd_en_b',
      tiles: [TapTile.letter('b'), TapTile.letter('d'), TapTile.letter('p'), TapTile.letter('q')],
      correctAnswer: 'b',
    ),
    TapItem(
      id: 'snd_en_d',
      skill: ItemSkill.letterSound,
      prompt: 'Tap the letter that makes the /d/ sound.',
      promptClipId: 'snd_en_d',
      tiles: [TapTile.letter('b'), TapTile.letter('d'), TapTile.letter('p'), TapTile.letter('q')],
      correctAnswer: 'd',
    ),
    TapItem(
      id: 'snd_en_s',
      skill: ItemSkill.letterSound,
      prompt: 'Tap the letter that makes the /s/ sound.',
      promptClipId: 'snd_en_s',
      tiles: [TapTile.letter('s'), TapTile.letter('f'), TapTile.letter('h'), TapTile.letter('m')],
      correctAnswer: 's',
    ),
    TapItem(
      id: 'snd_en_p',
      skill: ItemSkill.letterSound,
      prompt: 'Tap the letter that makes the /p/ sound.',
      promptClipId: 'snd_en_p',
      tiles: [TapTile.letter('b'), TapTile.letter('d'), TapTile.letter('p'), TapTile.letter('q')],
      correctAnswer: 'p',
    ),
    TapItem(
      id: 'snd_en_t',
      skill: ItemSkill.letterSound,
      prompt: 'Tap the letter that makes the /t/ sound.',
      promptClipId: 'snd_en_t',
      tiles: [TapTile.letter('t'), TapTile.letter('f'), TapTile.letter('l'), TapTile.letter('k')],
      correctAnswer: 't',
    ),
    TapItem(
      id: 'snd_en_n',
      skill: ItemSkill.letterSound,
      prompt: 'Tap the letter that makes the /n/ sound.',
      promptClipId: 'snd_en_n',
      tiles: [TapTile.letter('n'), TapTile.letter('m'), TapTile.letter('u'), TapTile.letter('h')],
      correctAnswer: 'n',
    ),
  ],
  repeatedItemIds: ['snd_en_b', 'snd_en_d'],
);

const englishPictureRound = TapRoundBank(
  game: TapGame.soundCatcherPictures,
  language: LanguageCode.en,
  reviewStatus: ContentReviewStatus.reviewed,
  reviewNote: '',
  practiceItems: [
    TapItem(
      id: 'pic_en_p_f',
      skill: ItemSkill.firstSound,
      prompt: 'Tap the picture that starts with the /f/ sound.',
      promptClipId: 'pic_en_p_f',
      tiles: [
        TapTile.picture('fish', '🐟'),
        TapTile.picture('sun', '☀️'),
        TapTile.picture('cat', '🐱'),
      ],
      correctAnswer: 'fish',
    ),
  ],
  scoredItems: [
    TapItem(
      id: 'pic_en_s',
      skill: ItemSkill.firstSound,
      prompt: 'Tap the picture that starts with the /s/ sound.',
      promptClipId: 'pic_en_s',
      tiles: [
        TapTile.picture('sun', '☀️'),
        TapTile.picture('dog', '🐶'),
        TapTile.picture('apple', '🍎'),
        TapTile.picture('moon', '🌙'),
      ],
      correctAnswer: 'sun',
    ),
    TapItem(
      id: 'pic_en_k',
      skill: ItemSkill.firstSound,
      prompt: 'Tap the picture that starts with the /k/ sound.',
      promptClipId: 'pic_en_k',
      tiles: [
        TapTile.picture('cat', '🐱'),
        TapTile.picture('hat', '🎩'),
        TapTile.picture('mouse', '🐭'),
        TapTile.picture('ball', '⚽'),
      ],
      correctAnswer: 'cat',
    ),
    TapItem(
      id: 'pic_en_b',
      skill: ItemSkill.firstSound,
      prompt: 'Tap the picture that starts with the /b/ sound.',
      promptClipId: 'pic_en_b',
      tiles: [
        TapTile.picture('ball', '⚽'),
        TapTile.picture('fish', '🐟'),
        TapTile.picture('tree', '🌳'),
        TapTile.picture('moon', '🌙'),
      ],
      correctAnswer: 'ball',
    ),
    TapItem(
      id: 'pic_en_read_dog',
      skill: ItemSkill.wordPicture,
      prompt: 'Read the word. Tap the matching picture.',
      promptClipId: 'pic_en_read_word',
      cardText: 'dog',
      tiles: [
        TapTile.picture('dog', '🐶'),
        TapTile.picture('log', '🪵'),
        TapTile.picture('frog', '🐸'),
        TapTile.picture('duck', '🦆'),
      ],
      correctAnswer: 'dog',
    ),
    TapItem(
      id: 'pic_en_read_car',
      skill: ItemSkill.wordPicture,
      prompt: 'Read the word. Tap the matching picture.',
      promptClipId: 'pic_en_read_word',
      cardText: 'car',
      tiles: [
        TapTile.picture('car', '🚗'),
        TapTile.picture('cat', '🐱'),
        TapTile.picture('cap', '🧢'),
        TapTile.picture('jar', '🫙'),
      ],
      correctAnswer: 'car',
    ),
  ],
  repeatedItemIds: ['pic_en_s'],
);

// ── Malay (DRAFT) ───────────────────────────────────────────────────────

const malayLetterRound = TapRoundBank(
  game: TapGame.soundCatcherLetters,
  language: LanguageCode.ms,
  reviewStatus: ContentReviewStatus.draft,
  reviewNote: _malayNote,
  practiceItems: [
    TapItem(
      id: 'snd_ms_p_m',
      skill: ItemSkill.letterSound,
      prompt: 'Ketik huruf yang berbunyi /m/.',
      promptClipId: 'snd_ms_p_m',
      tiles: [TapTile.letter('m'), TapTile.letter('s'), TapTile.letter('t'), TapTile.letter('a')],
      correctAnswer: 'm',
    ),
  ],
  scoredItems: [
    TapItem(
      id: 'snd_ms_b',
      skill: ItemSkill.letterSound,
      prompt: 'Ketik huruf yang berbunyi /b/.',
      promptClipId: 'snd_ms_b',
      tiles: [TapTile.letter('b'), TapTile.letter('d'), TapTile.letter('p'), TapTile.letter('q')],
      correctAnswer: 'b',
    ),
    TapItem(
      id: 'snd_ms_d',
      skill: ItemSkill.letterSound,
      prompt: 'Ketik huruf yang berbunyi /d/.',
      promptClipId: 'snd_ms_d',
      tiles: [TapTile.letter('b'), TapTile.letter('d'), TapTile.letter('p'), TapTile.letter('q')],
      correctAnswer: 'd',
    ),
    TapItem(
      id: 'snd_ms_s',
      skill: ItemSkill.letterSound,
      prompt: 'Ketik huruf yang berbunyi /s/.',
      promptClipId: 'snd_ms_s',
      tiles: [TapTile.letter('s'), TapTile.letter('f'), TapTile.letter('h'), TapTile.letter('m')],
      correctAnswer: 's',
    ),
    TapItem(
      id: 'snd_ms_p',
      skill: ItemSkill.letterSound,
      prompt: 'Ketik huruf yang berbunyi /p/.',
      promptClipId: 'snd_ms_p',
      tiles: [TapTile.letter('b'), TapTile.letter('d'), TapTile.letter('p'), TapTile.letter('q')],
      correctAnswer: 'p',
    ),
    TapItem(
      id: 'snd_ms_t',
      skill: ItemSkill.letterSound,
      prompt: 'Ketik huruf yang berbunyi /t/.',
      promptClipId: 'snd_ms_t',
      tiles: [TapTile.letter('t'), TapTile.letter('f'), TapTile.letter('l'), TapTile.letter('k')],
      correctAnswer: 't',
    ),
    TapItem(
      id: 'snd_ms_n',
      skill: ItemSkill.letterSound,
      prompt: 'Ketik huruf yang berbunyi /n/.',
      promptClipId: 'snd_ms_n',
      tiles: [TapTile.letter('n'), TapTile.letter('m'), TapTile.letter('u'), TapTile.letter('h')],
      correctAnswer: 'n',
    ),
  ],
  repeatedItemIds: ['snd_ms_b', 'snd_ms_d'],
);

const malayPictureRound = TapRoundBank(
  game: TapGame.soundCatcherPictures,
  language: LanguageCode.ms,
  reviewStatus: ContentReviewStatus.draft,
  reviewNote: _malayNote,
  practiceItems: [
    TapItem(
      id: 'pic_ms_p_i',
      skill: ItemSkill.firstSound,
      prompt: 'Ketik gambar yang bermula dengan bunyi /i/.',
      promptClipId: 'pic_ms_p_i',
      tiles: [
        TapTile.picture('ikan', '🐟'),
        TapTile.picture('bola', '⚽'),
        TapTile.picture('rumah', '🏠'),
      ],
      correctAnswer: 'ikan',
    ),
  ],
  scoredItems: [
    TapItem(
      id: 'pic_ms_ba',
      skill: ItemSkill.firstSound,
      prompt: 'Ketik gambar yang bermula dengan suku kata "ba".',
      promptClipId: 'pic_ms_ba',
      tiles: [
        TapTile.picture('baju', '👕'),
        TapTile.picture('kaki', '🦶'),
        TapTile.picture('rumah', '🏠'),
        TapTile.picture('meja', '🪑'),
      ],
      correctAnswer: 'baju',
    ),
    TapItem(
      id: 'pic_ms_k',
      skill: ItemSkill.firstSound,
      prompt: 'Ketik gambar yang bermula dengan bunyi /k/.',
      promptClipId: 'pic_ms_k',
      tiles: [
        TapTile.picture('kucing', '🐱'),
        TapTile.picture('bola', '⚽'),
        TapTile.picture('ayam', '🐔'),
        TapTile.picture('ikan', '🐟'),
      ],
      correctAnswer: 'kucing',
    ),
    TapItem(
      id: 'pic_ms_bu',
      skill: ItemSkill.firstSound,
      prompt: 'Ketik gambar yang bermula dengan suku kata "bu".',
      promptClipId: 'pic_ms_bu',
      tiles: [
        TapTile.picture('buku', '📖'),
        TapTile.picture('mata', '👁️'),
        TapTile.picture('pintu', '🚪'),
        TapTile.picture('kaki', '🦶'),
      ],
      correctAnswer: 'buku',
    ),
    TapItem(
      id: 'pic_ms_read_anjing',
      skill: ItemSkill.wordPicture,
      prompt: 'Baca perkataan ini. Ketik gambar yang sepadan.',
      promptClipId: 'pic_ms_read_word',
      cardText: 'anjing',
      tiles: [
        TapTile.picture('anjing', '🐶'),
        TapTile.picture('angin', '🌬️'),
        TapTile.picture('anggur', '🍇'),
        TapTile.picture('ayam', '🐔'),
      ],
      correctAnswer: 'anjing',
    ),
    TapItem(
      id: 'pic_ms_read_kereta',
      skill: ItemSkill.wordPicture,
      prompt: 'Baca perkataan ini. Ketik gambar yang sepadan.',
      promptClipId: 'pic_ms_read_word',
      cardText: 'kereta',
      tiles: [
        TapTile.picture('kereta', '🚗'),
        TapTile.picture('ketam', '🦀'),
        TapTile.picture('kerusi', '🪑'),
        TapTile.picture('kertas', '📄'),
      ],
      correctAnswer: 'kereta',
    ),
  ],
  repeatedItemIds: ['pic_ms_ba'],
);

// ── Mandarin (DRAFT) ────────────────────────────────────────────────────

const mandarinLetterRound = TapRoundBank(
  game: TapGame.soundCatcherLetters,
  language: LanguageCode.zh,
  reviewStatus: ContentReviewStatus.draft,
  reviewNote: _mandarinNote,
  practiceItems: [
    TapItem(
      id: 'snd_zh_p_m',
      skill: ItemSkill.letterSound,
      prompt: '点出读 /m/ 的声母。',
      promptClipId: 'snd_zh_p_m',
      tiles: [TapTile.letter('m'), TapTile.letter('f'), TapTile.letter('t'), TapTile.letter('l')],
      correctAnswer: 'm',
    ),
  ],
  scoredItems: [
    TapItem(
      id: 'snd_zh_b',
      skill: ItemSkill.letterSound,
      prompt: '点出读 /b/ 的声母。',
      promptClipId: 'snd_zh_b',
      tiles: [TapTile.letter('b'), TapTile.letter('d'), TapTile.letter('p'), TapTile.letter('q')],
      correctAnswer: 'b',
    ),
    TapItem(
      id: 'snd_zh_d',
      skill: ItemSkill.letterSound,
      prompt: '点出读 /d/ 的声母。',
      promptClipId: 'snd_zh_d',
      tiles: [TapTile.letter('b'), TapTile.letter('d'), TapTile.letter('p'), TapTile.letter('q')],
      correctAnswer: 'd',
    ),
    TapItem(
      id: 'snd_zh_f',
      skill: ItemSkill.letterSound,
      prompt: '点出读 /f/ 的声母。',
      promptClipId: 'snd_zh_f',
      tiles: [TapTile.letter('f'), TapTile.letter('t'), TapTile.letter('l'), TapTile.letter('h')],
      correctAnswer: 'f',
    ),
    TapItem(
      id: 'snd_zh_p',
      skill: ItemSkill.letterSound,
      prompt: '点出读 /p/ 的声母。',
      promptClipId: 'snd_zh_p',
      tiles: [TapTile.letter('b'), TapTile.letter('d'), TapTile.letter('p'), TapTile.letter('q')],
      correctAnswer: 'p',
    ),
    TapItem(
      id: 'snd_zh_h',
      skill: ItemSkill.letterSound,
      prompt: '点出读 /h/ 的声母。',
      promptClipId: 'snd_zh_h',
      tiles: [TapTile.letter('h'), TapTile.letter('k'), TapTile.letter('g'), TapTile.letter('n')],
      correctAnswer: 'h',
    ),
    TapItem(
      id: 'snd_zh_n',
      skill: ItemSkill.letterSound,
      prompt: '点出读 /n/ 的声母。',
      promptClipId: 'snd_zh_n',
      tiles: [TapTile.letter('n'), TapTile.letter('m'), TapTile.letter('l'), TapTile.letter('h')],
      correctAnswer: 'n',
    ),
  ],
  repeatedItemIds: ['snd_zh_b', 'snd_zh_d'],
);

const mandarinPictureRound = TapRoundBank(
  game: TapGame.soundCatcherPictures,
  language: LanguageCode.zh,
  reviewStatus: ContentReviewStatus.draft,
  reviewNote: _mandarinNote,
  practiceItems: [
    TapItem(
      id: 'pic_zh_p_y',
      skill: ItemSkill.firstSound,
      prompt: '点出读音以 y 开头的图片。',
      promptClipId: 'pic_zh_p_y',
      tiles: [
        TapTile.picture('yu', '🐟'),
        TapTile.picture('ma', '🐴'),
        TapTile.picture('niu', '🐮'),
      ],
      correctAnswer: 'yu',
    ),
  ],
  scoredItems: [
    TapItem(
      id: 'pic_zh_b',
      skill: ItemSkill.firstSound,
      prompt: '点出读音以 b 开头的图片。',
      promptClipId: 'pic_zh_b',
      tiles: [
        TapTile.picture('bi', '✏️'),
        TapTile.picture('ma', '🐴'),
        TapTile.picture('niu', '🐮'),
        TapTile.picture('deng', '💡'),
      ],
      correctAnswer: 'bi',
    ),
    TapItem(
      id: 'pic_zh_m',
      skill: ItemSkill.firstSound,
      prompt: '点出读音以 m 开头的图片。',
      promptClipId: 'pic_zh_m',
      tiles: [
        TapTile.picture('ma', '🐴'),
        TapTile.picture('niu', '🐮'),
        TapTile.picture('ji', '🐔'),
        TapTile.picture('yu', '🐟'),
      ],
      correctAnswer: 'ma',
    ),
    TapItem(
      id: 'pic_zh_d',
      skill: ItemSkill.firstSound,
      prompt: '点出读音以 d 开头的图片。',
      promptClipId: 'pic_zh_d',
      tiles: [
        TapTile.picture('deng', '💡'),
        TapTile.picture('bi', '✏️'),
        TapTile.picture('yu', '🐟'),
        TapTile.picture('ji', '🐔'),
      ],
      correctAnswer: 'deng',
    ),
    TapItem(
      id: 'pic_zh_read_shan',
      skill: ItemSkill.wordPicture,
      prompt: '读一读这个字，点出相配的图片。',
      promptClipId: 'pic_zh_read_word',
      cardText: '山',
      tiles: [
        TapTile.picture('shan', '⛰️'),
        TapTile.picture('shui', '💧'),
        TapTile.picture('huo', '🔥'),
        TapTile.picture('mu_wood', '🌳'),
      ],
      correctAnswer: 'shan',
    ),
    TapItem(
      id: 'pic_zh_read_ri',
      skill: ItemSkill.wordPicture,
      prompt: '读一读这个字，点出相配的图片。',
      promptClipId: 'pic_zh_read_word',
      cardText: '日',
      tiles: [
        TapTile.picture('ri', '☀️'),
        TapTile.picture('yue', '🌙'),
        TapTile.picture('mu_eye', '👁️'),
        TapTile.picture('tian', '🌾'),
      ],
      correctAnswer: 'ri',
    ),
  ],
  repeatedItemIds: ['pic_zh_b'],
);
