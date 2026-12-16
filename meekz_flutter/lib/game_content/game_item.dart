import '../models/app_enums.dart';

/// The skill a question item measures. Counts per bank follow the
/// "Meekz Game Content Specification (Draft v0.1)".
enum ItemSkill {
  // Literacy-related
  letterSound,
  firstSound,
  syllableBlending,
  wordPicture,

  // Numeracy-related
  numberRecognition,
  counting,
  symbolicComparison,
  dotComparison,
  sequence,
  arithmetic,
}

/// One multiple-choice question item, written for one language.
///
/// [prompt] is the text shown (and, later, spoken) to the child. [options]
/// are in their authored order; the session scheduler shuffles them every
/// time the item is shown, so authored order never reaches the screen.
class QuestionItem {
  const QuestionItem({
    required this.id,
    required this.skill,
    required this.prompt,
    required this.visual,
    required this.options,
    required this.correctOption,
  });

  /// Unique across every bank, for example `lit_en_ls1`.
  final String id;
  final ItemSkill skill;
  final String prompt;
  final String visual;
  final List<String> options;
  final String correctOption;
}

/// Review status of a bank's wording.
enum ContentReviewStatus {
  /// Written in the author's own language and checked by the author.
  reviewed,

  /// Machine-assisted or non-native draft. Must be checked by a native
  /// speaker (and, for Mandarin literacy, a Chinese-language teacher)
  /// before use with children.
  draft,
}

/// The items for one language and one question-based domain (literacy or
/// numeracy). The attention-related domain uses the go/no-go task instead
/// (see go_no_go.dart), so it has no item bank.
class ItemBank {
  const ItemBank({
    required this.language,
    required this.domain,
    required this.reviewStatus,
    required this.reviewNote,
    required this.practiceItems,
    required this.scoredItems,
    required this.repeatedItemIds,
  });

  final LanguageCode language;
  final ScreeningDomain domain;
  final ContentReviewStatus reviewStatus;

  /// Who must check this bank, and what is uncertain. Empty when reviewed.
  final String reviewNote;

  /// Shown before the scored block; never scored.
  final List<QuestionItem> practiceItems;

  /// Scored in this order.
  final List<QuestionItem> scoredItems;

  /// IDs of scored items shown a second time (with reshuffled options) to
  /// check answer consistency.
  final List<String> repeatedItemIds;

  bool get isDraft => reviewStatus == ContentReviewStatus.draft;
}
