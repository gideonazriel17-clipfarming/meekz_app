import '../models/app_enums.dart';
import 'game_item.dart';
import 'item_bank_en.dart';
import 'item_bank_ms.dart';
import 'item_bank_zh.dart';

/// Every question item bank (3 languages × literacy and numeracy).
const List<ItemBank> allItemBanks = [
  englishLiteracyBank,
  englishNumeracyBank,
  malayLiteracyBank,
  malayNumeracyBank,
  mandarinLiteracyBank,
  mandarinNumeracyBank,
];

/// The item bank for [language] and [domain].
///
/// Throws [ArgumentError] for [ScreeningDomain.attention], which uses the
/// go/no-go task rather than question items.
ItemBank itemBankFor(LanguageCode language, ScreeningDomain domain) {
  if (domain == ScreeningDomain.attention) {
    throw ArgumentError.value(
      domain,
      'domain',
      'The attention-related domain uses the go/no-go task, not an item bank',
    );
  }
  return allItemBanks.firstWhere(
    (bank) => bank.language == language && bank.domain == domain,
  );
}
