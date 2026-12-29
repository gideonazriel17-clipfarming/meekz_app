import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/screens/auth/privacy_screen.dart';
import 'package:meekz/services/app_router.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';
import 'package:meekz/services/app_strings.dart';
import 'package:meekz/services/language_preference.dart';

int ownedBy(FakeFirestore fs, String uid) => [
      'children',
      'screeningSessions',
      'gameResults',
      'riskClassifications',
    ].fold(
        0,
        (n, c) =>
            n + fs.table(c).values.where((d) => d['userId'] == uid).length);

void main() {
  setUpAll(useLocalFontsForGoogleFonts);

  late FakeFirestore fs;

  setUp(() async {
    fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c1', name: 'Adam');
    seedSession(fs, 's1', status: 'completed');
    for (final d in ScreeningDomain.values) {
      await saveResult(fs, 's1', d);
    }
    seedClassification(fs, 'k1', 's1');
    seedAdult(fs, uid: otherUid);
    seedChild(fs, 'x1', uid: otherUid);
  });

  /// Scrolls to [text] if the list has not built it yet, then taps it.
  Future<void> tapText(WidgetTester tester, String text) async {
    if (find.text(text).evaluate().isEmpty) {
      await tester.scrollUntilVisible(find.text(text), 200,
          scrollable: find.byType(Scrollable).first);
    }
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await settle(tester);
    await tester.tap(target);
    await settle(tester, 20);
  }

  testWidgets('the home screen has an Account button', (tester) async {
    final app = await pumpMeekz(tester, fs, location: MeekzRoutes.dashboard);
    await tester.tap(find.byTooltip(en(AppText.accountTitle)));
    await settle(tester);
    expect(app.path, MeekzRoutes.account);
    expect(find.text('$testUid@example.test'), findsOneWidget);
  });

  testWidgets('name and role can be changed', (tester) async {
    await pumpMeekz(tester, fs, location: MeekzRoutes.account);
    await tester.enterText(
        find.widgetWithText(TextFormField, en(AppText.yourName)), 'Aina Lim');
    await tapText(tester, 'Teacher');
    await tapText(tester, en(AppText.save));
    expect(fs.read('users', testUid)!['name'], 'Aina Lim');
    expect(fs.read('users', testUid)!['role'], 'teacher');
    expect(find.text(en(AppText.accountSaved)), findsOneWidget);
  });

  testWidgets('a password reset email can be sent', (tester) async {
    final app = await pumpMeekz(tester, fs, location: MeekzRoutes.account);
    await tapText(tester, en(AppText.accountSendReset));
    expect(app.auth.resetEmails, ['$testUid@example.test']);
    expect(find.text(en(AppText.accountResetSent, {'email': '$testUid@example.test'})),
        findsOneWidget);
  });

  group('consent', () {
    testWidgets('withdrawing keeps results but blocks new screenings',
        (tester) async {
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.account);
      await tapText(tester, en(AppText.accountWithdraw));
      expect(find.text(en(AppText.accountWithdrawMessage)), findsOneWidget);
      await tapText(tester, en(AppText.accountWithdrawOnly));
      expect(fs.read('users', testUid)!['consentAccepted'], isFalse);
      expect(ownedBy(fs, testUid), greaterThan(0));
      expect(find.text(en(AppText.accountConsentWithdrawn)), findsOneWidget);

      app.router.go(MeekzRoutes.dashboard);
      await settle(tester);
      expect(find.text(en(AppText.consentGateNotice)), findsOneWidget);
      final sessionsBefore = fs.table('screeningSessions').length;
      await tapText(tester, 'Start Screening');
      expect(find.text(en(AppText.consentGateTitle)), findsOneWidget);
      expect(find.text(en(AppText.startTitle)), findsNothing);
      expect(fs.table('screeningSessions').length, sessionsBefore);
    });

    testWidgets('an unfinished screening cannot be played after withdrawal',
        (tester) async {
      seedAdult(fs, consent: false);
      seedSession(fs, 'open1', status: 'in_progress');
      await pumpMeekz(tester, fs,
          location: '/children/c1/sessions/open1/game/literacy');
      expect(find.text(en(AppText.consentGateBlocked)), findsOneWidget);
      expect(
          fs
              .table('gameResults')
              .values
              .where((d) => d['sessionId'] == 'open1'),
          isEmpty);
    });

    testWidgets('withdrawing can also delete all data, after a second check',
        (tester) async {
      await pumpMeekz(tester, fs, location: MeekzRoutes.account);
      await tapText(tester, en(AppText.accountWithdraw));
      await tapText(tester, en(AppText.accountWithdrawAndDelete));
      expect(find.text(en(AppText.accountDeleteAllMessage)), findsOneWidget);
      await tapText(tester, en(AppText.accountDeleteAllConfirm));
      expect(fs.read('users', testUid)!['consentAccepted'], isFalse);
      expect(ownedBy(fs, testUid), 0);
      expect(ownedBy(fs, otherUid), greaterThan(0));
    });

    testWidgets('consent can be given again after reading the statement',
        (tester) async {
      seedAdult(fs, consent: false);
      await pumpMeekz(tester, fs, location: MeekzRoutes.account);
      expect(find.text(en(AppText.accountConsentWithdrawn)), findsOneWidget);
      await tapText(tester, en(AppText.accountGiveConsent));
      // Confirming before ticking the statement does nothing.
      await tapText(tester, en(AppText.accountGiveConsentConfirm));
      expect(fs.read('users', testUid)!['consentAccepted'], isFalse,
          reason: 'never recorded without ticking the statement');
      await tapText(tester, en(AppText.accountAgreeBox));
      await tapText(tester, en(AppText.accountGiveConsentConfirm));
      expect(fs.read('users', testUid)!['consentAccepted'], isTrue);
    });
  });

  group('delete account', () {
    Future<void> openDelete(WidgetTester tester) async {
      await tapText(tester, en(AppText.accountDeleteAccount));
      expect(find.text(en(AppText.accountDeleteAccountMessage)), findsOneWidget);
    }

    testWidgets('a wrong password deletes nothing and says so', (tester) async {
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.account);
      await openDelete(tester);
      await tester.enterText(
          find.widgetWithText(TextField, en(AppText.password)), 'wrong');
      await tapText(tester, en(AppText.accountDeleteAccountConfirm));
      expect(find.text(en(AppText.errorWrongPassword)), findsOneWidget);
      expect(fs.read('users', testUid), isNotNull);
      expect(ownedBy(fs, testUid), greaterThan(0));
      expect(app.auth.signInDeleted, isFalse);
    });

    testWidgets('the right password deletes everything and signs out',
        (tester) async {
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.account);
      await openDelete(tester);
      await tester.enterText(
          find.widgetWithText(TextField, en(AppText.password)),
          FakeAuthService.testPassword);
      await tapText(tester, en(AppText.accountDeleteAccountConfirm));
      expect(ownedBy(fs, testUid), 0);
      expect(fs.read('users', testUid), isNull);
      expect(app.auth.signInDeleted, isTrue);
      expect(ownedBy(fs, otherUid), greaterThan(0));
      // Signed out: the app is back at its start (welcome or sign-in).
      expect(app.path, isIn([MeekzRoutes.onboarding, MeekzRoutes.auth]));
      expect(find.text(en(AppText.accountAccountDeleted)), findsOneWidget);
    });
  });

  testWidgets(
      'App language: choosing 中文 switches the screens now and is saved '
      'on the phone', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpMeekz(tester, fs, location: MeekzRoutes.account);
    expect(find.text(en(AppText.accountTitle)), findsOneWidget);
    await tester.scrollUntilVisible(find.text('中文'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('中文'));
    await settle(tester);
    expect(find.text(appText(LanguageCode.zh, AppText.accountTitle)),
        findsOneWidget);
    expect(find.text(en(AppText.accountTitle)), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(LanguagePreference.storageKey), 'zh');
  });

  testWidgets('sign out is on the Account screen', (tester) async {
    final app = await pumpMeekz(tester, fs, location: MeekzRoutes.account);
    await tapText(tester, en(AppText.signOut));
    expect(app.auth.signOuts, 1);
    // Signed out: the app is back at its start (welcome or sign-in).
    expect(app.path, isIn([MeekzRoutes.onboarding, MeekzRoutes.auth]));
  });

  group('privacy and about', () {
    testWidgets('opens from the Account screen', (tester) async {
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.account);
      await tapText(tester, en(AppText.privacyTitle));
      expect(app.path, MeekzRoutes.privacy);
      expect(find.text(en(AppText.privacyTitle)), findsOneWidget);
    });

    testWidgets('can be read before signing in, from the sign-in screen',
        (tester) async {
      final app =
          await pumpMeekz(tester, fs, uid: null, location: MeekzRoutes.auth);
      await tapText(tester, en(AppText.privacyTitle));
      expect(app.path, MeekzRoutes.privacy);
      for (final heading in privacySections.map((s) => en(s.$1))) {
        await tester.scrollUntilVisible(find.text(heading), 200,
            scrollable: find.byType(Scrollable).first);
        expect(find.text(heading), findsOneWidget, reason: heading);
      }
    });
  });

  test('privacy text: who can see the data (approved wording, 22 Dec 2026)', () {
    final stored = en(AppText.privacyWhereBody);
    expect(stored, contains('In the app, only you can see or change it.'));
    expect(stored,
        contains('The project developer can access the database to maintain it.'));
    expect(stored, isNot(contains('while signed in')));
  });

  test('privacy text: the written explanation (approved wording, 22 Dec 2026)', () {
    expect(
        en(AppText.privacyExplanationBody),
        'To write a plain-language explanation for each area, Meekz sends '
        'only the indicator levels, the reliability level, counts from the '
        'activities (for example how many answers were correct, skipped or '
        'slow, and how many stars were tapped) and the report language, '
        'through Meekz\'s own server, to an AI service. The child\'s name, '
        'age and school and your details are never sent. The AI only '
        'explains the result; it does not decide it. If the AI is not '
        'available, the report shows "Explanation unavailable" and you can '
        'try again; the indicators and referral guidance prompts are always '
        'shown.');
  });

  group('forgot password (sign-in screen)', () {
    testWidgets('sends a reset link to the email typed', (tester) async {
      final app =
          await pumpMeekz(tester, fs, uid: null, location: MeekzRoutes.auth);
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Email address').first,
          'adult@example.test');
      await tapText(tester, en(AppText.forgotLink));
      await tapText(tester, en(AppText.forgotSend));
      expect(app.auth.resetEmails, ['adult@example.test']);
      expect(find.text(en(AppText.forgotSent, {'email': 'adult@example.test'})),
          findsOneWidget);
    });

    testWidgets('asks for a valid email first', (tester) async {
      final app =
          await pumpMeekz(tester, fs, uid: null, location: MeekzRoutes.auth);
      await tapText(tester, en(AppText.forgotLink));
      await tapText(tester, en(AppText.forgotSend));
      expect(find.text(en(AppText.errorInvalidEmail)), findsOneWidget);
      expect(app.auth.resetEmails, isEmpty);
    });
  });
}
