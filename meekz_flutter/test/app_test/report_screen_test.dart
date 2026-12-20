import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/models/risk_classification.dart';
import 'package:meekz/services/app_providers.dart';
import 'package:meekz/services/template_explanation_service.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'test_support.dart';

String _report(String sessionId) => '/children/c1/sessions/$sessionId/report';

void main() {
  setUpAll(useLocalFontsForGoogleFonts);

  late FakeFirestore fs;

  setUp(() {
    fs = FakeFirestore();
    seedAdult(fs);
    seedChild(fs, 'c1', name: 'Adam');
  });

  group('report', () {
    Future<void> finishedSession(String language) async {
      seedSession(fs, 's1',
          status: 'completed',
          language: language,
          done: ['literacy', 'numeracy', 'attention']);
      for (final d in ScreeningDomain.values) {
        await saveResult(fs, 's1', d);
      }
    }

    testWidgets(
        'is written in the session\'s language, not the app '
        'language (B3)', (tester) async {
      await finishedSession('zh');
      await pumpMeekz(tester, fs, location: _report('s1'));
      final classification = RiskClassification.fromFirestore(
          fs.table('riskClassifications').values.single);
      final expected = const TemplateExplanationService()
          .build(classification: classification, language: LanguageCode.zh);
      expect(find.text(expected.explanationText), findsOneWidget);
    });

    testWidgets(
        'opening it twice never makes a second classification or '
        'summary (B1)', (tester) async {
      await finishedSession('ms');
      final app = await pumpMeekz(tester, fs, location: _report('s1'));
      app.router.go(_report('s1'));
      await settle(tester);
      expect(fs.count('riskClassifications'), 1);
      expect(fs.count('resultSummaries'), 1);
      expect(app.container.read(selectedLanguageProvider), LanguageCode.en);
    });
  });
}
