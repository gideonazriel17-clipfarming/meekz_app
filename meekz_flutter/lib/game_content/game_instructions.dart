import '../models/app_enums.dart';
import 'game_item.dart';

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
  questionFinished('q_finished');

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
  },
};
