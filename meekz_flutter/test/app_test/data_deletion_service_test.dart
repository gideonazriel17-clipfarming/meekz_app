import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/services/child_profile_service.dart';
import 'package:meekz/services/data_deletion_service.dart';
import 'package:meekz/services/meekz_exception.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';

const _related = [
  'screeningSessions',
  'gameResults',
  'riskClassifications',
  'resultSummaries',
];

/// A child with one finished screening: session, 3 results, a
/// classification and a summary.
Future<void> seedChildWithData(FakeFirestore fs, String childId,
    {String uid = testUid, bool deleted = false, DateTime? deletedAt}) async {
  seedChild(fs, childId, uid: uid, deleted: deleted, deletedAt: deletedAt);
  final sessionId = 's_$childId';
  seedSession(fs, sessionId, childId: childId, uid: uid, status: 'completed');
  for (final d in ScreeningDomain.values) {
    await saveResult(fs, sessionId, d, childId: childId, uid: uid);
  }
  seedClassification(fs, 'k_$childId', sessionId, childId: childId, uid: uid);
  fs.seed('resultSummaries', 'r_$childId', {
    'summaryId': 'r_$childId',
    'sessionId': sessionId,
    'childId': childId,
    'userId': uid,
    'explanationText': 'e',
    'recommendationText': 'r',
    'generatedBy': 'template',
    'disclaimer': 'd',
    'createdAt': null,
  });
}

int countFor(FakeFirestore fs, String collection, String childId) =>
    fs.table(collection).values.where((d) => d['childId'] == childId).length;

void main() {
  late FakeFirestore fs;
  late DateTime now;
  late DataDeletionService deletion;

  setUp(() async {
    fs = FakeFirestore();
    now = DateTime(2026, 12, 21, 12);
    deletion = DataDeletionService(firestore: fs, clock: () => now);
    seedAdult(fs);
    await seedChildWithData(fs, 'c1');
    await seedChildWithData(fs, 'c2');
    await seedChildWithData(fs, 'x1', uid: otherUid);
  });

  test('deletes the child and everything recorded for them, nothing else',
      () async {
    await deletion.deleteChildPermanently(userId: testUid, childId: 'c1');
    expect(fs.read('children', 'c1'), isNull);
    for (final c in _related) {
      expect(countFor(fs, c, 'c1'), 0, reason: c);
      expect(countFor(fs, c, 'c2'), greaterThan(0), reason: c);
      expect(countFor(fs, c, 'x1'), greaterThan(0), reason: c);
    }
    expect(fs.read('children', 'c2'), isNotNull);
    expect(fs.read('children', 'x1'), isNotNull);
  });

  test('another adult\'s child cannot be deleted', () async {
    await expectLater(
      deletion.deleteChildPermanently(userId: testUid, childId: 'x1'),
      throwsA(isA<MeekzException>()),
    );
    expect(fs.read('children', 'x1'), isNotNull);
    expect(countFor(fs, 'gameResults', 'x1'), 3);
  });

  test(
      'if it stops half-way, the child is kept, marked, hidden from the '
      'home screen, and a second run finishes the job', () async {
    fs.failAfterWrites = 2; // the mark and one batch, then the app "closes"
    await expectLater(
      deletion.deleteChildPermanently(userId: testUid, childId: 'c1'),
      throwsA(isA<FirebaseException>()),
    );
    final child = fs.read('children', 'c1')!;
    expect(child['deletionPending'], isTrue);
    expect(child['isDeleted'], isTrue);
    final active = await ChildProfileService(firestore: fs)
        .getActiveChildProfiles(testUid);
    expect(active.map((c) => c.childId), ['c2']);

    fs.failAfterWrites = null;
    await deletion.deleteChildPermanently(userId: testUid, childId: 'c1');
    expect(fs.read('children', 'c1'), isNull);
    for (final c in _related) {
      expect(countFor(fs, c, 'c1'), 0, reason: c);
    }
  });

  test('a child marked for deletion cannot be restored', () async {
    fs.failAfterWrites = 1;
    await expectLater(
      deletion.deleteChildPermanently(userId: testUid, childId: 'c1'),
      throwsA(isA<FirebaseException>()),
    );
    fs.failAfterWrites = null;
    await expectLater(
      ChildProfileService(firestore: fs)
          .restoreChildProfile(userId: testUid, childId: 'c1'),
      throwsA(isA<MeekzException>()),
    );
  });

  test('large amounts of data are deleted in batches below the limit',
      () async {
    for (var i = 0; i < 1000; i++) {
      fs.seed('gameResults', 'big$i', {
        'resultId': 'big$i',
        'userId': testUid,
        'childId': 'c1',
        'sessionId': 's_c1',
        'domain': 'literacy',
      });
    }
    // The stand-in refuses any batch over 500, as Firestore does.
    await deletion.deleteChildPermanently(userId: testUid, childId: 'c1');
    expect(countFor(fs, 'gameResults', 'c1'), 0);
  });

  group('Recycle Bin tidy-up (when the bin opens)', () {
    test('deletes profiles in the bin for 30 days or more, keeps the rest',
        () async {
      fs = FakeFirestore();
      deletion = DataDeletionService(firestore: fs, clock: () => now);
      await seedChildWithData(fs, 'old',
          deleted: true, deletedAt: now.subtract(const Duration(days: 30)));
      await seedChildWithData(fs, 'recent',
          deleted: true, deletedAt: now.subtract(const Duration(days: 29)));
      await seedChildWithData(fs, 'active');
      final removed = await deletion.tidyRecycleBin(userId: testUid);
      expect(removed, 1);
      expect(fs.read('children', 'old'), isNull);
      expect(countFor(fs, 'gameResults', 'old'), 0);
      expect(fs.read('children', 'recent'), isNotNull);
      expect(fs.read('children', 'active'), isNotNull);
    });

    test('finishes a deletion that was cut off', () async {
      fs.failAfterWrites = 1;
      await expectLater(
        deletion.deleteChildPermanently(userId: testUid, childId: 'c1'),
        throwsA(isA<FirebaseException>()),
      );
      fs.failAfterWrites = null;
      expect(await deletion.tidyRecycleBin(userId: testUid), 1);
      expect(fs.read('children', 'c1'), isNull);
    });
  });

  test('deleting all of an adult\'s data leaves other adults untouched',
      () async {
    await seedChildWithData(fs, 'binned', deleted: true, deletedAt: now);
    // A stray result whose child profile is already gone.
    seedSession(fs, 'stray', childId: 'gone');
    await deletion.deleteAllData(userId: testUid);
    for (final c in ['children', ..._related]) {
      expect(fs.table(c).values.where((d) => d['userId'] == testUid), isEmpty,
          reason: c);
      expect(
          fs.table(c).values.where((d) => d['userId'] == otherUid), isNotEmpty,
          reason: c);
    }
    expect(fs.read('users', testUid), isNotNull,
        reason: 'the profile is removed separately, with the account');
  });
}
