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
      expect(
        () => progress.checkCanPlay(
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
      expect(
        () => progress.checkCanPlay(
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
        expect(
          () => progress.checkCanPlay(
              userId: testUid, sessionId: id, domain: ScreeningDomain.literacy),
          throwsA(isA<MeekzException>()),
          reason: id,
        );
      }
    });
  });
}
