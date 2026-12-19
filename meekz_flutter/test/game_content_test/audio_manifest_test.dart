import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/game_content/audio_manifest.dart';
import 'package:meekz/game_content/game_instructions.dart';
import 'package:meekz/game_content/game_item.dart';
import 'package:meekz/game_content/item_banks.dart';
import 'package:meekz/game_content/tap_banks.dart';
import 'package:meekz/models/app_enums.dart';

void main() {
  final manifest = buildAudioManifest();
  final byId = {for (final c in manifest) c.id: c};

  test('every item prompt in every bank has exactly one clip', () {
    var items = 0;
    for (final bank in allItemBanks) {
      for (final item in [...bank.practiceItems, ...bank.scoredItems]) {
        items++;
        final clip = byId[item.id];
        expect(clip, isNotNull, reason: item.id);
        expect(clip!.text, item.prompt);
        expect(clip.kind, AudioClipKind.itemPrompt);
        expect(clip.language, bank.language);
        expect(clip.reviewStatus, bank.reviewStatus);
      }
    }
    expect(manifest.where((c) => c.kind == AudioClipKind.itemPrompt),
        hasLength(items));
  });

  test('every tap-target prompt has exactly one clip; a shared prompt '
      '(for example "Which side has more dots?") has one clip for all trials',
      () {
    final clipIds = <String>{};
    for (final bank in allTapRoundBanks) {
      for (final item in [...bank.practiceItems, ...bank.scoredItems]) {
        clipIds.add(item.promptClipId);
        final clip = byId[item.promptClipId];
        expect(clip, isNotNull, reason: item.id);
        expect(clip!.text, item.prompt);
        expect(clip.kind, AudioClipKind.tapPrompt);
        expect(clip.language, bank.language);
        expect(clip.reviewStatus, bank.reviewStatus);
      }
    }
    expect(manifest.where((c) => c.kind == AudioClipKind.tapPrompt),
        hasLength(clipIds.length));
    expect(byId['more_en_dots']!.text, 'Which side has more dots? Tap it quickly.');
  });

  test('every instruction in every language has exactly one clip', () {
    for (final language in LanguageCode.values) {
      for (final key in InstructionKey.values) {
        final clip = byId[instructionClipId(language, key)];
        expect(clip, isNotNull, reason: '${language.name} ${key.id}');
        expect(clip!.text, instructionText(language, key));
        expect(clip.kind, AudioClipKind.instruction);
        expect(clip.language, language);
        expect(clip.reviewStatus, instructionReviewStatus(language));
      }
    }
    expect(manifest.where((c) => c.kind == AudioClipKind.instruction),
        hasLength(LanguageCode.values.length * InstructionKey.values.length));
  });

  test('clip IDs and file names are unique and file-system safe', () {
    expect(byId, hasLength(manifest.length));
    final files = manifest.map((c) => c.fileName).toSet();
    expect(files, hasLength(manifest.length));
    for (final c in manifest) {
      expect(c.fileName, matches(RegExp(r'^(en|ms|zh)/[a-z0-9_]+\.mp3$')));
      expect(c.fileName, '${c.language.name}/${c.id}.mp3');
    }
  });

  test('file names are pinned (generated audio will be named after them)', () {
    expect(byId['lit_en_ls1']!.fileName, 'en/lit_en_ls1.mp3');
    expect(byId['ins_zh_gng_practice_intro']!.fileName,
        'zh/ins_zh_gng_practice_intro.mp3');
  });

  test('Malay and Mandarin clips are marked DRAFT', () {
    for (final c in manifest) {
      expect(c.reviewStatus == ContentReviewStatus.draft,
          c.language != LanguageCode.en,
          reason: c.id);
    }
  });

  test('prompts with sound notation such as /m/ carry a voice note', () {
    final notated = manifest.where((c) => RegExp(r'/[^/\s]+/').hasMatch(c.text));
    expect(notated, isNotEmpty);
    for (final c in notated) {
      expect(c.voiceNote, contains('sound'), reason: c.id);
    }
    final plain = manifest.where((c) => !RegExp(r'/[^/\s]+/').hasMatch(c.text) &&
        !c.text.contains('"'));
    for (final c in plain) {
      expect(c.voiceNote, isEmpty, reason: c.id);
    }
  });

  test('quoted syllables carry a voice note too', () {
    final quoted = manifest.where((c) => c.text.contains('"')).toList();
    expect(quoted, isNotEmpty);
    for (final c in quoted) {
      expect(c.voiceNote, isNotEmpty, reason: c.id);
    }
  });

  group('CSV export', () {
    final csv = audioManifestCsv(manifest);
    final lines = csv.trimRight().split('\n');

    test('has a header and one row per clip', () {
      expect(lines.first, 'id,language,kind,review,file,text,voice_note');
      expect(lines, hasLength(manifest.length + 1));
    });

    test('quotes fields that contain commas or quotes', () {
      expect(
        csvField('Perkataan manakah bermula dengan suku kata "ba"?'),
        '"Perkataan manakah bermula dengan suku kata ""ba""?"',
      );
      expect(csvField('a, b'), '"a, b"');
      expect(csvField('plain'), 'plain');
    });

    test('rows follow the manifest order', () {
      expect(lines[1], startsWith('${manifest.first.id},'));
      expect(lines.last, startsWith('${manifest.last.id},'));
    });
  });
}
