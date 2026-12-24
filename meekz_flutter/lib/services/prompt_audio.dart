import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Plays the spoken audio for game prompts and instructions.
///
/// The games call this interface only, so a real player can be plugged in
/// later (approved approach: pre-generated synthetic voice files) without
/// changing the game code and without adding a package now.
///
/// Clip IDs: an item prompt uses its item ID (for example `lit_en_ls1`); an
/// instruction uses `instructionClipId` (for example `ins_en_q_scored_intro`).
abstract interface class PromptAudio {
  /// Plays [clipId]. The future completes when playback has finished, or at
  /// once if the clip cannot be played. It must never throw: a missing or
  /// broken clip must not stop a screening session.
  Future<void> play(String clipId);

  /// Stops any clip that is playing. Never throws.
  Future<void> stop();
}

/// The player used until an audio package is approved: plays nothing and
/// finishes at once, so the games behave as text-only.
class NoOpPromptAudio implements PromptAudio {
  const NoOpPromptAudio();

  @override
  Future<void> play(String clipId) => Future<void>.value();

  @override
  Future<void> stop() => Future<void>.value();
}

final promptAudioProvider =
    Provider<PromptAudio>((ref) => const NoOpPromptAudio());
