import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/services/app_router.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';
import 'package:meekz/services/app_strings.dart';

void main() {
  setUpAll(useLocalFontsForGoogleFonts);

  group('unknown address (B6)', () {
    testWidgets('shows a calm message and a way home, never the raw error',
        (tester) async {
      final fs = FakeFirestore();
      seedAdult(fs);
      final app = await pumpMeekz(tester, fs, location: '/no/such/page');
      expect(find.text(en(AppText.errorPageNotFound)), findsOneWidget);
      expect(find.textContaining('GoException'), findsNothing);
      expect(find.textContaining('Page not found:'), findsNothing);
      await tester.tap(find.text(en(AppText.errorBackHome)));
      await settle(tester);
      expect(app.path, MeekzRoutes.dashboard);
    });
  });

  group('missing adult profile (B5)', () {
    testWidgets('the dashboard sends the adult to the consent screen',
        (tester) async {
      final fs = FakeFirestore(); // signed in, but no profile saved
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.dashboard);
      expect(app.path, MeekzRoutes.consent);
      expect(find.text(en(AppText.consentStatement)), findsOneWidget);
      expect(fs.count('users'), 0, reason: 'nothing is recorded on its own');
    });

    testWidgets('consent is saved only after the adult ticks the statement',
        (tester) async {
      final fs = FakeFirestore();
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.consent);
      await tester.enterText(find.byType(TextFormField), 'Aina Tan');
      await tester.tap(find.text(en(AppText.consentSave)));
      await settle(tester);
      expect(fs.count('users'), 0);
      expect(find.text(en(AppText.consentMustTick)), findsOneWidget);

      await tester.tap(find.byType(Checkbox));
      await tester.tap(find.text(en(AppText.consentSave)));
      await settle(tester);
      final saved = fs.read('users', testUid)!;
      expect(saved['consentAccepted'], isTrue);
      expect(saved['name'], 'Aina Tan');
      expect(saved['role'], 'parent');
      expect(app.path, MeekzRoutes.dashboard);
    });

    testWidgets(
        'if the profile appears meanwhile (sign-up finishing), the '
        'adult goes straight on without saving anything', (tester) async {
      final fs = FakeFirestore();
      seedAdult(fs);
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.consent);
      expect(app.path, MeekzRoutes.dashboard);
      expect(fs.writes, 0);
    });

    testWidgets('the adult can sign out instead', (tester) async {
      final fs = FakeFirestore();
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.consent);
      await tester.tap(find.text(en(AppText.signOut)));
      await settle(tester);
      expect(app.auth.signOuts, 1);
    });
  });
}
