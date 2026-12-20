import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/services/template_explanation_service.dart';

/// The English fallback text uses British spelling (Phase 5).
void main() {
  test('English recommendations say "counsellor", never "counselor"', () {
    final texts = [
      for (final level in IndicatorLevel.values)
        for (final flag in ReliabilityFlag.values)
          TemplateExplanationService.buildRecommendationText(
            language: LanguageCode.en,
            overallIndicator: level,
            reliabilityFlag: flag,
          ),
    ];
    expect(texts.where((t) => t.contains('counsellor')), isNotEmpty);
    for (final text in texts) {
      expect(text.toLowerCase(), isNot(contains('counselor')), reason: text);
    }
  });
}
