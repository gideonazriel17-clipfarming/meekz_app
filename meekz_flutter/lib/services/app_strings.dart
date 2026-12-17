import '../models/app_enums.dart';

/// The app's interface text in English, Bahasa Melayu and Mandarin.
///
/// A plain Dart string table (no localisation package). Screens call
/// [appText] with the current language instead of hard-coding English.
/// Child-facing game content (item prompts, game instructions) is not here;
/// it lives in `lib/game_content/`.
///
/// Malay and Mandarin wording is a DRAFT: it must be checked by a native
/// speaker before use with families. The disclaimer texts match the
/// server-side templates in `functions/templates/` word for word.
enum AppText {
  // ── General ────────────────────────────────────────────────────────────
  loading,
  back,
  tryAgain,
  start,
  continueLabel,
  exit,

  // ── Domains ────────────────────────────────────────────────────────────
  domainLiteracy,
  domainNumeracy,
  domainAttention,

  // ── Report screen ──────────────────────────────────────────────────────
  reportGenerating,
  reportTitle,
  reportDomainIndicators,
  reportBasedOnActivities,
  reportWhatResultsSuggest,
  reportNextSteps,
  reportGeneratedOn,
  reportBackToDashboard,
  indicatorLow,
  indicatorModerate,
  indicatorHigh,
  indicatorInconclusive,
  reportOverall,

  // ── Game screen (adult-facing) ─────────────────────────────────────────
  gameSaving,
  gameSaveFailed,
  gameLoadFailed,
  gameExitTitle,
  gameExitBody,
  gameReadyToBegin,
  gameStartActivity,
  gameQuestionSummary,
  gameGoNoGoSummary,
  gameInstructionLiteracy,
  gameInstructionNumeracy,
  gameInstructionAttention,

  // ── Game screen (child-facing buttons) ─────────────────────────────────
  gameSkipQuestion,
  gamePractice,
}

/// Review status of the interface wording, like the game content.
bool appTextIsDraft(LanguageCode language) => language != LanguageCode.en;

/// The interface text for [key] in [language]. Placeholders such as `{n}`
/// are replaced from [args] (`{'n': '2'}`).
String appText(
  LanguageCode language,
  AppText key, [
  Map<String, String> args = const {},
]) {
  var text = _texts[language]![key]!;
  args.forEach((name, value) => text = text.replaceAll('{$name}', value));
  return text;
}

/// The required screening disclaimer in [language]. Always shown on results.
String requiredDisclaimerText(LanguageCode language) => _disclaimers[language]!;

const Map<LanguageCode, String> _disclaimers = {
  LanguageCode.en:
      'This result is a preliminary screening indicator only. It is not a diagnosis and should not replace professional assessment by qualified medical, psychological, or educational professionals.',
  // DRAFT: same wording as functions/templates/ms.js; native check pending.
  LanguageCode.ms:
      'Keputusan ini hanyalah petunjuk saringan awal. Ia bukan diagnosis dan tidak boleh menggantikan penilaian profesional oleh pakar perubatan, psikologi, atau pendidikan yang berkelayakan.',
  // DRAFT: same wording as functions/templates/zh.js; native check pending.
  LanguageCode.zh: '此结果仅为初步筛查指标，并非诊断，不能取代合格医疗、心理或教育专业人员的专业评估。',
};

const Map<LanguageCode, Map<AppText, String>> _texts = {
  LanguageCode.en: {
    AppText.loading: 'Loading…',
    AppText.back: 'Back',
    AppText.tryAgain: 'Try again',
    AppText.start: 'Start',
    AppText.continueLabel: 'Continue',
    AppText.exit: 'Exit',
    AppText.domainLiteracy: 'Literacy',
    AppText.domainNumeracy: 'Numeracy',
    AppText.domainAttention: 'Attention',
    AppText.reportGenerating: 'Generating report…',
    AppText.reportTitle: 'Screening Report',
    AppText.reportDomainIndicators: 'Domain Indicators',
    AppText.reportBasedOnActivities: 'Based on completed activities',
    AppText.reportWhatResultsSuggest: 'What the results suggest',
    AppText.reportNextSteps: 'Recommended next steps',
    AppText.reportGeneratedOn: 'Generated on {date}',
    AppText.reportBackToDashboard: 'Back to Dashboard',
    AppText.indicatorLow: 'Low Indicator',
    AppText.indicatorModerate: 'Moderate Indicator',
    AppText.indicatorHigh: 'High Indicator',
    AppText.indicatorInconclusive: 'Inconclusive',
    AppText.reportOverall: 'Overall',
    AppText.gameSaving: 'Saving results…',
    AppText.gameSaveFailed:
        'The result could not be saved. Please check the internet connection and try again.',
    AppText.gameLoadFailed:
        'This activity could not be loaded. Please go back and try again.',
    AppText.gameExitTitle: 'Exit game?',
    AppText.gameExitBody: 'Progress for this domain will not be saved.',
    AppText.gameReadyToBegin: 'Ready to begin?',
    AppText.gameStartActivity: 'Start Activity',
    AppText.gameQuestionSummary: '{practice} practice + {scored} questions',
    AppText.gameGoNoGoSummary:
        '{practice} practice + {scored} pictures · about 1 minute',
    AppText.gameInstructionLiteracy:
        'Your child will answer short questions about letters, sounds and words by tapping an answer. There are 2 practice questions first. Read each question aloud exactly as written, but do not point to or hint at the answer.',
    AppText.gameInstructionNumeracy:
        'Your child will answer short questions about numbers, counting and comparing by tapping an answer. There are 2 practice questions first. Read each question aloud exactly as written, but do not point to or hint at the answer.',
    AppText.gameInstructionAttention:
        'Your child will see a star, a moon or a cloud, one at a time. They tap the star only, as quickly as they can, and do not tap the moon or the cloud. There are 3 practice pictures first. Please do not help during the game.',
    AppText.gameSkipQuestion: 'Skip this question',
    AppText.gamePractice: 'Practice',
  },
  // DRAFT: needs a native Malay speaker's check.
  LanguageCode.ms: {
    AppText.loading: 'Memuatkan…',
    AppText.back: 'Kembali',
    AppText.tryAgain: 'Cuba lagi',
    AppText.start: 'Mula',
    AppText.continueLabel: 'Teruskan',
    AppText.exit: 'Keluar',
    AppText.domainLiteracy: 'Literasi',
    AppText.domainNumeracy: 'Numerasi',
    AppText.domainAttention: 'Perhatian',
    AppText.reportGenerating: 'Menjana laporan…',
    AppText.reportTitle: 'Laporan Saringan',
    AppText.reportDomainIndicators: 'Petunjuk Domain',
    AppText.reportBasedOnActivities: 'Berdasarkan aktiviti yang telah selesai',
    AppText.reportWhatResultsSuggest: 'Apa yang ditunjukkan oleh keputusan',
    AppText.reportNextSteps: 'Langkah seterusnya yang disyorkan',
    AppText.reportGeneratedOn: 'Dijana pada {date}',
    AppText.reportBackToDashboard: 'Kembali ke Papan Pemuka',
    AppText.indicatorLow: 'Petunjuk Rendah',
    AppText.indicatorModerate: 'Petunjuk Sederhana',
    AppText.indicatorHigh: 'Petunjuk Tinggi',
    AppText.indicatorInconclusive: 'Tidak Muktamad',
    AppText.reportOverall: 'Keseluruhan',
    AppText.gameSaving: 'Menyimpan keputusan…',
    AppText.gameSaveFailed:
        'Keputusan tidak dapat disimpan. Sila semak sambungan internet dan cuba lagi.',
    AppText.gameLoadFailed:
        'Aktiviti ini tidak dapat dimuatkan. Sila kembali dan cuba lagi.',
    AppText.gameExitTitle: 'Keluar dari permainan?',
    AppText.gameExitBody: 'Kemajuan untuk domain ini tidak akan disimpan.',
    AppText.gameReadyToBegin: 'Sedia untuk bermula?',
    AppText.gameStartActivity: 'Mulakan Aktiviti',
    AppText.gameQuestionSummary: '{practice} latihan + {scored} soalan',
    AppText.gameGoNoGoSummary:
        '{practice} latihan + {scored} gambar · kira-kira 1 minit',
    AppText.gameInstructionLiteracy:
        'Anak anda akan menjawab soalan pendek tentang huruf, bunyi dan perkataan dengan mengetik jawapan. Terdapat 2 soalan latihan dahulu. Bacakan setiap soalan dengan kuat tepat seperti yang tertulis, tetapi jangan tunjuk atau beri petunjuk tentang jawapan.',
    AppText.gameInstructionNumeracy:
        'Anak anda akan menjawab soalan pendek tentang nombor, membilang dan membanding dengan mengetik jawapan. Terdapat 2 soalan latihan dahulu. Bacakan setiap soalan dengan kuat tepat seperti yang tertulis, tetapi jangan tunjuk atau beri petunjuk tentang jawapan.',
    AppText.gameInstructionAttention:
        'Anak anda akan melihat bintang, bulan atau awan, satu demi satu. Mereka ketik bintang sahaja, secepat yang boleh, dan tidak ketik bulan atau awan. Terdapat 3 gambar latihan dahulu. Sila jangan membantu semasa permainan.',
    AppText.gameSkipQuestion: 'Langkau soalan ini',
    AppText.gamePractice: 'Latihan',
  },
  // DRAFT: needs a native Mandarin speaker's check.
  LanguageCode.zh: {
    AppText.loading: '加载中…',
    AppText.back: '返回',
    AppText.tryAgain: '再试一次',
    AppText.start: '开始',
    AppText.continueLabel: '继续',
    AppText.exit: '退出',
    AppText.domainLiteracy: '读写',
    AppText.domainNumeracy: '数学',
    AppText.domainAttention: '专注',
    AppText.reportGenerating: '正在生成报告…',
    AppText.reportTitle: '筛查报告',
    AppText.reportDomainIndicators: '各领域指标',
    AppText.reportBasedOnActivities: '根据已完成的活动',
    AppText.reportWhatResultsSuggest: '结果显示什么',
    AppText.reportNextSteps: '建议的下一步',
    AppText.reportGeneratedOn: '生成日期：{date}',
    AppText.reportBackToDashboard: '返回主页',
    AppText.indicatorLow: '低指标',
    AppText.indicatorModerate: '中等指标',
    AppText.indicatorHigh: '高指标',
    AppText.indicatorInconclusive: '无法确定',
    AppText.reportOverall: '总体',
    AppText.gameSaving: '正在保存结果…',
    AppText.gameSaveFailed: '结果无法保存。请检查网络连接后再试一次。',
    AppText.gameLoadFailed: '无法加载此活动。请返回后再试一次。',
    AppText.gameExitTitle: '要退出游戏吗？',
    AppText.gameExitBody: '此领域的进度将不会被保存。',
    AppText.gameReadyToBegin: '准备好开始了吗？',
    AppText.gameStartActivity: '开始活动',
    AppText.gameQuestionSummary: '{practice} 道练习题 + {scored} 道题',
    AppText.gameGoNoGoSummary: '{practice} 张练习图 + {scored} 张图 · 约 1 分钟',
    AppText.gameInstructionLiteracy:
        '您的孩子将通过点击答案来回答关于字母、读音和词语的简短问题。开始前有 2 道练习题。请按原文大声读出每道题，但不要指出或暗示答案。',
    AppText.gameInstructionNumeracy:
        '您的孩子将通过点击答案来回答关于数字、数数和比较的简短问题。开始前有 2 道练习题。请按原文大声读出每道题，但不要指出或暗示答案。',
    AppText.gameInstructionAttention:
        '您的孩子会一次看到一颗星星、一个月亮或一朵云。看到星星时要尽快点击，看到月亮或云时不要点击。开始前有 3 张练习图。游戏进行时请不要提供帮助。',
    AppText.gameSkipQuestion: '跳过这一题',
    AppText.gamePractice: '练习',
  },
};
