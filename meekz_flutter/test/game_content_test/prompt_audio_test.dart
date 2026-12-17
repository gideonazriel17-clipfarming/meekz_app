import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/services/prompt_audio.dart';

void main() {
  test('the no-op player finishes at once and never throws', () async {
    const audio = NoOpPromptAudio();
    await expectLater(audio.play('lit_en_ls1'), completes);
    await expectLater(audio.play(''), completes);
    await expectLater(audio.stop(), completes);
  });

  test('the app uses the no-op player until an audio package is approved', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(promptAudioProvider), isA<NoOpPromptAudio>());
  });

  test('a test can override the player', () {
    final fake = _RecordingAudio();
    final container = ProviderContainer(
      overrides: [promptAudioProvider.overrideWithValue(fake)],
    );
    addTearDown(container.dispose);
    container.read(promptAudioProvider).play('x');
    expect(fake.played, ['x']);
  });
}

class _RecordingAudio implements PromptAudio {
  final played = <String>[];

  @override
  Future<void> play(String clipId) async => played.add(clipId);

  @override
  Future<void> stop() async {}
}
