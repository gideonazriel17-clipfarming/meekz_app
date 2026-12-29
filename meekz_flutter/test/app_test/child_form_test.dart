import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
    seedChild(fs, 'c1', name: 'Adam');
  });

  testWidgets(
      'child profile: Delete moves to the Recycle Bin and says so '
      '(B9)', (tester) async {
    await pumpMeekz(tester, fs, location: '/children/c1/edit');
    await tester.ensureVisible(find.text(en(AppText.deletionMoveToBin)));
    await settle(tester);
    await tester.tap(find.text(en(AppText.deletionMoveToBin)));
    await settle(tester);
    final dialog = find.byType(AlertDialog);
    expect(find.descendant(of: dialog, matching: find.textContaining('Adam')),
        findsWidgets);
    expect(
        find.descendant(
            of: dialog, matching: find.textContaining('Recycle Bin')),
        findsWidgets);
    // The old dialog claimed the move itself was permanent and progress
    // would be lost. It is restorable, so it must say so.
    for (final wrong in ['action is permanent', 'will be lost']) {
      expect(find.descendant(of: dialog, matching: find.textContaining(wrong)),
          findsNothing,
          reason: wrong);
    }
    expect(
        find.descendant(of: dialog, matching: find.textContaining('restore')),
        findsOneWidget);
  });
}
