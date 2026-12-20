import 'package:cloud_firestore/cloud_firestore.dart';

import '../classification/risk_classification_service.dart';
import '../models/app_enums.dart';
import '../models/risk_classification.dart';
import '../models/screening_session.dart';
import 'game_result_service.dart';
import 'meekz_exception.dart';
import 'screening_session_service.dart';

/// Keeps a screening session's progress consistent:
///
/// - a domain counts as done when its game result is saved (the saved
///   result is the source of truth, so a save interrupted before the
///   session was updated is repaired, and the domain is not played twice);
/// - each session gets exactly ONE rule-based classification, made when all
///   three domains are finished, or when the adult ends the screening early
///   and opens the report (user decision, 21 Dec 2026).
///
/// It only calls the classification service; it never changes how results
/// are scored.
class SessionProgressService {
  SessionProgressService({
    FirebaseFirestore? firestore,
    ScreeningSessionService? sessions,
    GameResultService? results,
    RiskClassificationService? classifications,
  })  : _sessions = sessions ?? ScreeningSessionService(firestore: firestore),
        _results = results ?? GameResultService(firestore: firestore),
        _classifications =
            classifications ?? RiskClassificationService(firestore: firestore);

  final ScreeningSessionService _sessions;
  final GameResultService _results;
  final RiskClassificationService _classifications;

  /// Domains that have a saved game result in [sessionId].
  Future<Set<ScreeningDomain>> savedDomains({
    required String userId,
    required String sessionId,
  }) async {
    final results = await _results.getResultsForSession(
        userId: userId, sessionId: sessionId);
    return {for (final result in results) result.domain};
  }

  /// Loads the session, first adding any domain that has a saved result but
  /// is missing from domainsCompleted (the app closed between the two
  /// saves). Finished or discarded sessions are returned as they are.
  Future<ScreeningSession> loadSession({
    required String userId,
    required String sessionId,
  }) async {
    final session =
        await _sessions.getSession(userId: userId, sessionId: sessionId);
    if (!session.isOpen) {
      return session;
    }
    final saved = await savedDomains(userId: userId, sessionId: sessionId);
    final listed = session.domainsCompleted.toSet();
    if (saved.difference(listed).isEmpty) {
      return session;
    }
    await _sessions.updateDomainsCompleted(
      userId: userId,
      sessionId: sessionId,
      domainsCompleted: [
        for (final d in ScreeningDomain.values)
          if (listed.contains(d) || saved.contains(d)) d,
      ],
    );
    return _sessions.getSession(userId: userId, sessionId: sessionId);
  }

  /// Returns the session if [domain] can be played now; otherwise throws a
  /// [MeekzException] with a message for the adult.
  Future<ScreeningSession> checkCanPlay({
    required String userId,
    required String sessionId,
    required ScreeningDomain domain,
  }) async {
    final session = await loadSession(userId: userId, sessionId: sessionId);
    switch (session.status) {
      case ScreeningSessionStatus.completed:
      case ScreeningSessionStatus.repeatRecommended:
        throw const MeekzException(ProgressText.sessionFinished);
      case ScreeningSessionStatus.invalid:
        throw const MeekzException(ProgressText.sessionDiscarded);
      case ScreeningSessionStatus.notStarted:
      case ScreeningSessionStatus.inProgress:
        break;
    }
    if (session.domainsCompleted.contains(domain)) {
      throw const MeekzException(ProgressText.alreadyDone);
    }
    return session;
  }

  /// Call after the game result for [domain] is saved. Marks the domain as
  /// done and, when all three are done, makes the session's classification.
  Future<void> recordDomainFinished({
    required String userId,
    required String sessionId,
    required ScreeningDomain domain,
  }) async {
    // loadSession already adds the just-saved result's domain.
    final session = await loadSession(userId: userId, sessionId: sessionId);
    final done = session.domainsCompleted.toSet();
    if (!done.contains(domain)) {
      done.add(domain);
      await _sessions.updateDomainsCompleted(
        userId: userId,
        sessionId: sessionId,
        domainsCompleted: [
          for (final d in ScreeningDomain.values)
            if (done.contains(d)) d,
        ],
      );
    }
    if (done.length == ScreeningDomain.values.length) {
      await ensureClassification(userId: userId, sessionId: sessionId);
    }
  }

  /// The session's one classification: the existing one, or a new one.
  ///
  /// Sessions saved before 21 Dec 2026 can hold a classification made
  /// before their last activity was played. A classification older than
  /// the newest game result is out of date, so a new one is made (reads
  /// always take the newest).
  Future<RiskClassification> ensureClassification({
    required String userId,
    required String sessionId,
  }) async {
    final existing = await _classifications.getClassificationForSession(
      userId: userId,
      sessionId: sessionId,
    );
    if (existing != null &&
        await _isCurrent(existing, userId: userId, sessionId: sessionId)) {
      return existing;
    }
    return _classifications.generateClassification(
      userId: userId,
      sessionId: sessionId,
    );
  }

  Future<bool> _isCurrent(
    RiskClassification classification, {
    required String userId,
    required String sessionId,
  }) async {
    final made = classification.createdAt;
    if (made == null) {
      return true; // written moments ago
    }
    final results =
        await _results.getResultsForSession(userId: userId, sessionId: sessionId);
    return results.every((result) {
      final saved = result.createdAt;
      return saved != null && !saved.isAfter(made);
    });
  }

  /// Ends an open screening before all three activities are done and makes
  /// its one classification. The classifier shows activities not done as
  /// inconclusive; the report labels the screening as incomplete. Needs at
  /// least one finished activity.
  Future<RiskClassification> endEarly({
    required String userId,
    required String sessionId,
  }) async {
    final session = await loadSession(userId: userId, sessionId: sessionId);
    if (!session.isOpen) {
      throw const MeekzException(ProgressText.sessionFinished);
    }
    if (session.domainsCompleted.isEmpty) {
      throw const MeekzException(ProgressText.nothingToReport);
    }
    // Close first: if the app stops in between, the report makes the
    // classification later, and no further activity can change it.
    await _sessions.completeSession(userId: userId, sessionId: sessionId);
    return ensureClassification(userId: userId, sessionId: sessionId);
  }

  /// Discards an open screening: it is closed as invalid and never makes a
  /// report. Its saved data stays until the child's profile is deleted.
  Future<void> discard({
    required String userId,
    required String sessionId,
  }) async {
    final session =
        await _sessions.getSession(userId: userId, sessionId: sessionId);
    if (!session.isOpen) {
      throw const MeekzException(ProgressText.sessionFinished);
    }
    await _sessions.markSessionInvalid(userId: userId, sessionId: sessionId);
  }
}

/// Messages for the adult (gathered here for localisation later).
abstract final class ProgressText {
  static const alreadyDone =
      'This activity is already done for this screening. Each activity can '
      'be played once per screening.';
  static const sessionFinished =
      'This screening is already finished. Start a new screening to play '
      'again.';
  static const sessionDiscarded =
      'This screening was discarded. Start a new screening to play again.';
  static const nothingToReport =
      'Finish at least one activity before ending the screening early.';
}
