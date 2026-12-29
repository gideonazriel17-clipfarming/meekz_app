import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/screens/assessment/assessment_menu_screen.dart';
import 'package:meekz/screens/game/go_no_go_game.dart';
import 'package:meekz/screens/report/report_screen.dart';
import 'package:meekz/services/app_router.dart';
import 'package:meekz/widgets/start_screening.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';
import 'package:meekz/services/app_strings.dart';

String _menu(String sessionId) => '/children/c1/sessions/$sessionId/assessment';
String _game(String sessionId, String domain) =>
    '/children/c1/sessions/$sessionId/game/$domain';
String _report(String sessionId) => '/children/c1/sessions/$sessionId/report';

void main() {
  setUpAll(useLocalFontsForGoogleFonts);

  late FakeFirestore fs;

  setUp(() {
    fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c1', name: 'Adam');
  });

  String status(String id) =>
      fs.read('screeningSessions', id)!['status'] as String;

  group('an unfinished screening: resume or discard', () {
    setUp(() async {
      seedSession(fs, 'open1',
          done: ['literacy'], createdAt: DateTime(2026, 12, 18, 10));
      await saveResult(fs, 'open1', ScreeningDomain.literacy);
    });

    Future<TestApp> openChoice(WidgetTester tester) async {
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.dashboard);
      await tester.tap(find.text('Start Screening'));
      await settle(tester);
      return app;
    }

    testWidgets('the choice names the child, the date and the progress',
        (tester) async {
      await openChoice(tester);
      expect(find.text(en(AppText.startOpenTitle)), findsOneWidget);
      expect(
          find.text(openScreeningMessage(LanguageCode.en, 'Adam', '18 Dec 2026', 1)),
          findsOneWidget);
    });

    testWidgets('Resume opens the same screening', (tester) async {
      final app = await openChoice(tester);
      await tester.tap(find.text(en(AppText.startResume)));
      await settle(tester);
      expect(app.path, _menu('open1'));
      expect(fs.count('screeningSessions'), 1);
    });

    testWidgets(
        'Discard and start new closes the old one only after the '
        'adult confirms the new screening', (tester) async {
      final app = await openChoice(tester);
      await tester.tap(find.text(en(AppText.startDiscardAndNew)));
      await settle(tester);
      expect(find.text(en(AppText.startTitle)), findsOneWidget);
      await tester.tap(find.text(en(AppText.startConfirm)));
      await settle(tester);
      expect(status('open1'), 'invalid');
      expect(fs.count('screeningSessions'), 2);
      expect(app.path, isNot(_menu('open1')));
      expect(app.path, endsWith('/assessment'));
    });

    testWidgets('cancelling the new screening keeps the old one open',
        (tester) async {
      await openChoice(tester);
      await tester.tap(find.text(en(AppText.startDiscardAndNew)));
      await settle(tester);
      await tester.tap(find.text(en(AppText.cancel)));
      await settle(tester);
      expect(status('open1'), 'in_progress');
      expect(fs.count('screeningSessions'), 1);
    });
  });

  group('assessment menu', () {
    testWidgets('leaving with the back arrow keeps the screening open',
        (tester) async {
      seedSession(fs, 's1', done: ['literacy']);
      await saveResult(fs, 's1', ScreeningDomain.literacy);
      final app = await pumpMeekz(tester, fs, location: _menu('s1'));
      expect(find.text(en(AppText.assessmentLeaveHint)), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      expect(app.path, MeekzRoutes.dashboard);
      expect(status('s1'), 'in_progress');
    });

    testWidgets('Discard asks first, then closes the screening',
        (tester) async {
      seedSession(fs, 's1', done: ['literacy']);
      await saveResult(fs, 's1', ScreeningDomain.literacy);
      final app = await pumpMeekz(tester, fs, location: _menu('s1'));
      await tester.tap(find.text(en(AppText.assessmentDiscard)));
      await settle(tester);
      expect(find.text(en(AppText.assessmentDiscardMessage)), findsOneWidget);
      await tester.tap(find.text(en(AppText.assessmentKeep)));
      await settle(tester);
      expect(status('s1'), 'in_progress');

      await tester.tap(find.text(en(AppText.assessmentDiscard)));
      await settle(tester);
      await tester.tap(find.text(en(AppText.assessmentDiscardConfirm)).last);
      await settle(tester);
      expect(status('s1'), 'invalid');
      expect(app.path, MeekzRoutes.dashboard);
      expect(fs.count('riskClassifications'), 0);
    });

    testWidgets('no early end before any activity is finished', (tester) async {
      seedSession(fs, 's1');
      await pumpMeekz(tester, fs, location: _menu('s1'));
      expect(find.text(en(AppText.assessmentEndEarly)), findsNothing);
    });

    testWidgets('ending early opens a report clearly labelled incomplete',
        (tester) async {
      seedSession(fs, 's1', done: ['literacy']);
      await saveResult(fs, 's1', ScreeningDomain.literacy);
      final app = await pumpMeekz(tester, fs, location: _menu('s1'));
      await tester.ensureVisible(find.text(en(AppText.assessmentEndEarly)));
      await tester.tap(find.text(en(AppText.assessmentEndEarly)));
      await settle(tester);
      expect(find.text(endEarlyMessage(LanguageCode.en, 1)), findsOneWidget);
      await tester.tap(find.text(en(AppText.assessmentEndEarlyConfirm)));
      await settle(tester);
      expect(app.path, _report('s1'));
      expect(status('s1'), 'completed');
      expect(fs.count('riskClassifications'), 1);
      // The report is in the session's language (Malay in the fixtures).
      expect(find.text(ms(AppText.reportIncompleteTitle)), findsOneWidget);
      expect(find.text(incompleteReportMessage(LanguageCode.ms, 1)),
          findsOneWidget);
    });
  });

  testWidgets('a complete report has no incomplete label', (tester) async {
    seedSession(fs, 's1',
        status: 'completed', done: ['literacy', 'numeracy', 'attention']);
    for (final d in ScreeningDomain.values) {
      await saveResult(fs, 's1', d);
    }
    await pumpMeekz(tester, fs, location: _report('s1'));
    expect(find.text(ms(AppText.reportIncompleteTitle)), findsNothing);
    expect(find.text(en(AppText.reportIncompleteTitle)), findsNothing);
  });

  group('leaving a game half-way never saves a partial result', () {
    Future<TestApp> startAttention(WidgetTester tester) async {
      seedSession(fs, 's1');
      final app = await pumpMeekz(tester, fs, location: _menu('s1'));
      app.router.push(_game('s1', 'attention'));
      await settle(tester);
      await tester.tap(find.text(ms(AppText.gameStartActivity)));
      await settle(tester);
      expect(find.byType(GoNoGoGame), findsOneWidget);
      return app;
    }

    testWidgets('Exit', (tester) async {
      final app = await startAttention(tester);
      await tester.tap(find.text(ms(AppText.gameExit)));
      await settle(tester);
      await tester.tap(find.text(ms(AppText.gameExit)).last);
      await settle(tester);
      expect(app.path, _menu('s1'));
      expect(fs.count('gameResults'), 0);
      expect(fs.read('screeningSessions', 's1')!['domainsCompleted'], isEmpty);
    });

    testWidgets('the phone\'s back button asks first', (tester) async {
      final app = await startAttention(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text(ms(AppText.gameExitTitle)), findsOneWidget);
      await tester.tap(find.text(ms(AppText.gameContinue)));
      await settle(tester);
      expect(find.byType(GoNoGoGame), findsOneWidget);
      expect(app.path, _game('s1', 'attention'));
      expect(fs.count('gameResults'), 0);
    });
  });
}
