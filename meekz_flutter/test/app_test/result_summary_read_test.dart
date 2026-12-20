import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/services/result_summary_service.dart';

import 'fake_firestore.dart';

Map<String, dynamic> _summary(String id, Object? createdAt) => {
      'summaryId': id,
      'sessionId': 's1',
      'childId': 'c1',
      'userId': 'u1',
      'explanationText': 'text $id',
      'recommendationText': 'r',
      'generatedBy': 'template',
      'disclaimer': 'd',
      'createdAt': createdAt,
    };

void main() {
  test('getSummaryForSession returns the newest summary (known bug fix)',
      () async {
    final fs = FakeFirestore()
      ..seed('resultSummaries', 'old',
          _summary('old', Timestamp.fromDate(DateTime.utc(2026, 12, 1))))
      ..seed('resultSummaries', 'new',
          _summary('new', Timestamp.fromDate(DateTime.utc(2026, 12, 2))));
    final found = await ResultSummaryService(firestore: fs)
        .getSummaryForSession(userId: 'u1', sessionId: 's1');
    expect(found!.summaryId, 'new');
  });

  test('no summary gives null', () async {
    expect(
        await ResultSummaryService(firestore: FakeFirestore())
            .getSummaryForSession(userId: 'u1', sessionId: 's1'),
        isNull);
  });
}
