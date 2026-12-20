import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/services/screening_history_service.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';

void main() {
  late FakeFirestore fs;
  late ScreeningHistoryService history;

  setUp(() {
    fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c1');
    history = ScreeningHistoryService(firestore: fs);
  });

  test('a child\'s screenings, newest first, each with its result', () async {
    seedFinished(fs, 'a', 1, overall: 'moderate');
    seedFinished(fs, 'b', 10, overall: 'low');
    seedSession(fs, 'open', createdAt: DateTime(2026, 12, 15));
    seedFinished(fs, 'other', 12, childId: 'c2');
    final entries =
        await history.historyForChild(userId: testUid, childId: 'c1');
    expect(entries.map((e) => e.session.sessionId), ['open', 'b', 'a']);
    expect(entries[0].classification, isNull);
    expect(entries[1].classification!.overallIndicator, IndicatorLevel.low);
    expect(
        entries[2].classification!.overallIndicator, IndicatorLevel.moderate);
    expect(entries[1].kind, HistoryKind.completed);
    expect(entries[0].kind, HistoryKind.unfinished);
  });

  test('the newest classification of a session is used', () async {
    seedFinished(fs, 'a', 1, overall: 'low');
    seedClassification(fs, 'newer', 'a',
        overall: 'high', createdAt: DateTime(2026, 12, 1, 10));
    final entries =
        await history.historyForChild(userId: testUid, childId: 'c1');
    expect(entries.single.classification!.classificationId, 'newer');
  });

  test('kinds: ended early and discarded', () async {
    seedFinished(fs, 'early', 2, done: ['literacy']);
    seedSession(fs, 'gone',
        status: 'invalid', createdAt: DateTime(2026, 12, 3));
    final entries =
        await history.historyForChild(userId: testUid, childId: 'c1');
    expect(entries.map((e) => e.kind),
        [HistoryKind.discarded, HistoryKind.endedEarly]);
  });

  test('the latest completed screening and the comparable ones', () async {
    seedFinished(fs, 'a', 1);
    seedFinished(fs, 'b', 5, done: ['literacy']); // ended early
    seedSession(fs, 'open', createdAt: DateTime(2026, 12, 9));
    final entries =
        await history.historyForChild(userId: testUid, childId: 'c1');
    expect(latestCompleted(entries)!.session.sessionId, 'b');
    expect(comparable(entries).map((e) => e.session.sessionId), ['b', 'a']);
  });

  test('comparison lists each indicator before and after, neutrally', () async {
    seedFinished(fs, 'a', 1,
        overall: 'moderate', literacy: 'moderate', attention: 'high');
    seedFinished(fs, 'b', 5,
        overall: 'low', literacy: 'low', attention: 'high');
    final entries =
        await history.historyForChild(userId: testUid, childId: 'c1');
    final changes = compareEntries(entries[1], entries[0]);
    expect(changes.map((c) => c.measure), [
      ComparedMeasure.overall,
      ComparedMeasure.literacy,
      ComparedMeasure.numeracy,
      ComparedMeasure.attention,
    ]);
    expect(changes[0].from, IndicatorLevel.moderate);
    expect(changes[0].to, IndicatorLevel.low);
    expect(changes[0].changed, isTrue);
    expect(changes[3].changed, isFalse);
  });
}
