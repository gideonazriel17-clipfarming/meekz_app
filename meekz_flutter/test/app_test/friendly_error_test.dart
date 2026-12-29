import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/services/friendly_error.dart';
import 'package:meekz/services/meekz_exception.dart';
import 'package:meekz/services/user_service.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';
import 'package:meekz/services/app_strings.dart';

void main() {
  group('friendlyErrorMessage (AGENTS.md: never a raw error)', () {
    test('a Meekz message is shown as written, without the class name', () {
      expect(friendlyErrorMessage(const MeekzException('Child not found.')),
          'Child not found.');
    });

    test('no connection, in Firestore, sign-in or a timeout', () {
      for (final e in <Object>[
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
        FirebaseAuthException(code: 'network-request-failed'),
        TimeoutException('slow'),
      ]) {
        expect(friendlyErrorMessage(e), en(AppText.errorOffline), reason: '$e');
      }
    });

    test('no access and not found', () {
      expect(
          friendlyErrorMessage(FirebaseException(
              plugin: 'cloud_firestore', code: 'permission-denied')),
          en(AppText.errorNoAccess));
      expect(
          friendlyErrorMessage(
              FirebaseException(plugin: 'cloud_firestore', code: 'not-found')),
          en(AppText.errorNotFound));
    });

    test('anything else gets a calm general message, never the raw text', () {
      final message = friendlyErrorMessage(Exception('Bad state: boom 0x1f'));
      expect(message, en(AppText.errorGeneral));
      expect(message, isNot(contains('Exception')));
      expect(message, isNot(contains('boom')));
    });
  });

  group('adult profile (B5: consent is never recorded automatically)', () {
    test('a missing profile is reported, and nothing is created', () async {
      final fs = FakeFirestore();
      await expectLater(
        UserService(firestore: fs).getUserProfile(testUid),
        throwsA(isA<MissingUserProfileException>()),
      );
      expect(fs.count('users'), 0);
    });

    test('an existing profile is returned as stored', () async {
      final fs = FakeFirestore();
      seedAdult(fs, consent: false);
      final profile = await UserService(firestore: fs).getUserProfile(testUid);
      expect(profile.consentAccepted, isFalse);
    });
  });
}
