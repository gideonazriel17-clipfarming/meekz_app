import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/services/account_service.dart';
import 'package:meekz/services/data_deletion_service.dart';
import 'package:meekz/services/user_service.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';

const _collections = [
  'children',
  'screeningSessions',
  'gameResults',
  'riskClassifications',
  'resultSummaries',
];

int ownedBy(FakeFirestore fs, String uid) => _collections.fold(0,
    (n, c) => n + fs.table(c).values.where((d) => d['userId'] == uid).length);

void main() {
  late FakeFirestore fs;
  late FakeAuthService auth;
  late AccountService account;

  setUp(() async {
    fs = FakeFirestore();
    auth = FakeAuthService(FakeUser(testUid, email: '$testUid@example.test'));
    account = AccountService(
      auth: auth,
      users: UserService(firestore: fs),
      deletion: DataDeletionService(firestore: fs),
    );
    for (final uid in [testUid, otherUid]) {
      seedAdult(fs, uid: uid);
      seedChild(fs, 'c_$uid', uid: uid);
      seedChild(fs, 'b_$uid',
          uid: uid, deleted: true, deletedAt: DateTime(2026, 12, 1));
      seedSession(fs, 's_$uid',
          childId: 'c_$uid', uid: uid, status: 'completed');
      for (final d in ScreeningDomain.values) {
        await saveResult(fs, 's_$uid', d, childId: 'c_$uid', uid: uid);
      }
      seedClassification(fs, 'k_$uid', 's_$uid', childId: 'c_$uid', uid: uid);
    }
  });

  group('consent', () {
    test('withdrawing keeps the data and records when', () async {
      await account.withdrawConsent(userId: testUid, deleteAllData: false);
      final profile = fs.read('users', testUid)!;
      expect(profile['consentAccepted'], isFalse);
      expect(profile['consentUpdatedAt'], isNotNull);
      expect(ownedBy(fs, testUid), greaterThan(0));
    });

    test(
        'withdrawing and deleting removes all the adult\'s data, '
        'and no one else\'s', () async {
      final others = ownedBy(fs, otherUid);
      await account.withdrawConsent(userId: testUid, deleteAllData: true);
      expect(fs.read('users', testUid)!['consentAccepted'], isFalse);
      expect(ownedBy(fs, testUid), 0);
      expect(ownedBy(fs, otherUid), others);
    });

    test('consent can be given again', () async {
      await account.withdrawConsent(userId: testUid, deleteAllData: false);
      await account.giveConsent(userId: testUid);
      expect(fs.read('users', testUid)!['consentAccepted'], isTrue);
    });
  });

  group('delete account', () {
    test('a wrong password deletes nothing', () async {
      final before = ownedBy(fs, testUid);
      await expectLater(
        account.deleteAccount(userId: testUid, password: 'wrong'),
        throwsA(isA<FirebaseAuthException>()),
      );
      expect(ownedBy(fs, testUid), before);
      expect(fs.read('users', testUid), isNotNull);
      expect(auth.signInDeleted, isFalse);
    });

    test('deletes the data, then the profile, then the sign-in', () async {
      final others = ownedBy(fs, otherUid);
      // Once signed out, Firestore refuses the app's deletes.
      auth.onSignInDeleted = () => fs.failAfterWrites = 0;
      await account.deleteAccount(
          userId: testUid, password: FakeAuthService.testPassword);
      expect(auth.reauthPasswords, [FakeAuthService.testPassword]);
      expect(ownedBy(fs, testUid), 0);
      expect(fs.read('users', testUid), isNull);
      expect(auth.signInDeleted, isTrue);
      expect(ownedBy(fs, otherUid), others);
      expect(fs.read('users', otherUid), isNotNull);
    });

    test('if it stops half-way, trying again finishes it', () async {
      fs.failAfterWrites = 2;
      await expectLater(
        account.deleteAccount(
            userId: testUid, password: FakeAuthService.testPassword),
        throwsA(isA<Exception>()),
      );
      expect(auth.signInDeleted, isFalse,
          reason: 'the sign-in goes last, so the adult can try again');
      fs.failAfterWrites = null;
      await account.deleteAccount(
          userId: testUid, password: FakeAuthService.testPassword);
      expect(ownedBy(fs, testUid), 0);
      expect(fs.read('users', testUid), isNull);
      expect(auth.signInDeleted, isTrue);
    });

    test('if only the sign-in could not be deleted, trying again works',
        () async {
      auth.deleteError = FirebaseAuthException(code: 'network-request-failed');
      await expectLater(
        account.deleteAccount(
            userId: testUid, password: FakeAuthService.testPassword),
        throwsA(isA<FirebaseAuthException>()),
      );
      auth.deleteError = null;
      await account.deleteAccount(
          userId: testUid, password: FakeAuthService.testPassword);
      expect(auth.signInDeleted, isTrue);
    });
  });
}
