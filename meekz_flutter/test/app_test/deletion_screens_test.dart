import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/services/app_providers.dart';
import 'package:meekz/services/app_router.dart';
import 'package:meekz/services/data_deletion_service.dart';
import 'package:meekz/widgets/child_deletion.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';
import 'package:meekz/services/app_strings.dart';

const _detail = '/children/c1';

void main() {
  setUpAll(useLocalFontsForGoogleFonts);

  late FakeFirestore fs;

  setUp(() async {
    fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c1', name: 'Adam');
    seedChild(fs, 'c2', name: 'Mei');
    seedSession(fs, 's1', status: 'completed');
    for (final d in ScreeningDomain.values) {
      await saveResult(fs, 's1', d);
    }
    seedClassification(fs, 'k1', 's1');
  });

  Future<void> openMenuItem(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip(en(AppText.deletionMoreOptions)));
    await settle(tester);
    await tester.tap(find.text(item).last);
    await settle(tester);
  }

  int adamDocs() => [
        'screeningSessions',
        'gameResults',
        'riskClassifications',
      ].fold(
          0,
          (n, c) =>
              n + fs.table(c).values.where((d) => d['childId'] == 'c1').length);

  group('Delete permanently (from the child\'s screen)', () {
    testWidgets('asks first, naming the child; Cancel deletes nothing',
        (tester) async {
      await pumpMeekz(tester, fs, location: _detail);
      await openMenuItem(tester, en(AppText.deletionDeleteForever));
      expect(find.text(en(AppText.deletionForeverTitle, {'name': 'Adam'})), findsOneWidget);
      expect(
          find.text(en(AppText.deletionForeverMessage, {'name': 'Adam'})), findsOneWidget);
      await tester.tap(find.text(en(AppText.cancel)));
      await settle(tester);
      expect(fs.read('children', 'c1'), isNotNull);
      expect(adamDocs(), 5);
    });

    testWidgets('confirming deletes the child and all their data',
        (tester) async {
      final app = await pumpMeekz(tester, fs, location: _detail);
      await openMenuItem(tester, en(AppText.deletionDeleteForever));
      await tester.tap(find.text(en(AppText.deletionDeleteForever)).last);
      await settle(tester, 20);
      expect(fs.read('children', 'c1'), isNull);
      expect(adamDocs(), 0);
      expect(fs.read('children', 'c2'), isNotNull);
      expect(app.path, MeekzRoutes.dashboard);
      expect(find.text(en(AppText.deletionDeleted, {'name': 'Adam'})), findsOneWidget);
      expect(find.text('Adam'), findsNothing);
    });

    testWidgets('if it fails half-way, says so calmly and how it will finish',
        (tester) async {
      await pumpMeekz(tester, fs, location: _detail);
      await openMenuItem(tester, en(AppText.deletionDeleteForever));
      fs.failAfterWrites = 1;
      await tester.tap(find.text(en(AppText.deletionDeleteForever)).last);
      await settle(tester, 20);
      expect(find.textContaining(en(AppText.deletionUnfinished)), findsOneWidget);
      expect(fs.read('children', 'c1')!['deletionPending'], isTrue);
    });
  });

  testWidgets('Move to Recycle Bin from the child\'s screen', (tester) async {
    final app = await pumpMeekz(tester, fs, location: _detail);
    await openMenuItem(tester, en(AppText.deletionMoveToBin));
    expect(find.text(binMessageText(LanguageCode.en, 'Adam')), findsOneWidget);
    await tester.tap(find.text(en(AppText.deletionMoveToBin)).last);
    await settle(tester);
    expect(fs.read('children', 'c1')!['isDeleted'], isTrue);
    expect(adamDocs(), 5, reason: 'results are kept in the Recycle Bin');
    expect(app.path, MeekzRoutes.dashboard);
    expect(find.text('Adam'), findsNothing);
  });

  group('Recycle Bin', () {
    Future<void> openBin(WidgetTester tester) async {
      await pumpMeekz(tester, fs, location: MeekzRoutes.dashboard, overrides: [
        dataDeletionServiceProvider.overrideWithValue(DataDeletionService(
            firestore: fs, clock: () => DateTime(2026, 12, 21, 12))),
      ]);
      await tester.tap(find.byTooltip('Recycle Bin'));
      await settle(tester, 20);
    }

    testWidgets('explains the 30 days and shows when each will go',
        (tester) async {
      seedChild(fs, 'b1',
          name: 'Binned', deleted: true, deletedAt: DateTime(2026, 12, 19));
      await openBin(tester);
      expect(find.text(binExplainerText(LanguageCode.en)), findsOneWidget);
      expect(find.text('Binned'), findsOneWidget);
      expect(
          find.text(en(AppText.deletionGoesOn, {'date': '18 Jan 2027'})), findsOneWidget);
    });

    testWidgets('opening it deletes profiles there for 30 days or more',
        (tester) async {
      seedChild(fs, 'old',
          name: 'Old', deleted: true, deletedAt: DateTime(2026, 11, 20));
      seedSession(fs, 'old_s', childId: 'old', status: 'completed');
      seedChild(fs, 'new',
          name: 'Recent', deleted: true, deletedAt: DateTime(2026, 12, 1));
      await openBin(tester);
      expect(fs.read('children', 'old'), isNull);
      expect(fs.read('screeningSessions', 'old_s'), isNull);
      expect(find.text('Old'), findsNothing);
      expect(find.text('Recent'), findsOneWidget);
    });

    testWidgets('Delete permanently there asks first, naming the child',
        (tester) async {
      seedChild(fs, 'b1',
          name: 'Binned', deleted: true, deletedAt: DateTime(2026, 12, 19));
      await openBin(tester);
      await tester.tap(find.text(en(AppText.deletionDeleteForever)));
      await settle(tester);
      expect(
          find.text(en(AppText.deletionForeverTitle, {'name': 'Binned'})), findsOneWidget);
      await tester.tap(find.text(en(AppText.deletionDeleteForever)).last);
      await settle(tester, 20);
      expect(fs.read('children', 'b1'), isNull);
    });

    testWidgets('Restore still works', (tester) async {
      seedChild(fs, 'b1',
          name: 'Binned', deleted: true, deletedAt: DateTime(2026, 12, 19));
      await openBin(tester);
      await tester.tap(find.text('Restore'));
      await settle(tester);
      expect(fs.read('children', 'b1')!['isDeleted'], isFalse);
    });
  });

  testWidgets('the child form uses the same Recycle Bin wording',
      (tester) async {
    await pumpMeekz(tester, fs, location: '/children/c1/edit');
    await tester.ensureVisible(find.text(en(AppText.deletionMoveToBin)));
    await settle(tester);
    await tester.tap(find.text(en(AppText.deletionMoveToBin)));
    await settle(tester);
    final dialog = find.byType(AlertDialog);
    expect(
        find.descendant(
            of: dialog,
            matching: find.text(binMessageText(LanguageCode.en, 'Adam'))),
        findsOneWidget);
  });
}
