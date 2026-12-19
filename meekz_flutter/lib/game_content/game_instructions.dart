import '../models/app_enums.dart';
import 'game_item.dart';
import 'tap_target_items.dart';

/// Child-facing game instructions and feedback, per language.
///
/// These lines are game content (shown and, later, spoken to the child),
/// like the item prompts in the item banks, so they live here rather than in
/// the app's interface text. Each key has a stable [InstructionKey.id] that
/// audio files will be named after, so never rename an ID once recordings
/// exist.
///
/// Malay and Mandarin wording is a DRAFT: it must be checked by a native
/// speaker before use with children.
enum InstructionKey {
  // ── Go/no-go (attention-related task behaviour) ───────────────────────
  goNoGoPracticeIntro('gng_practice_intro'),
  goNoGoWellDone('gng_well_done'),
  goNoGoMissedStar('gng_missed_star'),
  goNoGoTappedNoGo('gng_tapped_no_go'),
  goNoGoScoredIntro('gng_scored_intro'),
  goNoGoFinished('gng_finished'),

  // ── Question games (literacy and numeracy) ────────────────────────────
  questionPracticeIntro('q_practice_intro'),
  questionPracticeCorrect('q_practice_correct'),
  questionPracticeTryAgain('q_practice_try_again'),
  questionScoredIntro('q_scored_intro'),
  questionFinished('q_finished'),

  // ── Tap-target games (literacy and numeracy) ──────────────────────────
  // Practice feedback reuses questionPracticeCorrect / TryAgain, and the
  // "now your turn" line reuses questionScoredIntro.
  tapLettersTitle('tap_letters_title'),
  tapLettersIntro('tap_letters_intro'),
  tapPicturesTitle('tap_pictures_title'),
  tapPicturesIntro('tap_pictures_intro'),
  tapMoreTitle('tap_more_title'),
  tapMoreIntro('tap_more_intro'),
  tapCountTitle('tap_count_title'),
  tapCountIntro('tap_count_intro'),
  tapNumberTitle('tap_number_title'),
  tapNumberIntro('tap_number_intro'),

  /// Shown with three stars at the end of every round. Stars are for
  /// finishing the round, not for right answers.
  tapRoundStars('tap_round_stars'),
  tapAllDone('tap_all_done');

  const InstructionKey(this.id);

  /// Stable ID used for audio file names. Never change once recorded.
  final String id;
}

/// Review status of the instruction wording in [language].
ContentReviewStatus instructionReviewStatus(LanguageCode language) =>
    language == LanguageCode.en
        ? ContentReviewStatus.reviewed
        : ContentReviewStatus.draft;

/// The audio clip ID for [key] in [language], for example
/// `ins_en_gng_well_done`. Item prompts use their item ID as the clip ID.
String instructionClipId(LanguageCode language, InstructionKey key) =>
    'ins_${language.name}_${key.id}';

/// The title and introduction keys of a tap-target [game].
(InstructionKey title, InstructionKey intro) tapGameInstructions(TapGame game) =>
    switch (game) {
      TapGame.soundCatcherLetters => (
          InstructionKey.tapLettersTitle,
          InstructionKey.tapLettersIntro
        ),
      TapGame.soundCatcherPictures => (
          InstructionKey.tapPicturesTitle,
          InstructionKey.tapPicturesIntro
        ),
      TapGame.whichHasMore => (
          InstructionKey.tapMoreTitle,
          InstructionKey.tapMoreIntro
        ),
      TapGame.tapObjects => (
          InstructionKey.tapCountTitle,
          InstructionKey.tapCountIntro
        ),
      TapGame.tapNumber => (
          InstructionKey.tapNumberTitle,
          InstructionKey.tapNumberIntro
        ),
    };

/// The instruction text for [key] in [language].
String instructionText(LanguageCode language, InstructionKey key) =>
    _texts[language]![key]!;

const Map<LanguageCode, Map<InstructionKey, String>> _texts = {
  LanguageCode.en: {
    InstructionKey.goNoGoPracticeIntro:
        'When you see a star, tap it! When you see a moon or a cloud, do not tap. Let us practise.',
    InstructionKey.goNoGoWellDone: 'Well done!',
    InstructionKey.goNoGoMissedStar: 'Tap the star when you see it.',
    InstructionKey.goNoGoTappedNoGo: 'Oops! Do not tap the moon or the cloud.',
    InstructionKey.goNoGoScoredIntro:
        'Now let us play. Tap only the stars, as quickly as you can.',
    InstructionKey.goNoGoFinished: 'All done. Great job!',
    InstructionKey.questionPracticeIntro:
        'Let us practise first. Listen, then tap your answer.',
    InstructionKey.questionPracticeCorrect: 'That is right!',
    InstructionKey.questionPracticeTryAgain:
        'Good try! This is the right answer.',
    InstructionKey.questionScoredIntro:
        'Now it is your turn. Listen carefully, then tap your answer.',
    InstructionKey.questionFinished: 'All done. Great job!',
    InstructionKey.tapLettersTitle: 'Sound Catcher',
    InstructionKey.tapLettersIntro:
        'Listen to the sound, then tap the letter that makes it.',
    InstructionKey.tapPicturesTitle: 'Picture Catcher',
    InstructionKey.tapPicturesIntro:
        'Listen carefully, then tap the picture.',
    InstructionKey.tapMoreTitle: 'Which Has More?',
    InstructionKey.tapMoreIntro:
        'Look at both sides. Tap the side that has more, as quickly as you can.',
    InstructionKey.tapCountTitle: 'Count and Tap',
    InstructionKey.tapCountIntro:
        'Tap as many things as I say, then tap the tick.',
    InstructionKey.tapNumberTitle: 'Find the Number',
    InstructionKey.tapNumberIntro: 'Listen, then tap the number I say.',
    InstructionKey.tapRoundStars: 'Great job! You earned three stars.',
    InstructionKey.tapAllDone: 'All done! Thank you for playing.',
  },
  // DRAFT: needs a native Malay speaker's check.
  LanguageCode.ms: {
    InstructionKey.goNoGoPracticeIntro:
        'Apabila kamu nampak bintang, ketik! Apabila kamu nampak bulan atau awan, jangan ketik. Mari berlatih.',
    InstructionKey.goNoGoWellDone: 'Bagus!',
    InstructionKey.goNoGoMissedStar: 'Ketik bintang apabila kamu nampak.',
    InstructionKey.goNoGoTappedNoGo: 'Alamak! Jangan ketik bulan atau awan.',
    InstructionKey.goNoGoScoredIntro:
        'Sekarang mari bermain. Ketik bintang sahaja, secepat yang boleh.',
    InstructionKey.goNoGoFinished: 'Sudah selesai. Syabas!',
    InstructionKey.questionPracticeIntro:
        'Mari berlatih dahulu. Dengar, kemudian ketik jawapan kamu.',
    InstructionKey.questionPracticeCorrect: 'Betul!',
    InstructionKey.questionPracticeTryAgain:
        'Cubaan yang baik! Ini jawapan yang betul.',
    InstructionKey.questionScoredIntro:
        'Sekarang giliran kamu. Dengar baik-baik, kemudian ketik jawapan kamu.',
    InstructionKey.questionFinished: 'Sudah selesai. Syabas!',
    InstructionKey.tapLettersTitle: 'Penangkap Bunyi',
    InstructionKey.tapLettersIntro:
        'Dengar bunyinya, kemudian ketik huruf yang membuat bunyi itu.',
    InstructionKey.tapPicturesTitle: 'Penangkap Gambar',
    InstructionKey.tapPicturesIntro:
        'Dengar baik-baik, kemudian ketik gambarnya.',
    InstructionKey.tapMoreTitle: 'Mana Lebih Banyak?',
    InstructionKey.tapMoreIntro:
        'Lihat kedua-dua belah. Ketik belah yang lebih banyak, secepat yang boleh.',
    InstructionKey.tapCountTitle: 'Kira dan Ketik',
    InstructionKey.tapCountIntro:
        'Ketik benda sebanyak yang disebut, kemudian ketik tanda betul.',
    InstructionKey.tapNumberTitle: 'Cari Nombor',
    InstructionKey.tapNumberIntro: 'Dengar, kemudian ketik nombor yang disebut.',
    InstructionKey.tapRoundStars: 'Syabas! Kamu dapat tiga bintang.',
    InstructionKey.tapAllDone: 'Sudah selesai! Terima kasih kerana bermain.',
  },
  // DRAFT: needs a native Mandarin speaker's check.
  LanguageCode.zh: {
    InstructionKey.goNoGoPracticeIntro: '看到星星就点一下！看到月亮或云，不要点。我们先来练习。',
    InstructionKey.goNoGoWellDone: '做得好！',
    InstructionKey.goNoGoMissedStar: '看到星星时要点一下哦。',
    InstructionKey.goNoGoTappedNoGo: '哎呀！月亮和云不要点。',
    InstructionKey.goNoGoScoredIntro: '现在开始游戏。只点星星，越快越好。',
    InstructionKey.goNoGoFinished: '完成了，你真棒！',
    InstructionKey.questionPracticeIntro: '我们先来练习。先听，再点你的答案。',
    InstructionKey.questionPracticeCorrect: '答对了！',
    InstructionKey.questionPracticeTryAgain: '试得很好！这是正确答案。',
    InstructionKey.questionScoredIntro: '现在轮到你了。仔细听，然后点你的答案。',
    InstructionKey.questionFinished: '完成了，你真棒！',
    InstructionKey.tapLettersTitle: '声音捕手',
    InstructionKey.tapLettersIntro: '听一听这个音，然后点出发这个音的字母。',
    InstructionKey.tapPicturesTitle: '图片捕手',
    InstructionKey.tapPicturesIntro: '仔细听，然后点出图片。',
    InstructionKey.tapMoreTitle: '哪边比较多？',
    InstructionKey.tapMoreIntro: '看看两边，点出比较多的那一边，越快越好。',
    InstructionKey.tapCountTitle: '数一数，点一点',
    InstructionKey.tapCountIntro: '我说几个，你就点几个，然后点一下勾。',
    InstructionKey.tapNumberTitle: '找数字',
    InstructionKey.tapNumberIntro: '听一听，然后点出我说的数字。',
    InstructionKey.tapRoundStars: '真棒！你得到了三颗星星。',
    InstructionKey.tapAllDone: '全部完成了！谢谢你来玩。',
  },
};
