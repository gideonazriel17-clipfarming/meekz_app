import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/screens/child/child_profile_form_screen.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';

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
    await tester.ensureVisible(find.text(ChildFormText.binConfirm));
    await settle(tester);
    await tester.tap(find.text(ChildFormText.binConfirm));
    await settle(tester);
    final dialog = find.byType(AlertDialog);
    expect(find.descendant(of: dialog, matching: find.textContaining('Adam')),
        findsWidgets);
    expect(
        find.descendant(
            of: dialog, matching: find.textContaining('Recycle Bin')),
        findsWidgets);
    expect(
        find.descendant(of: dialog, matching: find.textContaining('permanent')),
        findsNothing);
  });
}
