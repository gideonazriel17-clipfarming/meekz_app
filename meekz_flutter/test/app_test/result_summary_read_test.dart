import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/result_summary.dart';
import 'package:meekz/services/meekz_exception.dart';
import 'package:meekz/services/result_summary_service.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'fake_worker.dart';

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

  group('ResultSummary (old and new summaries)', () {
    test('an old summary with one explanation has no sections', () {
      final old = ResultSummary.fromFirestore(_summary('a', null));
      expect(old.domainExplanations, isNull);
      expect(old.explanationText, 'text a');
    });

    test('a new summary reads its three sections', () {
      final data = _summary('b', null)
        ..['generatedBy'] = 'ai'
        ..['domainExplanations'] = {'literacy': 'L.', 'numeracy': 'N.', 'attention': 'A.'};
      final summary = ResultSummary.fromFirestore(data);
      expect(summary.domainExplanations!.literacy, 'L.');
      expect(summary.domainExplanations!.numeracy, 'N.');
      expect(summary.domainExplanations!.attention, 'A.');
    });

    test('incomplete stored sections are treated as an old summary', () {
      final data = _summary('c', null)
        ..['domainExplanations'] = {'literacy': 'L.', 'numeracy': 5};
      expect(ResultSummary.fromFirestore(data).domainExplanations, isNull);
    });
  });

  group('getAiSummary (what the report shows)', () {
    Map<String, dynamic> ai(String id, {String? classificationId, int day = 2}) =>
        _summary(id, Timestamp.fromDate(DateTime.utc(2026, 12, day)))
          ..['generatedBy'] = 'ai'
          ..['userId'] = testUid
          ..addAll(classificationId == null ? {} : {'classificationId': classificationId});

    Future<ResultSummary?> shown(FakeFirestore fs) => ResultSummaryService(firestore: fs)
        .getAiSummary(userId: testUid, sessionId: 's1', classificationId: 'cls1');

    test('old template summaries are ignored, so a new AI request is made', () async {
      final fs = FakeFirestore()
        ..seed('resultSummaries', 't', _summary('t', null)..['userId'] = testUid);
      expect(await shown(fs), isNull);
    });

    test('an old AI summary (no classificationId) is still shown', () async {
      final fs = FakeFirestore()..seed('resultSummaries', 'old_ai', ai('old_ai'));
      expect((await shown(fs))!.summaryId, 'old_ai');
    });

    test('an AI summary for an earlier classification is not shown', () async {
      final fs = FakeFirestore()
        ..seed('resultSummaries', 'ai_other', ai('ai_other', classificationId: 'other'));
      expect(await shown(fs), isNull);
    });

    test('the newest matching AI summary wins', () async {
      final fs = FakeFirestore()
        ..seed('resultSummaries', 'old_ai', ai('old_ai', day: 1))
        ..seed('resultSummaries', 'ai_cls1', ai('ai_cls1', classificationId: 'cls1', day: 3));
      expect((await shown(fs))!.summaryId, 'ai_cls1');
    });
  });

  group('generateAiSummary', () {
    late FakeFirestore fs;
    late FakeWorker worker;
    late ResultSummaryService service;

    setUp(() {
      fs = FakeFirestore();
      seedClassification(fs, 'cls1', 's1');
      worker = FakeWorker();
      service = ResultSummaryService(firestore: fs, aiExplanationClient: worker.client());
    });

    Future<ResultSummary> generate() => service.generateAiSummary(
        userId: testUid, sessionId: 's1', classificationId: 'cls1');

    test('saves the AI sections under one fixed ID', () async {
      final summary = await generate();
      expect(summary.summaryId, 'ai_cls1');
      expect(summary.domainExplanations!.literacy, workerSections['en']!['literacy']);
      final saved = fs.read('resultSummaries', 'ai_cls1')!;
      expect(saved['generatedBy'], 'ai');
      expect(saved['classificationId'], 'cls1');
      expect(worker.lastBody, {'classificationId': 'cls1', 'sessionId': 's1', 'language': 'en'});
    });

    test('a second request never calls the Worker again or duplicates', () async {
      await generate();
      await generate();
      expect(worker.calls, 1);
      expect(fs.count('resultSummaries'), 1);
    });

    test('a Worker failure saves nothing and is reported to the caller', () async {
      worker.fail = true;
      await expectLater(generate(), throwsA(isA<MeekzException>()));
      expect(fs.count('resultSummaries'), 0);
    });

    test('a section failing the app\'s own safety check saves nothing', () async {
      worker.sectionsOverride = {
        'literacy': 'The literacy-related indicator is low and nothing was diagnosed.',
        'numeracy': 'The numeracy-related indicator is low.',
        'attention': 'The attention-related task behaviour indicator is low.',
      };
      await expectLater(generate(), throwsA(isA<MeekzException>()));
      expect(fs.count('resultSummaries'), 0);
    });

    test('someone else\'s classification is refused before the Worker is asked', () async {
      seedClassification(fs, 'cls2', 's1', uid: 'someone-else');
      await expectLater(
        service.generateAiSummary(userId: testUid, sessionId: 's1', classificationId: 'cls2'),
        throwsA(isA<MeekzException>()),
      );
      expect(worker.calls, 0);
    });
  });
}
