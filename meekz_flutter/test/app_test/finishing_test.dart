import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_disclaimer.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/screens/game/game_screen.dart';
import 'package:meekz/services/app_router.dart';
import 'package:meekz/widgets/meekz_theme.dart';
import 'package:meekz/widgets/shared_widgets.dart';
import 'package:meekz/widgets/start_screening.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';
import 'package:meekz/services/app_strings.dart';

/// Phase 5: slow or missing connection, retries, the disclaimer.
void main() {
  setUpAll(useLocalFontsForGoogleFonts);

  group('slow connection hint', () {
    Future<void> pumpLoading(WidgetTester tester, {bool saving = false}) =>
        tester.pumpWidget(MaterialApp(
          theme: buildMeekzTheme(),
          home: Scaffold(body: LoadingBody(saving: saving)),
        ));

    testWidgets('a spinner explains itself after 8 seconds', (tester) async {
      await pumpLoading(tester);
      await tester.pump(const Duration(seconds: 7));
      expect(find.text(LoadingText.slow), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text(LoadingText.slow), findsOneWidget);
    });

    testWidgets('while saving, it says the save will finish by itself',
        (tester) async {
      await pumpLoading(tester, saving: true);
      await tester.pump(const Duration(seconds: 9));
      expect(find.text(LoadingText.slowSave), findsOneWidget);
    });
  });

  testWidgets('starting a screening shows progress until it is ready',
      (tester) async {
    final fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c1', name: 'Adam');
    final app = await pumpMeekz(tester, fs, location: MeekzRoutes.dashboard);
    await tester.tap(find.text('Start Screening'));
    await settle(tester);
    fs.writeDelay = const Duration(seconds: 10); // a slow connection
    await tester.tap(find.text(StartScreeningText.confirm));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(StartScreeningText.starting), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
    expect(find.text(LoadingText.slowSave), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(find.text(StartScreeningText.starting), findsNothing);
    expect(app.path, contains('/assessment'));
  });

  group('try again', () {
    testWidgets('an activity that failed to load can be retried',
        (tester) async {
      final fs = FakeFirestore();
      seedAdult(fs);
      seedChild(fs, 'c1');
      seedSession(fs, 's1', status: 'in_progress');
      fs.failReads =
          FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
      await pumpMeekz(tester, fs,
          location: '/children/c1/sessions/s1/game/attention');
      expect(find.text(en(AppText.errorOffline)), findsOneWidget);
      fs.failReads = null;
      await tester.tap(find.text(GameText.tryAgain));
      await settle(tester);
      expect(find.text(en(AppText.errorOffline)), findsNothing);
      expect(find.text(GameText.tryAgain), findsNothing);
    });

    testWidgets('the Recycle Bin can retry after a connection problem',
        (tester) async {
      final fs = FakeFirestore();
      seedAdult(fs);
      seedChild(fs, 'b1',
          name: 'Binned', deleted: true, deletedAt: DateTime.now());
      await pumpMeekz(tester, fs, location: MeekzRoutes.dashboard);
      fs.failReads =
          FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
      await tester.tap(find.byTooltip('Recycle Bin'));
      await settle(tester, 20);
      expect(find.text(en(AppText.errorOffline)), findsWidgets);
      fs.failReads = null;
      await tester.tap(find.text('Try again').last);
      await settle(tester, 20);
      expect(find.text('Binned'), findsOneWidget);
    });
  });

  testWidgets('the child\'s screen shows the disclaimer with indicators',
      (tester) async {
    final fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c1', name: 'Adam');
    seedChild(fs, 'c2', name: 'Mei');
    seedSession(fs, 's1', status: 'completed');
    for (final d in ScreeningDomain.values) {
      await saveResult(fs, 's1', d);
    }
    seedClassification(fs, 'k1', 's1');
    await pumpMeekz(tester, fs, location: '/children/c1');
    await tester.scrollUntilVisible(find.text(meekzRequiredDisclaimer), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text(meekzRequiredDisclaimer), findsOneWidget);
  });

  testWidgets('no disclaimer is needed when no indicators are shown',
      (tester) async {
    final fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c2', name: 'Mei');
    await pumpMeekz(tester, fs, location: '/children/c2');
    expect(find.text('Mei'), findsWidgets);
    expect(find.text(meekzRequiredDisclaimer), findsNothing);
  });
}
