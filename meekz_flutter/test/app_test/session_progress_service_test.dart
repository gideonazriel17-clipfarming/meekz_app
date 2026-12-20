import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/services/meekz_exception.dart';
import 'package:meekz/services/session_progress_service.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';

void main() {
  late FakeFirestore fs;
  late SessionProgressService progress;

  setUp(() {
    fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c1');
    seedSession(fs, 's1');
    progress = SessionProgressService(firestore: fs);
  });

  Future<void> finish(ScreeningDomain domain) async {
    await progress.checkCanPlay(
        userId: testUid, sessionId: 's1', domain: domain);
    await saveResult(fs, 's1', domain);
    await progress.recordDomainFinished(
        userId: testUid, sessionId: 's1', domain: domain);
  }

  group('one classification per session (B1)', () {
    test('no classification until all three domains are finished', () async {
      await finish(ScreeningDomain.literacy);
      await finish(ScreeningDomain.numeracy);
      expect(fs.count('riskClassifications'), 0);
      expect(fs.read('screeningSessions', 's1')!['domainsCompleted'],
          unorderedEquals(['literacy', 'numeracy']));
    });

    test('exactly one classification when the third domain is finished',
        () async {
      await finish(ScreeningDomain.literacy);
      await finish(ScreeningDomain.numeracy);
      await finish(ScreeningDomain.attention);
      expect(fs.count('riskClassifications'), 1);
    });

    test('asking for the classification again never makes a second one',
        () async {
      for (final d in ScreeningDomain.values) {
        await finish(d);
      }
      final a =
          await progress.ensureClassification(userId: testUid, sessionId: 's1');
      final b =
          await progress.ensureClassification(userId: testUid, sessionId: 's1');
      expect(a.classificationId, b.classificationId);
      expect(fs.count('riskClassifications'), 1);
    });
  });

  group('a domain is never played twice (B2)', () {
    test('a finished domain cannot be started again', () async {
      await finish(ScreeningDomain.literacy);
      await expectLater(
        progress.checkCanPlay(
            userId: testUid, sessionId: 's1', domain: ScreeningDomain.literacy),
        throwsA(isA<MeekzException>()),
      );
    });

    test('a result saved just before the app closed still counts as done',
        () async {
      // The result was saved, but the app closed before the session was
      // updated: the saved result is the source of truth.
      await saveResult(fs, 's1', ScreeningDomain.numeracy);
      expect(fs.read('screeningSessions', 's1')!['domainsCompleted'], isEmpty);
      await expectLater(
        progress.checkCanPlay(
            userId: testUid, sessionId: 's1', domain: ScreeningDomain.numeracy),
        throwsA(isA<MeekzException>()),
      );
      final session =
          await progress.loadSession(userId: testUid, sessionId: 's1');
      expect(session.domainsCompleted, [ScreeningDomain.numeracy]);
    });

    test('nothing can be played in a finished or discarded session', () async {
      seedSession(fs, 'done', status: 'completed');
      seedSession(fs, 'gone', status: 'invalid');
      for (final id in ['done', 'gone']) {
        await expectLater(
          progress.checkCanPlay(
              userId: testUid, sessionId: id, domain: ScreeningDomain.literacy),
          throwsA(isA<MeekzException>()),
          reason: id,
        );
      }
    });
  });

  group('sessions saved before 21 Dec 2026 (one classification per activity)',
      () {
    test(
        'finishing the last activity replaces the out-of-date '
        'classification', () async {
      await saveResult(fs, 's1', ScreeningDomain.literacy);
      // Old app: a classification after the first activity only.
      final old =
          await progress.ensureClassification(userId: testUid, sessionId: 's1');
      await finish(ScreeningDomain.numeracy);
      await finish(ScreeningDomain.attention);
      final current =
          await progress.ensureClassification(userId: testUid, sessionId: 's1');
      expect(current.classificationId, isNot(old.classificationId));
      expect(fs.count('riskClassifications'), 2);
    });
  });

  group('ending early (Phase 3)', () {
    test(
        'closes the session and makes its one classification, with the '
        'activities not done shown as inconclusive', () async {
      await finish(ScreeningDomain.literacy);
      final c = await progress.endEarly(userId: testUid, sessionId: 's1');
      expect(fs.read('screeningSessions', 's1')!['status'], 'completed');
      expect(fs.read('screeningSessions', 's1')!['domainsCompleted'],
          ['literacy']);
      expect(c.numeracyIndicator, IndicatorLevel.inconclusive);
      expect(c.attentionIndicator, IndicatorLevel.inconclusive);
      expect(fs.count('riskClassifications'), 1);
      // Closed: nothing more can be played in it.
      await expectLater(
        progress.checkCanPlay(
            userId: testUid, sessionId: 's1', domain: ScreeningDomain.numeracy),
        throwsA(isA<MeekzException>()),
      );
    });

    test('needs at least one finished activity', () async {
      await expectLater(
        progress.endEarly(userId: testUid, sessionId: 's1'),
        throwsA(isA<MeekzException>()),
      );
      expect(fs.read('screeningSessions', 's1')!['status'], 'in_progress');
    });
  });

  group('discarding (Phase 3)', () {
    test('closes an open session as invalid and makes no classification',
        () async {
      await finish(ScreeningDomain.literacy);
      await progress.discard(userId: testUid, sessionId: 's1');
      expect(fs.read('screeningSessions', 's1')!['status'], 'invalid');
      expect(fs.count('riskClassifications'), 0);
    });

    test('a finished screening cannot be discarded', () async {
      seedSession(fs, 'done', status: 'completed');
      await expectLater(
        progress.discard(userId: testUid, sessionId: 'done'),
        throwsA(isA<MeekzException>()),
      );
      expect(fs.read('screeningSessions', 'done')!['status'], 'completed');
    });
  });
}
