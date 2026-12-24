import '../models/app_enums.dart';
import 'game_item.dart';

/// Tap-the-target games (design approved by the user, 19 Dec 2026).
///
/// Instead of choosing a text answer from a list, the child taps a large
/// target: a letter, a picture, a group of dots, a number or objects. Each
/// round is scheduled by the existing [SessionScheduler] (tile order is
/// shuffled on every showing, repeats come at least 4 trials later) and
/// scored with the existing question-session rules, so the classifier sees
/// the same gameResults fields as before.
enum TapGame {
  /// Literacy-related: hear a sound, tap the letter that makes it.
  soundCatcherLetters(ScreeningDomain.literacy),

  /// Literacy-related: hear a first sound and tap the picture, or read a
  /// word on a card and tap the matching picture.
  soundCatcherPictures(ScreeningDomain.literacy),

  /// Numeracy-related: speeded comparison of two dot groups or two numbers.
  whichHasMore(ScreeningDomain.numeracy),

  /// Numeracy-related: tap exactly N objects, then the tick.
  tapObjects(ScreeningDomain.numeracy),

  /// Numeracy-related: hear a number, tap its numeral.
  tapNumber(ScreeningDomain.numeracy);

  const TapGame(this.domain);

  final ScreeningDomain domain;
}

/// What a tile shows.
enum TileKind { letter, picture, numeral, dots, object, blank }

/// One tappable tile.
///
/// [id] is what gets recorded when the tile is chosen (and compared between
/// a trial and its repeat), so it is stable and never shown. [label] is what
/// the child sees: a letter, an emoji picture, a numeral or an object emoji.
/// [quantity] is the amount a dots or numeral tile stands for.
class TapTile {
  const TapTile.letter(String letter)
      : id = letter,
        label = letter,
        kind = TileKind.letter,
        quantity = null;

  const TapTile.picture(this.id, this.label)
      : kind = TileKind.picture,
        quantity = null;

  /// A numeral; [value] is shown as written, for example '15'.
  const TapTile.numeral(String value, int this.quantity)
      : id = value,
        label = value,
        kind = TileKind.numeral;

  /// A numeral in a comparison trial. Its ID is prefixed so it can never be
  /// confused with a dots tile of the same amount.
  const TapTile.compareNumeral(this.id, String value, int this.quantity)
      : label = value,
        kind = TileKind.numeral;

  /// A group of [quantity] dots. The arrangement is drawn at random each
  /// time, so only the amount matters.
  const TapTile.dots(this.id, int this.quantity)
      : label = '',
        kind = TileKind.dots;

  /// One object to count (tap objects game).
  const TapTile.object(this.id, this.label)
      : kind = TileKind.object,
        quantity = null;

  /// An empty grid cell (tap objects game), so the objects are scattered.
  const TapTile.blank(this.id)
      : label = '',
        kind = TileKind.blank,
        quantity = null;

  final String id;
  final String label;
  final TileKind kind;
  final int? quantity;
}

/// One tap-target trial, written for one language.
class TapItem {
  const TapItem({
    required this.id,
    required this.skill,
    required this.prompt,
    required this.promptClipId,
    required this.tiles,
    required this.correctAnswer,
    this.cardText,
    this.targetCount,
  });

  /// Unique across every bank, for example `snd_en_b`.
  final String id;
  final ItemSkill skill;

  /// Spoken to the child (or read aloud by the adult until audio exists).
  final String prompt;

  /// The audio clip for [prompt]. Trials with identical wording share one
  /// clip, for example every "Which side has more dots?" trial.
  final String promptClipId;

  /// In authored order; the scheduler shuffles them on every showing, and
  /// the shuffled order is the grid layout.
  final List<TapTile> tiles;

  /// The tile ID to tap. For [TapGame.tapObjects] it is the number of
  /// objects to tap, written as digits (for example '4').
  final String correctAnswer;

  /// A word shown on a card for the child to read (read-the-word items).
  /// It is never part of [prompt], so the adult must not read it aloud.
  final String? cardText;

  /// [TapGame.tapObjects] only: how many objects to tap.
  final int? targetCount;

  /// The same trial as a [QuestionItem], so the existing scheduler and
  /// scoring can run it: options are the tile IDs.
  QuestionItem toQuestionItem() => QuestionItem(
        id: id,
        skill: skill,
        prompt: prompt,
        visual: cardText ?? '',
        options: [for (final tile in tiles) tile.id],
        correctOption: correctAnswer,
      );
}

/// The trials for one round of one game in one language.
class TapRoundBank {
  const TapRoundBank({
    required this.game,
    required this.language,
    required this.reviewStatus,
    required this.reviewNote,
    required this.practiceItems,
    required this.scoredItems,
    required this.repeatedItemIds,
  });

  final TapGame game;
  final LanguageCode language;
  final ContentReviewStatus reviewStatus;

  /// Who must check this bank, and what is uncertain. Empty when reviewed.
  final String reviewNote;

  /// Shown first with feedback; never scored.
  final List<TapItem> practiceItems;

  /// Scored in this order (standardised administration).
  final List<TapItem> scoredItems;

  /// Scored items shown a second time to check answer consistency.
  final List<String> repeatedItemIds;

  ScreeningDomain get domain => game.domain;

  /// Any item of this bank by ID. Throws [StateError] if unknown.
  TapItem itemById(String id) =>
      [...practiceItems, ...scoredItems].firstWhere((item) => item.id == id);

  /// This round as an [ItemBank] for [SessionScheduler.build].
  ItemBank toItemBank() => ItemBank(
        language: language,
        domain: domain,
        reviewStatus: reviewStatus,
        reviewNote: reviewNote,
        practiceItems: [for (final i in practiceItems) i.toQuestionItem()],
        scoredItems: [for (final i in scoredItems) i.toQuestionItem()],
        repeatedItemIds: repeatedItemIds,
      );
}
