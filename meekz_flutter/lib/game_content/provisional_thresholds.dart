/// PROVISIONAL THRESHOLDS — NOT VALIDATED.
///
/// Every number in this file is a starting value chosen for the Meekz
/// prototype from the design discussion and the Game Content Specification
/// (Draft v0.1). None has been calibrated or validated against children's
/// data, clinical judgement or teacher ratings. They decide only whether a
/// game result is marked as possibly random responding (a reliability
/// concern); they never diagnose, confirm or label anything.
///
/// Keep all such thresholds here, in one place, so they are easy to review,
/// report in Chapter 3/5 as provisional, and change after UAT. Tests pin
/// each value so that any change is deliberate.
abstract final class ProvisionalThresholds {
  // ── Question items (literacy and numeracy) ────────────────────────────

  /// Flag when at least this many repeated pairs got different answers
  /// (out of the 3 repeated pairs per session). Replaces the old rule where a
  /// single changed answer set the flag.
  static const int questionPairMismatchesForFlag = 2;

  /// Flag when at least this many scored answers arrive before the spoken
  /// prompt has finished playing.
  static const int questionAnswersBeforeAudioEndForFlag = 3;

  // ── Go/no-go (attention-related task behaviour) ───────────────────────

  /// A tap faster than this (strictly less) is too fast to be a response to
  /// the picture.
  static const int goNoGoFastTapMs = 200;

  /// Flag when too-fast taps happen on at least this share of scored trials.
  static const double goNoGoFastTapShareOfTrials = 0.20;

  /// Flag when the child taps on at least this share of no-go trials
  /// (tapping almost everything regardless of the picture).
  static const double goNoGoNoGoTapShare = 0.80;

  // ── Report explanation (describes answers only; never scores) ─────────

  /// An answered item that took at least this long counts as a "slow answer"
  /// in the data the AI explanation receives. It changes no indicator and no
  /// flag. Approved as provisional, 22 Dec 2026. The Worker keeps a copy in
  /// explanation_worker/src/provisionalThresholds.js (a test checks they match).
  static const int slowAnswerMs = 5000;
}
