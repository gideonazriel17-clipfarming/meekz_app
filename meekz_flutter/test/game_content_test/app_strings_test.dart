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
    test('no key is missing in any language (en, ms, zh)', () {
      for (final lang in LanguageCode.values) {
        final missing = AppText.values
            .where((key) => !appTextTable(lang).containsKey(key))
            .map((key) => key.name)
            .toList();
        expect(missing, isEmpty,
            reason: '${lang.name} is missing: ${missing.join(', ')}');
      }
    });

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
        appText(LanguageCode.en, AppText.privacyKeptBody, {'days': '30'}),
        contains('deleted permanently 30 days later'),
      );
      expect(
        appText(LanguageCode.zh, AppText.forgotSent, {'email': 'a@b.test'}),
        startsWith('如果 a@b.test 有对应的账户'),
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

    test('locked terms are exact in every language', () {
      // en, ms, zh. Changing any of these needs the supervisor's approval.
      const locked = <AppText, List<String>>{
        AppText.levelLow: ['low', 'rendah', '较低'],
        AppText.levelModerate: ['moderate', 'sederhana', '中等'],
        AppText.levelHigh: ['high', 'tinggi', '较高'],
        AppText.levelInconclusive: ['inconclusive', 'belum muktamad', '尚不明确'],
        AppText.reliabilityValid: ['Reliable', 'Boleh dipercayai', '可靠'],
        AppText.reliabilityCaution: ['Review needed', 'Perlu disemak', '需要复核'],
        AppText.reliabilityInvalid: ['Incomplete', 'Tidak lengkap', '不完整'],
        AppText.domainLiteracy: ['Literacy-related', 'Berkaitan literasi', '读写相关'],
        AppText.domainNumeracy: ['Numeracy-related', 'Berkaitan numerasi', '数学相关'],
        AppText.domainAttention: [
          'Attention-related task behaviour',
          'Tingkah laku tugasan berkaitan perhatian',
          '注意力相关的任务行为',
        ],
        AppText.referralGuidanceTitle: [
          'Referral guidance prompts',
          'Gesaan panduan rujukan',
          '转介指导提示',
        ],
      };
      const order = [LanguageCode.en, LanguageCode.ms, LanguageCode.zh];
      locked.forEach((key, words) {
        for (var i = 0; i < order.length; i++) {
          expect(appText(order[i], key), words[i],
              reason: '${order[i].name} ${key.name}');
        }
      });
    });

    test('every level, flag and domain maps to its locked key', () {
      expect(IndicatorLevel.values.map(levelText), [
        AppText.levelLow,
        AppText.levelModerate,
        AppText.levelHigh,
        AppText.levelInconclusive,
      ]);
      expect(ReliabilityFlag.values.map(reliabilityText), [
        AppText.reliabilityValid,
        AppText.reliabilityCaution,
        AppText.reliabilityInvalid,
      ]);
      expect(ScreeningDomain.values.map(domainText), [
        AppText.domainLiteracy,
        AppText.domainNumeracy,
        AppText.domainAttention,
      ]);
    });

    test('English uses British spelling', () {
      const american = [
        'behavior', 'color', 'counselor', 'center', 'analyze', //
        'organiz', 'recogniz', 'favorite', 'canceled', 'practiced',
      ];
      for (final key in AppText.values) {
        final text = appText(LanguageCode.en, key).toLowerCase();
        for (final word in american) {
          expect(text.contains(word), isFalse,
              reason: '${key.name}: "$word" in "$text"');
        }
      }
    });

    test('every game tells the adult to read the prompts aloud (no audio)',
        () {
      const aloud = {
        LanguageCode.en: 'aloud',
        LanguageCode.ms: 'dengan kuat',
        LanguageCode.zh: '大声',
      };
      for (final key in [
        AppText.gameInstructionsLiteracy,
        AppText.gameInstructionsNumeracy,
        AppText.gameInstructionsAttention,
        AppText.gameReadAloudBubble,
        AppText.gameReadAloudText,
      ]) {
        aloud.forEach((lang, word) {
          expect(appText(lang, key), contains(word),
              reason: '${lang.name} ${key.name}');
        });
      }
    });

    test('dates follow the language', () {
      final date = DateTime(2026, 12, 18);
      expect(formatDate(LanguageCode.en, date), '18 Dec 2026');
      expect(formatDate(LanguageCode.ms, date), '18 Dis 2026');
      expect(formatDate(LanguageCode.zh, date), '2026年12月18日');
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
