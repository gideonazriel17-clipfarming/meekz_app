import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_disclaimer.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/models/risk_classification.dart';
import 'package:meekz/services/app_providers.dart';
import 'package:meekz/services/template_explanation_service.dart';

import 'app_fixtures.dart';
import 'fake_firestore.dart';
import 'fake_worker.dart';
import 'test_support.dart';
import 'package:meekz/services/app_strings.dart';

String _report(String sessionId) => '/children/c1/sessions/$sessionId/report';

/// Every text on the report, collected while scrolling from top to bottom,
/// so "not shown" checks cover the whole page and not just the first screen.
Future<Set<String>> _allTexts(WidgetTester tester) async {
  final seen = <String>{};
  void collect() {
    for (final w in tester.widgetList<Text>(find.byType(Text))) {
      final text = w.data ?? w.textSpan?.toPlainText();
      if (text != null) seen.add(text);
    }
  }

  final list = find.byType(Scrollable).first;
  collect();
  for (var i = 0; i < 40; i++) {
    final position = tester.state<ScrollableState>(list).position;
    if (position.pixels >= position.maxScrollExtent) break;
    await tester.drag(list, const Offset(0, -300));
    await tester.pump();
    collect();
  }
  return seen;
}

void main() {
  setUpAll(useLocalFontsForGoogleFonts);

  late FakeFirestore fs;
  late FakeWorker worker;

  setUp(() {
    fs = FakeFirestore();
    worker = FakeWorker();
    seedAdult(fs);
    seedChild(fs, 'c1', name: 'Adam');
  });

  Future<TestApp> open(WidgetTester tester, String sessionId) {
    usePhoneScreen(tester);
    return pumpMeekz(tester, fs,
        location: _report(sessionId),
        overrides: [aiExplanationClientProvider.overrideWithValue(worker.client())]);
  }

  Future<void> tapTryAgain(WidgetTester tester) async {
    final button = find.text(appText(LanguageCode.en, AppText.tryAgain));
    if (button.evaluate().isEmpty) {
      await tester.scrollUntilVisible(button, 200,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(button);
    await tester.tap(button);
    await settle(tester);
  }

  Future<void> finishedSession(String language) async {
    seedSession(fs, 's1',
        status: 'completed',
        language: language,
        done: ['literacy', 'numeracy', 'attention']);
    for (final d in ScreeningDomain.values) {
      await saveResult(fs, 's1', d);
    }
  }

  RiskClassification classification() =>
      RiskClassification.fromFirestore(fs.table('riskClassifications').values.single);

  String guidance(LanguageCode language) => const TemplateExplanationService()
      .build(classification: classification(), language: language)
      .recommendationText;

  String templateExplanation(LanguageCode language) => const TemplateExplanationService()
      .build(classification: classification(), language: language)
      .explanationText;

  group('report: AI explanation per domain', () {
    testWidgets(
        'one section per domain under its own heading, in the session\'s '
        'language (B3)', (tester) async {
      await finishedSession('zh');
      await open(tester, 's1');
      final texts = await _allTexts(tester);
      for (final domain in ScreeningDomain.values) {
        expect(texts, contains(appText(LanguageCode.zh, domainText(domain))));
        expect(texts, contains(workerSections['zh']![domain.value]!));
      }
      expect(texts, contains(appText(LanguageCode.zh, AppText.reportSuggestTitle)));
      expect(texts, contains(appText(LanguageCode.zh, AppText.referralGuidanceTitle)));
      expect(worker.lastBody!['language'], 'zh');
      expect(worker.lastBody!['sessionId'], 's1');
    });

    testWidgets('referral guidance prompts and the disclaimer are fixed text',
        (tester) async {
      await finishedSession('en');
      await open(tester, 's1');
      final texts = await _allTexts(tester);
      expect(texts, contains('Referral guidance prompts'));
      expect(texts, isNot(contains('Recommended next steps')));
      expect(texts, contains(guidance(LanguageCode.en)));
      expect(texts, contains(meekzRequiredDisclaimer));
      expect(texts, isNot(contains(templateExplanation(LanguageCode.en))),
          reason: 'no template explanation');
    });

    testWidgets(
        'opening it twice never makes a second classification or summary, '
        'and does not ask the Worker again (B1)', (tester) async {
      await finishedSession('ms');
      final app = await open(tester, 's1');
      app.router.go(_report('s1'));
      await settle(tester);
      expect(fs.count('riskClassifications'), 1);
      expect(fs.count('resultSummaries'), 1);
      expect(worker.calls, 1);
      expect(app.container.read(selectedLanguageProvider), LanguageCode.en);
    });
  });

  group('report: explanation unavailable', () {
    testWidgets(
        'indicators, referral guidance and disclaimer stay; "Explanation '
        'unavailable" and "Try again" are shown; nothing is saved',
        (tester) async {
      await finishedSession('en');
      worker.fail = true;
      await open(tester, 's1');
      final texts = await _allTexts(tester);
      expect(texts, contains(appText(LanguageCode.en, AppText.reportUnavailable)));
      expect(texts, contains(appText(LanguageCode.en, AppText.tryAgain)));
      expect(texts, contains('Domain Indicators'));
      expect(texts, contains(guidance(LanguageCode.en)));
      expect(texts, contains(meekzRequiredDisclaimer));
      expect(texts, isNot(contains(templateExplanation(LanguageCode.en))));
      expect(fs.count('resultSummaries'), 0);
    });

    testWidgets('Try again asks the Worker again; one summary is saved',
        (tester) async {
      await finishedSession('en');
      worker.fail = true;
      await open(tester, 's1');
      worker.fail = false;
      await tapTryAgain(tester);
      expect(worker.calls, 2);
      final texts = await _allTexts(tester);
      expect(texts, contains(workerSections['en']!['attention']!));
      expect(texts, isNot(contains(appText(LanguageCode.en, AppText.reportUnavailable))));
      expect(fs.count('resultSummaries'), 1);
    });

    testWidgets('Try again that fails again keeps the calm message',
        (tester) async {
      await finishedSession('en');
      worker.fail = true;
      await open(tester, 's1');
      await tapTryAgain(tester);
      expect(worker.calls, 2);
      expect(await _allTexts(tester), contains(appText(LanguageCode.en, AppText.reportUnavailable)));
      expect(fs.count('resultSummaries'), 0);
    });

    testWidgets('no answer within 8 seconds: unavailable, not a spinner forever',
        (tester) async {
      await finishedSession('en');
      worker.hang = true;
      await open(tester, 's1');
      expect(await _allTexts(tester), contains(appText(LanguageCode.en, AppText.reportWriting)));
      await tester.pump(const Duration(seconds: 9));
      await settle(tester);
      final texts = await _allTexts(tester);
      expect(texts, contains(appText(LanguageCode.en, AppText.reportUnavailable)));
      expect(texts, contains(appText(LanguageCode.en, AppText.tryAgain)));
    });
  });

  group('report: older summaries', () {
    void seedSummary(String id, String generatedBy, String text) {
      fs.seed('resultSummaries', id, {
        'summaryId': id,
        'sessionId': 's1',
        'childId': 'c1',
        'userId': testUid,
        'explanationText': text,
        'recommendationText': 'Old guidance.',
        'generatedBy': generatedBy,
        'disclaimer': meekzRequiredDisclaimer,
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 19)),
      });
    }

    testWidgets('an old AI summary with one explanation is shown as it is',
        (tester) async {
      await finishedSession('en');
      seedClassification(fs, 'k1', 's1');
      seedSummary('old_ai', 'ai', 'The screening shows low indicators overall.');
      await open(tester, 's1');
      final texts = await _allTexts(tester);
      expect(texts, contains('The screening shows low indicators overall.'));
      expect(worker.calls, 0);
      expect(texts,
          isNot(contains(appText(LanguageCode.en, domainText(ScreeningDomain.literacy)))));
    });

    testWidgets('an old template summary is replaced by a new AI request',
        (tester) async {
      await finishedSession('en');
      seedClassification(fs, 'k1', 's1');
      seedSummary('tmpl', 'template', 'Old template explanation.');
      await open(tester, 's1');
      expect(worker.calls, 1);
      final texts = await _allTexts(tester);
      expect(texts, isNot(contains('Old template explanation.')));
      expect(texts, contains(workerSections['en']!['literacy']!));
      expect(fs.table('resultSummaries').keys.where((id) => id.startsWith('ai_')),
          hasLength(1));
    });
  });
}
