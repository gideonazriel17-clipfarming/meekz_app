import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/services/meekz_exception.dart';
import 'package:meekz/services/screening_session_service.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';

void main() {
  late FakeFirestore fs;
  late ScreeningSessionService service;

  setUp(() {
    fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c1');
    service = ScreeningSessionService(firestore: fs);
  });

  test('sessions for a child, newest first, only the owner\'s', () async {
    seedSession(fs, 'old', createdAt: DateTime.utc(2026, 11, 1));
    seedSession(fs, 'new', createdAt: DateTime.utc(2026, 12, 1));
    seedSession(fs, 'otherChild', childId: 'c2');
    seedSession(fs, 'otherUser', uid: otherUid);
    final list =
        await service.getSessionsForChild(userId: testUid, childId: 'c1');
    expect(list.map((s) => s.sessionId), ['new', 'old']);
  });

  test('the open session is found; finished and discarded ones are not',
      () async {
    seedSession(fs, 'done',
        status: 'completed', createdAt: DateTime.utc(2026, 12, 3));
    seedSession(fs, 'gone',
        status: 'invalid', createdAt: DateTime.utc(2026, 12, 2));
    expect(await service.getOpenSessionForChild(userId: testUid, childId: 'c1'),
        isNull);
    seedSession(fs, 'open', createdAt: DateTime.utc(2026, 12, 1));
    final open =
        await service.getOpenSessionForChild(userId: testUid, childId: 'c1');
    expect(open!.sessionId, 'open');
  });

  test('a new session uses the language it is given', () async {
    final session = await service.startSession(
      userId: testUid,
      childId: 'c1',
      language: LanguageCode.zh,
      consentConfirmed: true,
    );
    expect(session.language, LanguageCode.zh);
    expect(session.status, ScreeningSessionStatus.notStarted);
  });

  test('no session without the adult\'s confirmation or account consent',
      () async {
    await expectLater(
      service.startSession(
          userId: testUid,
          childId: 'c1',
          language: LanguageCode.ms,
          consentConfirmed: false),
      throwsA(isA<MeekzException>()),
    );
    seedAdult(fs, consent: false);
    await expectLater(
      service.startSession(
          userId: testUid,
          childId: 'c1',
          language: LanguageCode.ms,
          consentConfirmed: true),
      throwsA(isA<MeekzException>()),
    );
    expect(fs.count('screeningSessions'), 0);
  });
}
