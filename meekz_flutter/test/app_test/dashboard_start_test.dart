import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/services/app_providers.dart';
import 'package:meekz/services/app_router.dart';
import 'package:meekz/widgets/start_screening.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';
import 'package:meekz/services/app_strings.dart';

void main() {
  setUpAll(useLocalFontsForGoogleFonts);

  late FakeFirestore fs;

  setUp(() {
    fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c1', name: 'Adam', language: 'ms');
  });

  testWidgets('tapping the card does not start a screening (B4)',
      (tester) async {
    await pumpMeekz(tester, fs, location: MeekzRoutes.dashboard);
    await tester.tap(find.text('Adam'));
    await settle(tester);
    expect(fs.count('screeningSessions'), 0);
  });

  testWidgets(
      'Start Screening asks the adult to confirm first; Cancel '
      'starts nothing (B10)', (tester) async {
    await pumpMeekz(tester, fs, location: MeekzRoutes.dashboard);
    await tester.tap(find.text('Start Screening'));
    await settle(tester);
    expect(find.text(StartScreeningText.title), findsOneWidget);
    expect(find.textContaining('Adam'), findsWidgets);
    await tester.tap(find.text(StartScreeningText.cancel));
    await settle(tester);
    expect(fs.count('screeningSessions'), 0);
  });

  testWidgets(
      'after confirming, the session uses the child\'s language, '
      'not the app language (B3, B10)', (tester) async {
    final app = await pumpMeekz(tester, fs, location: MeekzRoutes.dashboard);
    app.container.read(selectedLanguageProvider.notifier).state =
        LanguageCode.en;
    await tester.tap(find.text('Start Screening'));
    await settle(tester);
    await tester.tap(find.text(StartScreeningText.confirm));
    await settle(tester);
    final sessions = fs.table('screeningSessions').values.toList();
    expect(sessions, hasLength(1));
    expect(sessions.single['language'], 'ms');
    expect(sessions.single['consentConfirmed'], isTrue);
    expect(app.path, endsWith('/assessment'));
  });

  testWidgets('an unfinished screening is resumed, not duplicated (B4)',
      (tester) async {
    seedSession(fs, 'open1', done: ['literacy']);
    final app = await pumpMeekz(tester, fs, location: MeekzRoutes.dashboard);
    await tester.tap(find.text('Start Screening'));
    await settle(tester);
    await tester.tap(find.text(StartScreeningText.resume));
    await settle(tester);
    expect(fs.count('screeningSessions'), 1);
    expect(app.path, contains('/sessions/open1/'));
  });

  testWidgets('no connection: a calm message, never the raw error (B6)',
      (tester) async {
    fs.failReads = FirebaseException(
        plugin: 'cloud_firestore', code: 'unavailable', message: 'raw detail');
    await pumpMeekz(tester, fs, location: MeekzRoutes.dashboard);
    expect(find.text(en(AppText.errorOffline)), findsWidgets);
    expect(find.textContaining('raw detail'), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
  });
}
