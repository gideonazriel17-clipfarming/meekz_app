import '../models/app_enums.dart';
import 'tap_literacy_banks.dart';
import 'tap_numeracy_banks.dart';
import 'tap_target_items.dart';

/// Every tap-target round bank: 3 languages × (2 literacy + 3 numeracy).
final List<TapRoundBank> allTapRoundBanks = [
  for (final language in LanguageCode.values) ...[
    ..._literacy[language]!,
    ..._numeracy[language]!,
  ],
];

const Map<LanguageCode, List<TapRoundBank>> _literacy = {
  LanguageCode.en: [englishLetterRound, englishPictureRound],
  LanguageCode.ms: [malayLetterRound, malayPictureRound],
  LanguageCode.zh: [mandarinLetterRound, mandarinPictureRound],
};

final Map<LanguageCode, List<TapRoundBank>> _numeracy = {
  LanguageCode.en: englishNumeracyRounds,
  LanguageCode.ms: malayNumeracyRounds,
  LanguageCode.zh: mandarinNumeracyRounds,
};

/// The rounds for [language] and [domain], in play order: literacy is Sound
/// Catcher (letters, then pictures); numeracy is "Which has more?", "Count
/// and tap", then "Find the number".
///
/// Throws [ArgumentError] for the attention-related domain, which keeps the
/// go/no-go game.
List<TapRoundBank> tapRoundsFor(LanguageCode language, ScreeningDomain domain) {
  return switch (domain) {
    ScreeningDomain.literacy => _literacy[language]!,
    ScreeningDomain.numeracy => _numeracy[language]!,
    ScreeningDomain.attention => throw ArgumentError.value(
        domain,
        'domain',
        'The attention-related domain uses the go/no-go game, not tap rounds',
      ),
  };
}
