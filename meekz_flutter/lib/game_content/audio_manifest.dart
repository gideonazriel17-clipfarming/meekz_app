import '../models/app_enums.dart';
import 'game_instructions.dart';
import 'game_item.dart';
import 'item_banks.dart';
import 'tap_banks.dart';

/// The list of every audio clip the games can ask `PromptAudio` to play,
/// ready for generating synthetic-voice files (approved audio option B).
///
/// Clip IDs are the IDs the game screen requests: an item prompt uses its
/// item ID (for example `lit_en_ls1`), an instruction uses
/// [instructionClipId] (for example `ins_en_q_scored_intro`). Each clip's
/// file is `<language>/<clip ID>.mp3`. Never rename an ID once audio exists.
///
/// The manifest is built from the item banks and the instruction table, so
/// it cannot drift from the game content. Malay and Mandarin clips are
/// DRAFT until their wording has been checked by a native speaker.
enum AudioClipKind {
  itemPrompt,

  /// A tap-target game prompt. Trials with identical wording share one
  /// clip (TapItem.promptClipId), so it is listed once.
  tapPrompt,
  instruction,
}

class AudioClip {
  const AudioClip({
    required this.id,
    required this.language,
    required this.kind,
    required this.text,
    required this.fileName,
    required this.reviewStatus,
    required this.voiceNote,
  });

  final String id;
  final LanguageCode language;
  final AudioClipKind kind;

  /// Exactly the text shown on screen.
  final String text;

  /// Relative path of the audio file, for example `en/lit_en_ls1.mp3`.
  final String fileName;
  final ContentReviewStatus reviewStatus;

  /// Advice for whoever generates or checks the audio (empty if none).
  final String voiceNote;
}

const String audioFileExtension = 'mp3';

/// Builds the manifest: item prompts (practice and scored, bank by bank),
/// tap-target prompts (each shared clip once), then the instructions for
/// each language.
List<AudioClip> buildAudioManifest() {
  final tapClips = <String>{};
  return [
    for (final bank in allItemBanks)
      for (final item in [...bank.practiceItems, ...bank.scoredItems])
        _clip(
          id: item.id,
          language: bank.language,
          kind: AudioClipKind.itemPrompt,
          text: item.prompt,
          reviewStatus: bank.reviewStatus,
        ),
    for (final bank in allTapRoundBanks)
      for (final item in [...bank.practiceItems, ...bank.scoredItems])
        if (tapClips.add(item.promptClipId))
          _clip(
            id: item.promptClipId,
            language: bank.language,
            kind: AudioClipKind.tapPrompt,
            text: item.prompt,
            reviewStatus: bank.reviewStatus,
          ),
    for (final language in LanguageCode.values)
      for (final key in InstructionKey.values)
        _clip(
          id: instructionClipId(language, key),
          language: language,
          kind: AudioClipKind.instruction,
          text: instructionText(language, key),
          reviewStatus: instructionReviewStatus(language),
        ),
  ];
}

AudioClip _clip({
  required String id,
  required LanguageCode language,
  required AudioClipKind kind,
  required String text,
  required ContentReviewStatus reviewStatus,
}) {
  return AudioClip(
    id: id,
    language: language,
    kind: kind,
    text: text,
    fileName: '${language.name}/$id.$audioFileExtension',
    reviewStatus: reviewStatus,
    voiceNote: _voiceNote(text),
  );
}

final RegExp _soundNotation = RegExp(r'/[^/\s]+/');

String _voiceNote(String text) {
  final notes = <String>[];
  final sound = _soundNotation.firstMatch(text);
  if (sound != null) {
    notes.add('Contains sound notation ${sound.group(0)}: say the sound '
        'itself, not "slash" or the letter name. A synthetic voice may need '
        'phoneme markup (SSML) or a recorded clip; check by ear.');
  }
  if (text.contains('"')) {
    notes.add('Contains a quoted syllable or word: say it clearly as a '
        'syllable, with no change of voice for the quotation marks.');
  }
  return notes.join(' ');
}

/// The manifest as CSV (UTF-8, comma-separated, RFC 4180 quoting), with the
/// columns id, language, kind, review, file, text, voice_note.
String audioManifestCsv(List<AudioClip> clips) {
  final buffer = StringBuffer('id,language,kind,review,file,text,voice_note\n');
  for (final c in clips) {
    buffer.writeln([
      c.id,
      c.language.name,
      c.kind.name,
      c.reviewStatus.name,
      c.fileName,
      c.text,
      c.voiceNote,
    ].map(csvField).join(','));
  }
  return buffer.toString();
}

/// One CSV field, quoted when it contains a comma, a quote or a line break.
String csvField(String value) {
  if (value.contains(RegExp(r'[",\r\n]'))) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}
