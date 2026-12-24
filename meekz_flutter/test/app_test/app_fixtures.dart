// Test data written through the real services into a FakeFirestore.

import 'package:meekz/models/app_enums.dart';
import 'package:meekz/services/game_result_service.dart';

import 'fake_firestore.dart';

const testUid = 'u1';
const otherUid = 'u2';

/// An adult profile (consent given unless [consent] is false).
void seedAdult(FakeFirestore fs,
    {String uid = testUid, bool consent = true, String name = 'Aina Tan'}) {
  fs.seed('users', uid, {
    'userId': uid,
    'name': name,
    'email': '$uid@example.test',
    'role': 'parent',
    'consentAccepted': consent,
    'createdAt': null,
    'updatedAt': null,
  });
}

/// A child profile.
void seedChild(
  FakeFirestore fs,
  String childId, {
  String uid = testUid,
  String name = 'Adam',
  String language = 'ms',
  bool deleted = false,
  DateTime? deletedAt,
  bool deletionPending = false,
}) {
  fs.seed('children', childId, {
    'childId': childId,
    'userId': uid,
    'nameOrNickname': name,
    'age': 7,
    'gender': null,
    'schoolYear': null,
    'preferredLanguage': language,
    'isDeleted': deleted,
    'deletedAt': deletedAt,
    if (deletionPending) 'deletionPending': true,
    'createdAt': null,
    'updatedAt': null,
  });
}

/// A screening session.
void seedSession(
  FakeFirestore fs,
  String sessionId, {
  String childId = 'c1',
  String uid = testUid,
  String status = 'in_progress',
  List<String> done = const [],
  String language = 'ms',
  DateTime? createdAt,
  DateTime? completedAt,
}) {
  fs.seed('screeningSessions', sessionId, {
    'sessionId': sessionId,
    'childId': childId,
    'userId': uid,
    'language': language,
    'startedAt': createdAt,
    'completedAt': completedAt,
    'status': status,
    'consentConfirmed': true,
    'domainsCompleted': done,
    'createdAt': createdAt,
  });
}

/// Saves a game result through the real GameResultService.
Future<void> saveResult(
  FakeFirestore fs,
  String sessionId,
  ScreeningDomain domain, {
  String childId = 'c1',
  String uid = testUid,
  int correct = 9,
  int total = 10,
}) {
  return GameResultService(firestore: fs).saveGameResult(
    userId: uid,
    sessionId: sessionId,
    childId: childId,
    domain: domain,
    gameType: 'test',
    totalQuestions: total,
    correctAnswers: correct,
    incorrectAnswers: total - correct,
    averageResponseTimeMs: 1500,
    missedPrompts: 0,
    inactivityCount: 0,
    repeatedErrors: 0,
    randomResponseFlag: false,
    completed: true,
    completionRate: 1.0,
    consistencyScore: 1.0,
  );
}

/// A classification, stored directly (as the classifier would save it).
void seedClassification(
  FakeFirestore fs,
  String id,
  String sessionId, {
  String childId = 'c1',
  String uid = testUid,
  String overall = 'low',
  String literacy = 'low',
  String numeracy = 'low',
  String attention = 'low',
  String reliability = 'valid',
  DateTime? createdAt,
}) {
  fs.seed('riskClassifications', id, {
    'classificationId': id,
    'sessionId': sessionId,
    'childId': childId,
    'userId': uid,
    'literacyIndicator': literacy,
    'numeracyIndicator': numeracy,
    'attentionIndicator': attention,
    'overallIndicator': overall,
    'reliabilityFlag': reliability,
    'reasonCodes': <String>[],
    'disclaimer': 'This result is a preliminary screening indicator only.',
    'createdAt': createdAt,
  });
}

/// A finished screening with its classification, on [day] of Dec 2026.
void seedFinished(
  FakeFirestore fs,
  String sessionId,
  int day, {
  String childId = 'c1',
  String overall = 'low',
  String literacy = 'low',
  String numeracy = 'low',
  String attention = 'low',
  String reliability = 'valid',
  List<String> done = const ['literacy', 'numeracy', 'attention'],
}) {
  seedSession(fs, sessionId,
      childId: childId,
      status: 'completed',
      done: done,
      createdAt: DateTime(2026, 12, day, 9),
      completedAt: DateTime(2026, 12, day, 9, 30));
  seedClassification(fs, 'cls_$sessionId', sessionId,
      childId: childId,
      overall: overall,
      literacy: literacy,
      numeracy: numeracy,
      attention: attention,
      reliability: reliability,
      createdAt: DateTime(2026, 12, day, 9, 30));
}
