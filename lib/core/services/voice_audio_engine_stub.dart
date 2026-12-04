import 'voice_audio_engine.dart';

class _StubVoiceAudioEngine implements VoiceAudioEngine {
  @override
  Future<bool> startRecording({void Function(double normalizedLevel)? onAmplitude}) async => false;

  @override
  Future<RecordedVoiceResult?> stopRecording() async => null;

  @override
  Future<void> cancelRecording() async {}

  @override
  Future<void> play(
    String urlOrDataUri, {
    required void Function(Duration pos) onPosition,
    required void Function(Duration dur) onDuration,
    required void Function() onComplete,
    required void Function(String err) onError,
  }) async {
    onError('التشغيل الصوتي غير مدعوم على هذه المنصة');
  }

  @override
  Future<void> stopPlayback() async {}

  @override
  Future<void> dispose() async {}
}

VoiceAudioEngine createVoiceAudioEngine() => _StubVoiceAudioEngine();
