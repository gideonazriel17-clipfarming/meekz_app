import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/screens/auth/account_screen.dart';
import 'package:meekz/screens/auth/auth_screen.dart';
import 'package:meekz/screens/auth/privacy_screen.dart';
import 'package:meekz/services/app_router.dart';
import 'package:meekz/widgets/start_screening.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';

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
    await tester.tap(find.byTooltip(AccountText.title));
    await settle(tester);
    expect(app.path, MeekzRoutes.account);
    expect(find.text('$testUid@example.test'), findsOneWidget);
  });

  testWidgets('name and role can be changed', (tester) async {
    await pumpMeekz(tester, fs, location: MeekzRoutes.account);
    await tester.enterText(
        find.widgetWithText(TextFormField, AccountText.name), 'Aina Lim');
    await tapText(tester, 'Teacher');
    await tapText(tester, AccountText.save);
    expect(fs.read('users', testUid)!['name'], 'Aina Lim');
    expect(fs.read('users', testUid)!['role'], 'teacher');
    expect(find.text(AccountText.saved), findsOneWidget);
  });

  testWidgets('a password reset email can be sent', (tester) async {
    final app = await pumpMeekz(tester, fs, location: MeekzRoutes.account);
    await tapText(tester, AccountText.sendReset);
    expect(app.auth.resetEmails, ['$testUid@example.test']);
    expect(find.text(AccountText.resetSent('$testUid@example.test')),
        findsOneWidget);
  });

  group('consent', () {
    testWidgets('withdrawing keeps results but blocks new screenings',
        (tester) async {
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.account);
      await tapText(tester, AccountText.withdraw);
      expect(find.text(AccountText.withdrawMessage), findsOneWidget);
      await tapText(tester, AccountText.withdrawOnly);
      expect(fs.read('users', testUid)!['consentAccepted'], isFalse);
      expect(ownedBy(fs, testUid), greaterThan(0));
      expect(find.text(AccountText.consentWithdrawn), findsOneWidget);

      app.router.go(MeekzRoutes.dashboard);
      await settle(tester);
      expect(find.text(ConsentGateText.notice), findsOneWidget);
      final sessionsBefore = fs.table('screeningSessions').length;
      await tapText(tester, 'Start Screening');
      expect(find.text(ConsentGateText.title), findsOneWidget);
      expect(find.text(StartScreeningText.title), findsNothing);
      expect(fs.table('screeningSessions').length, sessionsBefore);
    });

    testWidgets('an unfinished screening cannot be played after withdrawal',
        (tester) async {
      seedAdult(fs, consent: false);
      seedSession(fs, 'open1', status: 'in_progress');
      await pumpMeekz(tester, fs,
          location: '/children/c1/sessions/open1/game/literacy');
      expect(find.text(ConsentGateText.blocked), findsOneWidget);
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
      await tapText(tester, AccountText.withdraw);
      await tapText(tester, AccountText.withdrawAndDelete);
      expect(find.text(AccountText.deleteAllMessage), findsOneWidget);
      await tapText(tester, AccountText.deleteAllConfirm);
      expect(fs.read('users', testUid)!['consentAccepted'], isFalse);
      expect(ownedBy(fs, testUid), 0);
      expect(ownedBy(fs, otherUid), greaterThan(0));
    });

    testWidgets('consent can be given again after reading the statement',
        (tester) async {
      seedAdult(fs, consent: false);
      await pumpMeekz(tester, fs, location: MeekzRoutes.account);
      expect(find.text(AccountText.consentWithdrawn), findsOneWidget);
      await tapText(tester, AccountText.giveConsent);
      // Confirming before ticking the statement does nothing.
      await tapText(tester, AccountText.giveConsentConfirm);
      expect(fs.read('users', testUid)!['consentAccepted'], isFalse,
          reason: 'never recorded without ticking the statement');
      await tapText(tester, AccountText.agreeBox);
      await tapText(tester, AccountText.giveConsentConfirm);
      expect(fs.read('users', testUid)!['consentAccepted'], isTrue);
    });
  });

  group('delete account', () {
    Future<void> openDelete(WidgetTester tester) async {
      await tapText(tester, AccountText.deleteAccount);
      expect(find.text(AccountText.deleteAccountMessage), findsOneWidget);
    }

    testWidgets('a wrong password deletes nothing and says so', (tester) async {
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.account);
      await openDelete(tester);
      await tester.enterText(
          find.widgetWithText(TextField, AccountText.password), 'wrong');
      await tapText(tester, AccountText.deleteAccountConfirm);
      expect(find.text(AccountText.wrongPassword), findsOneWidget);
      expect(fs.read('users', testUid), isNotNull);
      expect(ownedBy(fs, testUid), greaterThan(0));
      expect(app.auth.signInDeleted, isFalse);
    });

    testWidgets('the right password deletes everything and signs out',
        (tester) async {
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.account);
      await openDelete(tester);
      await tester.enterText(
          find.widgetWithText(TextField, AccountText.password),
          FakeAuthService.testPassword);
      await tapText(tester, AccountText.deleteAccountConfirm);
      expect(ownedBy(fs, testUid), 0);
      expect(fs.read('users', testUid), isNull);
      expect(app.auth.signInDeleted, isTrue);
      expect(ownedBy(fs, otherUid), greaterThan(0));
      // Signed out: the app is back at its start (welcome or sign-in).
      expect(app.path, isIn([MeekzRoutes.onboarding, MeekzRoutes.auth]));
      expect(find.text(AccountText.accountDeleted), findsOneWidget);
    });
  });

  testWidgets('sign out is on the Account screen', (tester) async {
    final app = await pumpMeekz(tester, fs, location: MeekzRoutes.account);
    await tapText(tester, AccountText.signOut);
    expect(app.auth.signOuts, 1);
    // Signed out: the app is back at its start (welcome or sign-in).
    expect(app.path, isIn([MeekzRoutes.onboarding, MeekzRoutes.auth]));
  });

  group('privacy and about', () {
    testWidgets('opens from the Account screen', (tester) async {
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.account);
      await tapText(tester, AccountText.privacy);
      expect(app.path, MeekzRoutes.privacy);
      expect(find.text(PrivacyText.title), findsOneWidget);
    });

    testWidgets('can be read before signing in, from the sign-in screen',
        (tester) async {
      final app =
          await pumpMeekz(tester, fs, uid: null, location: MeekzRoutes.auth);
      await tapText(tester, PrivacyText.link);
      expect(app.path, MeekzRoutes.privacy);
      for (final heading in PrivacyText.sections.keys) {
        await tester.scrollUntilVisible(find.text(heading), 200,
            scrollable: find.byType(Scrollable).first);
        expect(find.text(heading), findsOneWidget, reason: heading);
      }
    });
  });

  test('privacy text: who can see the data (approved wording, 22 Dec 2026)', () {
    final stored = PrivacyText.sections['Where it is stored']!;
    expect(stored, contains('In the app, only you can see or change it.'));
    expect(stored,
        contains('The project developer can access the database to maintain it.'));
    expect(stored, isNot(contains('while signed in')));
  });

  test('privacy text: the written explanation (approved wording, 22 Dec 2026)', () {
    expect(
        PrivacyText.sections['The written explanation'],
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
      await tapText(tester, ForgotPasswordText.link);
      await tapText(tester, ForgotPasswordText.send);
      expect(app.auth.resetEmails, ['adult@example.test']);
      expect(find.text(ForgotPasswordText.sent('adult@example.test')),
          findsOneWidget);
    });

    testWidgets('asks for a valid email first', (tester) async {
      final app =
          await pumpMeekz(tester, fs, uid: null, location: MeekzRoutes.auth);
      await tapText(tester, ForgotPasswordText.link);
      await tapText(tester, ForgotPasswordText.send);
      expect(find.text(ForgotPasswordText.emailNeeded), findsOneWidget);
      expect(app.auth.resetEmails, isEmpty);
    });
  });
}
