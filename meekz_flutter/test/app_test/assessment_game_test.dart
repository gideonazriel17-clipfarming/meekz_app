import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/go_no_go.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/screens/game/go_no_go_game.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';
import 'package:meekz/services/app_strings.dart';

String _menu(String sessionId) => '/children/c1/sessions/$sessionId/assessment';
String _game(String sessionId, String domain) =>
    '/children/c1/sessions/$sessionId/game/$domain';

const _goNoGo = GoNoGoMetrics(
  goTrials: 24,
  noGoTrials: 8,
  hits: 22,
  omissions: 2,
  commissions: 1,
  correctRejections: 7,
  averageResponseTimeMs: 650,
  repeatedErrors: 0,
  inactivityCount: 0,
  fastTaps: 0,
  flagReasons: [],
);

void main() {
  setUpAll(useLocalFontsForGoogleFonts);

  late FakeFirestore fs;

  setUp(() {
    fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c1', name: 'Adam');
  });

  group('assessment menu (B2: no Redo)', () {
    testWidgets('a finished activity shows Done and cannot be replayed',
        (tester) async {
      seedSession(fs, 's1', done: ['literacy']);
      await saveResult(fs, 's1', ScreeningDomain.literacy);
      final app = await pumpMeekz(tester, fs, location: _menu('s1'));
      expect(find.text('Redo'), findsNothing);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Start'), findsNWidgets(2));
      await tester.tap(find.text('Done'));
      await settle(tester);
      expect(app.path, _menu('s1'));
    });

    testWidgets('a missing session gives a calm message, not the class name',
        (tester) async {
      await pumpMeekz(tester, fs, location: _menu('nope'));
      expect(find.text('Screening session was not found.'), findsOneWidget);
      expect(find.textContaining('MeekzException'), findsNothing);
    });
  });

  group('game screen', () {
    testWidgets('a finished activity cannot be opened again (B2)',
        (tester) async {
      seedSession(fs, 's1', done: ['attention']);
      await saveResult(fs, 's1', ScreeningDomain.attention);
      await pumpMeekz(tester, fs, location: _game('s1', 'attention'));
      expect(find.text(en(AppText.progressAlreadyDone)), findsOneWidget);
      expect(find.byType(GoNoGoGame), findsNothing);
    });

    testWidgets(
        'a game follows the child\'s language, not the app language (zh)',
        (tester) async {
      seedSession(fs, 's1', language: 'zh');
      await pumpMeekz(tester, fs, location: _game('s1', 'attention'));
      String zh(AppText key) => appText(LanguageCode.zh, key);
      expect(find.text(zh(AppText.gameStartActivity)), findsOneWidget);
      expect(find.text(zh(AppText.gameInstructionsAttention)), findsOneWidget);
      expect(find.text(en(AppText.gameStartActivity)), findsNothing);
      await tester.tap(find.text(zh(AppText.gameStartActivity)));
      await settle(tester);
      expect(find.text(zh(AppText.gameExit)), findsOneWidget);
    });

    Future<void> finishAttention(WidgetTester tester) async {
      await tester.tap(find.text(ms(AppText.gameStartActivity)));
      await settle(tester);
      tester.widget<GoNoGoGame>(find.byType(GoNoGoGame)).onFinished(_goNoGo);
      await settle(tester);
    }

    testWidgets('the third activity makes exactly one classification (B1)',
        (tester) async {
      seedSession(fs, 's1', done: ['literacy', 'numeracy']);
      await saveResult(fs, 's1', ScreeningDomain.literacy);
      await saveResult(fs, 's1', ScreeningDomain.numeracy);
      await pumpMeekz(tester, fs, location: _menu('s1'));
      await tester.tap(find.text('Start'));
      await settle(tester);
      await finishAttention(tester);
      expect(fs.count('gameResults'), 3);
      expect(fs.count('riskClassifications'), 1);
      expect(fs.read('screeningSessions', 's1')!['domainsCompleted'],
          unorderedEquals(['literacy', 'numeracy', 'attention']));
    });

    testWidgets('the attention result also stores its trial detail (unscored)',
        (tester) async {
      seedSession(fs, 's1');
      await pumpMeekz(tester, fs, location: _game('s1', 'attention'));
      await finishAttention(tester);
      final saved = fs.table('gameResults').values.single;
      expect(saved['gameDesign'], 'go_no_go_v1');
      expect(saved['hits'], 22);
      expect(saved['missedStars'], 2);
      expect(saved['noGoTaps'], 1);
      expect(saved['missedPrompts'], 2, reason: 'scored fields unchanged');
    });

    testWidgets('an earlier activity makes no classification (B1)',
        (tester) async {
      seedSession(fs, 's1');
      await pumpMeekz(tester, fs, location: _game('s1', 'attention'));
      await finishAttention(tester);
      expect(fs.count('gameResults'), 1);
      expect(fs.count('riskClassifications'), 0);
    });

    testWidgets(
        'if saving stops half-way, Try again does not save the '
        'result twice', (tester) async {
      seedSession(fs, 's1');
      await pumpMeekz(tester, fs, location: _game('s1', 'attention'));
      fs.failAfterWrites = 1; // the result saves, the progress update fails
      await finishAttention(tester);
      expect(find.text(ms(AppText.tryAgain)), findsOneWidget);
      expect(fs.count('gameResults'), 1);
      fs.failAfterWrites = null;
      await tester.tap(find.text(ms(AppText.tryAgain)));
      await settle(tester);
      expect(fs.count('gameResults'), 1);
      expect(fs.read('screeningSessions', 's1')!['domainsCompleted'],
          ['attention']);
    });
  });
}
