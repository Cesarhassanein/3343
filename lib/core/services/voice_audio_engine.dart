import 'dart:typed_data';

import 'voice_audio_engine_stub.dart'
    if (dart.library.html) 'voice_audio_engine_web.dart'
    if (dart.library.io) 'voice_audio_engine_io.dart';

class RecordedVoiceResult {
  final Uint8List bytes;
  final String mimeType;
  final String extension;

  const RecordedVoiceResult({
    required this.bytes,
    required this.mimeType,
    required this.extension,
  });
}

abstract class VoiceAudioEngine {
  factory VoiceAudioEngine() => createVoiceAudioEngine();

  Future<bool> startRecording({void Function(double normalizedLevel)? onAmplitude});
  Future<RecordedVoiceResult?> stopRecording();
  Future<void> cancelRecording();

  Future<void> play(
    String urlOrDataUri, {
    required void Function(Duration pos) onPosition,
    required void Function(Duration dur) onDuration,
    required void Function() onComplete,
    required void Function(String err) onError,
  });
  Future<void> stopPlayback();
  Future<void> dispose();
}
