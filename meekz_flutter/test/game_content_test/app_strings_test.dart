import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_disclaimer.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/services/app_strings.dart';

// Forbidden phrases from AGENTS.md hard rule 4.
const _forbidden = [
  'diagnosed',
  'confirmed disorder',
  'has dyslexia',
  'has dyscalculia',
  'has adhd',
  'adhd confirmed',
  'dyslexia detected',
  'dyscalculia detected',
  'disorder identified',
  'learning disability confirmed',
  'learning disability detected',
  'clinical diagnosis',
  'confirmed learning disability',
];

Set<String> _placeholders(String text) =>
    RegExp(r'\{(\w+)\}').allMatches(text).map((m) => m.group(1)!).toSet();

void main() {
  group('app text table', () {
    test('every key has non-empty text in en, ms and zh', () {
      for (final lang in LanguageCode.values) {
        for (final key in AppText.values) {
          expect(appText(lang, key).trim(), isNotEmpty,
              reason: '${lang.name} ${key.name}');
        }
      }
    });

    test('every language uses the same placeholders for each key', () {
      for (final key in AppText.values) {
        final en = _placeholders(appText(LanguageCode.en, key));
        for (final lang in LanguageCode.values) {
          // Raw text: placeholders are not replaced when no args are given.
          expect(_placeholders(appText(lang, key)), en,
              reason: '${lang.name} ${key.name}');
        }
      }
    });

    test('placeholders are filled from args', () {
      expect(
        appText(LanguageCode.en, AppText.gameQuestionSummary,
            {'practice': '2', 'scored': '10'}),
        '2 practice + 10 questions',
      );
      expect(
        appText(LanguageCode.zh, AppText.reportGeneratedOn, {'date': 'X'}),
        '生成日期：X',
      );
    });

    test('no forbidden phrase in any interface text or disclaimer', () {
      for (final lang in LanguageCode.values) {
        final all = [
          ...AppText.values.map((k) => appText(lang, k)),
          requiredDisclaimerText(lang),
        ];
        for (final text in all) {
          for (final phrase in _forbidden) {
            expect(text.toLowerCase().contains(phrase), isFalse,
                reason: '${lang.name}: "$phrase" in "$text"');
          }
        }
      }
    });

    test('ms and zh are marked draft, en is not', () {
      expect(appTextIsDraft(LanguageCode.en), isFalse);
      expect(appTextIsDraft(LanguageCode.ms), isTrue);
      expect(appTextIsDraft(LanguageCode.zh), isTrue);
    });
  });

  group('required disclaimer', () {
    test('English matches the stored disclaimer constant', () {
      expect(requiredDisclaimerText(LanguageCode.en), meekzRequiredDisclaimer);
    });

    test('ms and zh match the server templates word for word', () {
      for (final lang in [LanguageCode.ms, LanguageCode.zh]) {
        final js =
            File('functions/templates/${lang.name}.js').readAsStringSync();
        expect(js.contains(requiredDisclaimerText(lang)), isTrue,
            reason: '${lang.name} disclaimer drifted from the template');
      }
    });

    test('the three disclaimers are different texts', () {
      final texts = LanguageCode.values.map(requiredDisclaimerText).toSet();
      expect(texts.length, 3);
    });
  });
}
