import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/meekz_backend.dart';

void main() {
  Map<Object?, Object?> validAnswer({String generatedBy = 'ai'}) {
    // The Cloud Functions plugin hands back Map<Object?, Object?>.
    return <Object?, Object?>{
      'summaryId': 'summary_1',
      'generatedBy': generatedBy,
      'explanationText': 'A short, calm explanation.',
      'recommendationText': 'Continue everyday learning activities.',
      'disclaimer': meekzRequiredDisclaimer,
    };
  }

  group('SummaryGenerator.ai', () {
    test('has the Firestore value "ai"', () {
      expect(SummaryGenerator.ai.value, 'ai');
      expect(SummaryGeneratorFirestore.fromValue('ai'), SummaryGenerator.ai);
    });

    test('existing values and the safe default are unchanged', () {
      expect(SummaryGenerator.ruleBased.value, 'rule_based');
      expect(SummaryGenerator.template.value, 'template');
      expect(
        SummaryGeneratorFirestore.fromValue('something_else'),
        SummaryGenerator.template,
      );
    });
  });

  group('AiExplanationClient.parse', () {
    test('reads a valid AI answer', () {
      final result = AiExplanationClient.parse(validAnswer());

      expect(result.summaryId, 'summary_1');
      expect(result.generatedBy, SummaryGenerator.ai);
      expect(result.explanationText, 'A short, calm explanation.');
      expect(
        result.recommendationText,
        'Continue everyday learning activities.',
      );
      expect(result.disclaimer, meekzRequiredDisclaimer);
    });

    test('reads a template answer from the server fallback', () {
      final result = AiExplanationClient.parse(
        validAnswer(generatedBy: 'template'),
      );

      expect(result.generatedBy, SummaryGenerator.template);
    });

    test('rejects anything that is not a map', () {
      for (final bad in <Object?>[null, 'text', 42, <String>['a']]) {
        expect(
          () => AiExplanationClient.parse(bad),
          throwsA(isA<MeekzException>()),
        );
      }
    });

    test('rejects missing, empty or non-text fields', () {
      for (final key in <String>[
        'summaryId',
        'generatedBy',
        'explanationText',
        'recommendationText',
        'disclaimer',
      ]) {
        final missing = validAnswer()..remove(key);
        expect(
          () => AiExplanationClient.parse(missing),
          throwsA(isA<MeekzException>()),
          reason: 'missing $key',
        );

        final empty = validAnswer()..[key] = '   ';
        expect(
          () => AiExplanationClient.parse(empty),
          throwsA(isA<MeekzException>()),
          reason: 'empty $key',
        );

        final wrongType = validAnswer()..[key] = 123;
        expect(
          () => AiExplanationClient.parse(wrongType),
          throwsA(isA<MeekzException>()),
          reason: 'non-text $key',
        );
      }
    });
  });

  group('AiExplanationClient.generate', () {
    test('sends only the classification ID and the language', () async {
      Map<String, Object?>? sent;
      final client = AiExplanationClient(
        callable: (data) async {
          sent = data;
          return validAnswer();
        },
      );

      final result = await client.generate(
        classificationId: 'classification_1',
        language: LanguageCode.ms,
      );

      expect(sent, <String, Object?>{
        'classificationId': 'classification_1',
        'language': 'ms',
      });
      expect(result.generatedBy, SummaryGenerator.ai);
    });

    test('defaults to English', () async {
      Map<String, Object?>? sent;
      final client = AiExplanationClient(
        callable: (data) async {
          sent = data;
          return validAnswer();
        },
      );

      await client.generate(classificationId: 'classification_1');

      expect(sent!['language'], 'en');
    });

    test('turns a timeout into a MeekzException', () async {
      final client = AiExplanationClient(
        timeout: const Duration(milliseconds: 50),
        callable: (data) => Completer<Object?>().future,
      );

      await expectLater(
        client.generate(classificationId: 'classification_1'),
        throwsA(
          isA<MeekzException>().having(
            (error) => error.message,
            'message',
            contains('too long'),
          ),
        ),
      );
    });

    test('turns any failure into a MeekzException', () async {
      final client = AiExplanationClient(
        callable: (data) async => throw Exception('network down'),
      );

      await expectLater(
        client.generate(classificationId: 'classification_1'),
        throwsA(isA<MeekzException>()),
      );
    });

    test('turns a malformed server answer into a MeekzException', () async {
      final client = AiExplanationClient(callable: (data) async => null);

      await expectLater(
        client.generate(classificationId: 'classification_1'),
        throwsA(isA<MeekzException>()),
      );
    });

    test('uses an 8 second default timeout', () {
      expect(AiExplanationClient.defaultTimeout, const Duration(seconds: 8));
      expect(AiExplanationClient().timeout, const Duration(seconds: 8));
    });
  });
}
