import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/classification/risk_classification_service.dart';
import 'package:meekz/models/app_enums.dart';

import '../app_test/fake_firestore.dart';

Map<String, dynamic> _classification(
  String id, {
  required String overall,
  Object? createdAt,
  String sessionId = 's1',
  String userId = 'u1',
}) =>
    {
      'classificationId': id,
      'sessionId': sessionId,
      'childId': 'c1',
      'userId': userId,
      'literacyIndicator': 'low',
      'numeracyIndicator': 'low',
      'attentionIndicator': 'low',
      'overallIndicator': overall,
      'reliabilityFlag': 'valid',
      'reasonCodes': <String>[],
      'disclaimer': 'd',
      'createdAt': createdAt,
    };

Timestamp _at(int minute) =>
    Timestamp.fromDate(DateTime.utc(2026, 12, 19, 10, minute));

void main() {
  // Sessions saved before 21 Dec 2026 can hold one classification per
  // finished domain. The newest one covers every domain, so it is the one
  // to show.
  test('getClassificationForSession returns the newest classification',
      () async {
    final fs = FakeFirestore()
      ..seed('riskClassifications', 'a',
          _classification('a', overall: 'inconclusive', createdAt: _at(1)))
      ..seed('riskClassifications', 'c',
          _classification('c', overall: 'moderate', createdAt: _at(3)))
      ..seed('riskClassifications', 'b',
          _classification('b', overall: 'low', createdAt: _at(2)));
    final found = await RiskClassificationService(firestore: fs)
        .getClassificationForSession(userId: 'u1', sessionId: 's1');
    expect(found!.classificationId, 'c');
    expect(found.overallIndicator, IndicatorLevel.moderate);
  });

  test('a classification whose time is not yet confirmed counts as newest',
      () async {
    final fs = FakeFirestore()
      ..seed('riskClassifications', 'a',
          _classification('a', overall: 'low', createdAt: _at(5)))
      ..seed('riskClassifications', 'b',
          _classification('b', overall: 'high', createdAt: null));
    final found = await RiskClassificationService(firestore: fs)
        .getClassificationForSession(userId: 'u1', sessionId: 's1');
    expect(found!.classificationId, 'b');
  });

  test('only the owner\'s classifications for that session are considered, '
      'and none gives null', () async {
    final fs = FakeFirestore()
      ..seed('riskClassifications', 'x',
          _classification('x', overall: 'high', createdAt: _at(9), userId: 'u2'))
      ..seed('riskClassifications', 'y',
          _classification('y',
              overall: 'high', createdAt: _at(9), sessionId: 's2'));
    final service = RiskClassificationService(firestore: fs);
    expect(
        await service.getClassificationForSession(userId: 'u1', sessionId: 's1'),
        isNull);
  });
}
