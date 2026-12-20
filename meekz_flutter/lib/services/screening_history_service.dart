import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_enums.dart';
import '../models/risk_classification.dart';
import '../models/screening_session.dart';
import 'firestore_paths.dart';
import 'screening_session_service.dart';

/// What happened to a screening, for the history list.
enum HistoryKind { completed, endedEarly, unfinished, discarded }

/// One screening of a child, with its rule-based result if it has one.
class HistoryEntry {
  const HistoryEntry({required this.session, required this.classification});

  final ScreeningSession session;

  /// The session's classification (the newest, if an older session has
  /// several), or null if it has none yet.
  final RiskClassification? classification;

  HistoryKind get kind {
    switch (session.status) {
      case ScreeningSessionStatus.completed:
      case ScreeningSessionStatus.repeatRecommended:
        return session.domainsCompleted.length < ScreeningDomain.values.length
            ? HistoryKind.endedEarly
            : HistoryKind.completed;
      case ScreeningSessionStatus.invalid:
        return HistoryKind.discarded;
      case ScreeningSessionStatus.notStarted:
      case ScreeningSessionStatus.inProgress:
        return HistoryKind.unfinished;
    }
  }

  /// Finished (fully or ended early), so it has a report.
  bool get hasReport =>
      kind == HistoryKind.completed || kind == HistoryKind.endedEarly;

  /// When it finished, or else when it started.
  DateTime? get date =>
      session.completedAt ?? session.startedAt ?? session.createdAt;
}

/// Reads a child's screenings and their results. Read-only: it never makes
/// or changes a classification (that stays with the classification
/// service and the report).
class ScreeningHistoryService {
  ScreeningHistoryService({
    FirebaseFirestore? firestore,
    ScreeningSessionService? sessions,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _sessions = sessions ?? ScreeningSessionService(firestore: firestore);

  final FirebaseFirestore _firestore;
  final ScreeningSessionService _sessions;

  /// Every screening of [childId], newest first.
  Future<List<HistoryEntry>> historyForChild({
    required String userId,
    required String childId,
  }) async {
    final sessions =
        await _sessions.getSessionsForChild(userId: userId, childId: childId);
    // One query for all of the child's classifications (equality filters
    // only, so no Firestore index is needed).
    final snapshot = await _firestore
        .collection(FirestorePaths.riskClassifications)
        .where('userId', isEqualTo: userId)
        .where('childId', isEqualTo: childId)
        .get();
    final newest = <String, RiskClassification>{};
    for (final doc in snapshot.docs) {
      final c = RiskClassification.fromFirestore(doc.data());
      final current = newest[c.sessionId];
      if (current == null || _isNewer(c.createdAt, current.createdAt)) {
        newest[c.sessionId] = c;
      }
    }
    return [
      for (final session in sessions)
        HistoryEntry(
          session: session,
          classification: newest[session.sessionId],
        ),
    ];
  }

  /// A missing time (write not yet confirmed) counts as newest.
  static bool _isNewer(DateTime? a, DateTime? b) {
    if (a == null) return b != null;
    if (b == null) return false;
    return a.isAfter(b);
  }
}

/// The newest screening that has a report, or null.
HistoryEntry? latestCompleted(List<HistoryEntry> entries) {
  for (final entry in entries) {
    if (entry.hasReport) return entry;
  }
  return null;
}

/// Screenings that can be compared: finished, with a result. Newest first.
List<HistoryEntry> comparable(List<HistoryEntry> entries) => [
      for (final entry in entries)
        if (entry.hasReport && entry.classification != null) entry,
    ];

/// The indicators shown in a comparison.
enum ComparedMeasure { overall, literacy, numeracy, attention }

/// One indicator in two screenings. Neutral: it says what changed, never
/// whether that is better or worse.
class IndicatorChange {
  const IndicatorChange(this.measure, this.from, this.to);

  final ComparedMeasure measure;
  final IndicatorLevel from;
  final IndicatorLevel to;

  bool get changed => from != to;
}

/// Compares the indicators of [earlier] and [later] (both need a result).
List<IndicatorChange> compareEntries(HistoryEntry earlier, HistoryEntry later) {
  final a = earlier.classification!;
  final b = later.classification!;
  return [
    IndicatorChange(
        ComparedMeasure.overall, a.overallIndicator, b.overallIndicator),
    IndicatorChange(
        ComparedMeasure.literacy, a.literacyIndicator, b.literacyIndicator),
    IndicatorChange(
        ComparedMeasure.numeracy, a.numeracyIndicator, b.numeracyIndicator),
    IndicatorChange(
        ComparedMeasure.attention, a.attentionIndicator, b.attentionIndicator),
  ];
}
