import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/game_instructions.dart';
import 'package:meekz/game_content/game_item.dart';
import 'package:meekz/models/app_enums.dart';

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
  test('every instruction has text in every language', () {
    for (final language in LanguageCode.values) {
      for (final key in InstructionKey.values) {
        expect(instructionText(language, key).trim(), isNotEmpty,
            reason: '${language.name} ${key.id}');
      }
    }
  });

  test('instruction IDs are unique, stable snake_case strings', () {
    final ids = InstructionKey.values.map((k) => k.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
    for (final id in ids) {
      expect(id, matches(RegExp(r'^[a-z][a-z0-9_]*$')));
    }
  });

  test('go/no-go instruction IDs are pinned (audio files are named after them)',
      () {
    expect(InstructionKey.goNoGoPracticeIntro.id, 'gng_practice_intro');
    expect(InstructionKey.goNoGoWellDone.id, 'gng_well_done');
    expect(InstructionKey.goNoGoMissedStar.id, 'gng_missed_star');
    expect(InstructionKey.goNoGoTappedNoGo.id, 'gng_tapped_no_go');
    expect(InstructionKey.goNoGoScoredIntro.id, 'gng_scored_intro');
    expect(InstructionKey.goNoGoFinished.id, 'gng_finished');
  });

  test('question-game instruction IDs are pinned', () {
    expect(InstructionKey.questionPracticeIntro.id, 'q_practice_intro');
    expect(InstructionKey.questionPracticeCorrect.id, 'q_practice_correct');
    expect(InstructionKey.questionPracticeTryAgain.id, 'q_practice_try_again');
    expect(InstructionKey.questionScoredIntro.id, 'q_scored_intro');
    expect(InstructionKey.questionFinished.id, 'q_finished');
  });

  test('instruction audio clip IDs combine "ins", the language and the ID', () {
    expect(instructionClipId(LanguageCode.en, InstructionKey.goNoGoWellDone),
        'ins_en_gng_well_done');
    expect(
        instructionClipId(LanguageCode.zh, InstructionKey.questionScoredIntro),
        'ins_zh_q_scored_intro');
    final ids = {
      for (final language in LanguageCode.values)
        for (final key in InstructionKey.values)
          instructionClipId(language, key),
    };
    expect(ids, hasLength(LanguageCode.values.length * InstructionKey.values.length));
  });

  test('Malay and Mandarin wording is marked DRAFT; English is not', () {
    expect(instructionReviewStatus(LanguageCode.en),
        ContentReviewStatus.reviewed);
    expect(instructionReviewStatus(LanguageCode.ms), ContentReviewStatus.draft);
    expect(instructionReviewStatus(LanguageCode.zh), ContentReviewStatus.draft);
  });

  test('Mandarin text is written in Chinese characters; en and ms are not', () {
    for (final key in InstructionKey.values) {
      expect(instructionText(LanguageCode.zh, key), contains(_cjk),
          reason: key.id);
      expect(instructionText(LanguageCode.en, key), isNot(contains(_cjk)),
          reason: key.id);
      expect(instructionText(LanguageCode.ms, key), isNot(contains(_cjk)),
          reason: key.id);
    }
  });

  test('no instruction uses diagnostic or labelling words', () {
    for (final language in LanguageCode.values) {
      for (final key in InstructionKey.values) {
        final text = instructionText(language, key).toLowerCase();
        for (final word in _forbiddenWords) {
          expect(text, isNot(contains(word)),
              reason: '${language.name} ${key.id}');
        }
      }
    }
  });

  test('the go/no-go introduction names the star, the moon and the cloud', () {
    final en = instructionText(LanguageCode.en, InstructionKey.goNoGoPracticeIntro)
        .toLowerCase();
    expect(en, allOf(contains('star'), contains('moon'), contains('cloud')));
    final ms = instructionText(LanguageCode.ms, InstructionKey.goNoGoPracticeIntro)
        .toLowerCase();
    expect(ms, allOf(contains('bintang'), contains('bulan'), contains('awan')));
    final zh =
        instructionText(LanguageCode.zh, InstructionKey.goNoGoPracticeIntro);
    expect(zh, allOf(contains('星星'), contains('月亮'), contains('云')));
  });
}
