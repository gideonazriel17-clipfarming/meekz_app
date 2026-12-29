import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/screens/child/child_detail_screen.dart';
import 'package:meekz/screens/child/compare_screen.dart';
import 'package:meekz/services/app_router.dart';
import 'package:meekz/services/screening_history_service.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';
import 'package:meekz/services/app_strings.dart';

const _detail = '/children/c1';
const _compare = '/children/c1/compare';

void main() {
  setUpAll(useLocalFontsForGoogleFonts);

  late FakeFirestore fs;

  setUp(() {
    fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c1', name: 'Adam');
  });

  group('child detail', () {
    testWidgets('tapping a child on the home screen opens it', (tester) async {
      final app = await pumpMeekz(tester, fs, location: MeekzRoutes.dashboard);
      await tester.tap(find.text('Adam'));
      await settle(tester);
      expect(app.path, _detail);
      expect(fs.count('screeningSessions'), 0);
    });

    testWidgets(
        'lists every screening with date, status, activities, '
        'overall indicator and reliability when it needs attention',
        (tester) async {
      seedFinished(fs, 'a', 3, overall: 'moderate', reliability: 'caution');
      seedFinished(fs, 'b', 10, overall: 'low', done: ['literacy']);
      seedSession(fs, 'open',
          done: ['numeracy'], createdAt: DateTime(2026, 12, 15, 9));
      seedSession(fs, 'gone',
          status: 'invalid', createdAt: DateTime(2026, 12, 1, 9));
      await pumpMeekz(tester, fs, location: _detail);

      expect(find.text('15 Dec 2026'), findsOneWidget);
      expect(find.text('10 Dec 2026'), findsOneWidget);
      expect(find.text('3 Dec 2026'), findsOneWidget);
      expect(find.text('1 Dec 2026'), findsOneWidget);
      for (final kind in HistoryKind.values) {
        expect(find.text(en(historyKindText(kind))), findsOneWidget,
            reason: '$kind');
      }
      expect(find.text(en(AppText.childActivities, {'done': '3'})), findsOneWidget);
      expect(find.text(en(AppText.childActivities, {'done': '1'})), findsNWidgets(2));
      expect(find.text('Moderate'), findsOneWidget);
      expect(find.text('Low'), findsOneWidget);
      expect(find.text('Review needed'), findsOneWidget);
      expect(find.text('Reliable'), findsNothing);
    });

    testWidgets('Screen again: last screened date, no advice on when',
        (tester) async {
      seedFinished(fs, 'a', 3);
      seedFinished(fs, 'b', 10);
      seedSession(fs, 'open', createdAt: DateTime(2026, 12, 15, 9));
      await pumpMeekz(tester, fs, location: _detail);
      expect(find.text(en(AppText.childLastScreened, {'date': '10 Dec 2026'})),
          findsOneWidget);
      expect(find.text(en(AppText.childStartNew)), findsOneWidget);
      for (final word in ['week', 'month', 'year', 'should screen', 'every']) {
        expect(find.textContaining(word, findRichText: true), findsNothing,
            reason: word);
      }
    });

    testWidgets('a child never screened says so', (tester) async {
      await pumpMeekz(tester, fs, location: _detail);
      expect(find.text(en(AppText.childNotScreened)), findsOneWidget);
      expect(find.text(en(AppText.childNoHistory)), findsOneWidget);
      expect(find.text(en(AppText.childCompare)), findsNothing);
    });

    testWidgets('Start a new screening uses the same confirmed start',
        (tester) async {
      await pumpMeekz(tester, fs, location: _detail);
      await tester.tap(find.text(en(AppText.childStartNew)));
      await settle(tester);
      expect(find.text(en(AppText.startTitle)), findsOneWidget);
    });

    testWidgets(
        'a finished screening opens its past report; going back '
        'returns here', (tester) async {
      seedFinished(fs, 'a', 3, overall: 'moderate');
      for (final d in ScreeningDomain.values) {
        await saveResult(fs, 'a', d);
      }
      final app = await pumpMeekz(tester, fs, location: _detail);
      await tester.tap(find.text('3 Dec 2026'));
      await settle(tester);
      expect(app.path, '/children/c1/sessions/a/report');
      expect(fs.count('riskClassifications'), 1,
          reason: 'a past report never makes a new classification');
      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      expect(app.path, _detail);
    });

    testWidgets('an unfinished screening opens where it was left',
        (tester) async {
      seedSession(fs, 'open', createdAt: DateTime(2026, 12, 15, 9));
      final app = await pumpMeekz(tester, fs, location: _detail);
      await tester.tap(find.text('15 Dec 2026'));
      await settle(tester);
      expect(app.path, '/children/c1/sessions/open/assessment');
    });
  });

  group('comparison', () {
    setUp(() {
      seedFinished(fs, 'a', 1,
          overall: 'moderate', literacy: 'moderate', attention: 'high');
      seedFinished(fs, 'b', 5,
          overall: 'low', literacy: 'low', attention: 'high');
      seedFinished(fs, 'c', 9,
          overall: 'high', literacy: 'high', reliability: 'caution');
      fs.seed('resultSummaries', 'sum_c', {
        'summaryId': 'sum_c',
        'sessionId': 'c',
        'childId': 'c1',
        'userId': testUid,
        'explanationText': 'e',
        'recommendationText': 'Guidance from the latest screening.',
        'generatedBy': 'template',
        'disclaimer': 'd',
        'createdAt': DateTime(2026, 12, 9, 10),
      });
    });

    testWidgets('is offered on the child screen when two can be compared',
        (tester) async {
      final app = await pumpMeekz(tester, fs, location: _detail);
      await tester.ensureVisible(find.text(en(AppText.childCompare)));
      await tester.tap(find.text(en(AppText.childCompare)));
      await settle(tester);
      expect(app.path, _compare);
    });

    testWidgets('neutral wording; latest two by default', (tester) async {
      await pumpMeekz(tester, fs, location: _compare);
      expect(
          find.text(compareLine(LanguageCode.en, ComparedMeasure.overall, IndicatorLevel.low, IndicatorLevel.high)),
          findsOneWidget);
      expect(find.text('Overall indicator: changed from low to high.'),
          findsOneWidget);
      expect(
          find.text(
              'Attention-related task-behaviour indicator: changed from high '
              'to low.'),
          findsOneWidget);
      expect(
          find.text('Numeracy-related indicator: stayed low.'), findsOneWidget);
      for (final word in ['improv', 'better', 'worse', 'progress', 'declin']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    });

    testWidgets(
        'referral guidance prompts come from the latest completed '
        'screening only, whichever two are compared', (tester) async {
      await pumpMeekz(tester, fs, location: _compare);
      // Compare the two older screenings instead.
      await tester.tap(find.byKey(const ValueKey('compare-earlier')));
      await settle(tester);
      await tester.tap(find.text('1 Dec 2026').last);
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('compare-later')));
      await settle(tester);
      await tester.tap(find.text('5 Dec 2026').last);
      await settle(tester);
      expect(find.text('Overall indicator: changed from moderate to low.'),
          findsOneWidget);
      expect(find.text('Guidance from the latest screening.'), findsOneWidget);
      expect(find.text(en(AppText.compareGuidanceFrom, {'date': '9 Dec 2026'})), findsOneWidget);
      // The disclaimer is always shown.
      expect(
          find.textContaining('preliminary screening indicator'), findsWidgets);
    });

    testWidgets('fewer than two finished screenings: says what is needed',
        (tester) async {
      fs = FakeFirestore();
      seedAdult(fs);
      seedChild(fs, 'c1', name: 'Adam');
      seedFinished(fs, 'only', 2);
      await pumpMeekz(tester, fs, location: _compare);
      expect(find.text(en(AppText.compareNeedTwo)), findsOneWidget);
    });
  });
}
