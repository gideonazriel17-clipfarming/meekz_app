import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/services/app_router.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';

void main() {
  setUpAll(useLocalFontsForGoogleFonts);

  testWidgets('the dashboard lists the signed-in adult\'s children',
      (tester) async {
    final fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c1', name: 'Adam');
    seedChild(fs, 'c2', name: 'Not mine', uid: otherUid);
    await pumpMeekz(tester, fs, location: MeekzRoutes.dashboard);
    expect(find.text('Adam'), findsOneWidget);
    expect(find.text('Not mine'), findsNothing);
    expect(find.textContaining('Aina'), findsOneWidget);
  });
}
