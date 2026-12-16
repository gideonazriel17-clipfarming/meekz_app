import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/game_item.dart';
import 'package:meekz/game_content/item_banks.dart';
import 'package:meekz/models/app_enums.dart';

/// Skill counts per bank, from the Game Content Specification (Draft v0.1).
const _literacySkills = {
  ItemSkill.letterSound: 3,
  ItemSkill.firstSound: 3,
  ItemSkill.syllableBlending: 2,
  ItemSkill.wordPicture: 2,
};

const _numeracySkills = {
  ItemSkill.numberRecognition: 2,
  ItemSkill.counting: 2,
  ItemSkill.symbolicComparison: 2,
  ItemSkill.dotComparison: 2,
  ItemSkill.sequence: 1,
  ItemSkill.arithmetic: 1,
};

const _questionDomains = [ScreeningDomain.literacy, ScreeningDomain.numeracy];

/// Diagnostic or labelling words that must never appear in child-facing
/// content (AGENTS.md Hard Rule 4, plus the condition names).
const _forbiddenWords = [
  'diagnos',
  'disorder',
  'dyslexia',
  'dyscalculia',
  'adhd',
  'disability',
  'disleksia',
  'diskalkulia',
  '诊断',
  '障碍',
];

final _cjk = RegExp(r'[一-鿿]');

void main() {
  test('there is a bank for every language and question domain', () {
    for (final language in LanguageCode.values) {
      for (final domain in _questionDomains) {
        final bank = itemBankFor(language, domain);
        expect(bank.language, language);
        expect(bank.domain, domain);
      }
    }
    expect(allItemBanks, hasLength(LanguageCode.values.length * 2));
  });

  test('the attention-related domain has no item bank (it uses go/no-go)', () {
    expect(
      () => itemBankFor(LanguageCode.en, ScreeningDomain.attention),
      throwsArgumentError,
    );
  });

  test('English is reviewed; Malay and Mandarin are clearly marked DRAFT', () {
    for (final bank in allItemBanks) {
      if (bank.language == LanguageCode.en) {
        expect(bank.isDraft, isFalse, reason: '${bank.domain}');
      } else {
        expect(bank.isDraft, isTrue, reason: '${bank.language} ${bank.domain}');
        expect(bank.reviewNote, contains('DRAFT'));
      }
    }
    final zhLiteracy = itemBankFor(LanguageCode.zh, ScreeningDomain.literacy);
    expect(zhLiteracy.reviewNote, contains('Chinese-language teacher'));
  });

  for (final language in LanguageCode.values) {
    for (final domain in _questionDomains) {
      group('${language.name} ${domain.name}', () {
        final bank = itemBankFor(language, domain);
        final all = [...bank.practiceItems, ...bank.scoredItems];

        test('has 2 practice items, 10 scored items and 3 repeated items', () {
          expect(bank.practiceItems, hasLength(2));
          expect(bank.scoredItems, hasLength(10));
          expect(bank.repeatedItemIds, hasLength(3));
          expect(bank.repeatedItemIds.toSet(), hasLength(3));
        });

        test('scored skills match the specification', () {
          final expected =
              domain == ScreeningDomain.literacy ? _literacySkills : _numeracySkills;
          final counts = <ItemSkill, int>{};
          for (final item in bank.scoredItems) {
            counts[item.skill] = (counts[item.skill] ?? 0) + 1;
          }
          expect(counts, expected);
          for (final item in bank.practiceItems) {
            expect(expected.keys, contains(item.skill));
          }
        });

        test('repeated items are scored items', () {
          final scoredIds = bank.scoredItems.map((i) => i.id).toSet();
          for (final id in bank.repeatedItemIds) {
            expect(scoredIds, contains(id));
          }
        });

        test('IDs carry the domain and language prefix', () {
          final prefix =
              '${domain == ScreeningDomain.literacy ? 'lit' : 'num'}_${language.name}_';
          for (final item in all) {
            expect(item.id, startsWith(prefix));
            expect(item.id, matches(RegExp(r'^[a-z]+_[a-z]{2}_[a-z0-9]+$')));
          }
        });

        test('every item is well formed', () {
          for (final item in all) {
            expect(item.prompt.trim(), isNotEmpty, reason: item.id);
            expect(item.visual.trim(), isNotEmpty, reason: item.id);
            expect(item.options.length, inInclusiveRange(2, 4), reason: item.id);
            expect(item.options.toSet(), hasLength(item.options.length),
                reason: '${item.id} has duplicate options');
            expect(item.options, contains(item.correctOption), reason: item.id);
            for (final option in item.options) {
              expect(option.trim(), isNotEmpty, reason: item.id);
            }
          }
        });

        test('wording contains no diagnostic or labelling terms', () {
          for (final item in all) {
            final text = [item.prompt, item.visual, ...item.options]
                .join(' ')
                .toLowerCase();
            for (final word in _forbiddenWords) {
              expect(text, isNot(contains(word)), reason: item.id);
            }
          }
        });

        if (language == LanguageCode.zh) {
          test('prompts are written in Chinese', () {
            for (final item in all) {
              expect(_cjk.hasMatch(item.prompt), isTrue, reason: item.id);
            }
          });
        } else {
          test('prompts are not written in Chinese', () {
            for (final item in all) {
              expect(_cjk.hasMatch(item.prompt), isFalse, reason: item.id);
            }
          });
        }
      });
    }
  }

  test('item IDs are unique across every bank', () {
    final ids = [
      for (final bank in allItemBanks)
        for (final item in [...bank.practiceItems, ...bank.scoredItems]) item.id,
    ];
    expect(ids.toSet(), hasLength(ids.length));
  });

  test('the three languages run the same skills in the same order', () {
    for (final domain in _questionDomains) {
      final reference = itemBankFor(LanguageCode.en, domain)
          .scoredItems
          .map((i) => i.skill)
          .toList();
      for (final language in [LanguageCode.ms, LanguageCode.zh]) {
        expect(
          itemBankFor(language, domain).scoredItems.map((i) => i.skill).toList(),
          reference,
          reason: '${language.name} ${domain.name}',
        );
      }
    }
  });

  test('numeracy answers agree across languages (only the wording differs)', () {
    final en = itemBankFor(LanguageCode.en, ScreeningDomain.numeracy);
    for (final language in [LanguageCode.ms, LanguageCode.zh]) {
      final other = itemBankFor(language, ScreeningDomain.numeracy);
      for (var i = 0; i < en.scoredItems.length; i++) {
        final a = en.scoredItems[i];
        final b = other.scoredItems[i];
        if (a.skill == ItemSkill.dotComparison) {
          // Left/right labels are translated; the position must agree.
          expect(b.options.indexOf(b.correctOption),
              a.options.indexOf(a.correctOption),
              reason: b.id);
        } else {
          expect(b.correctOption, a.correctOption, reason: b.id);
          expect(b.options, a.options, reason: b.id);
        }
      }
    }
  });
}
