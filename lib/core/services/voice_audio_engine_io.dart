import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:record/record.dart';
import 'voice_audio_engine.dart';

class _IoVoiceAudioEngine implements VoiceAudioEngine {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<Amplitude>? _ampSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<void>? _doneSub;

  @override
  Future<bool> startRecording({void Function(double normalizedLevel)? onAmplitude}) async {
    try {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) return false;
      final path = '${Directory.systemTemp.path}/wadiq_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
        ),
        path: path,
      );
      if (onAmplitude != null) {
        await _ampSub?.cancel();
        _ampSub = _recorder
            .onAmplitudeChanged(const Duration(milliseconds: 110))
            .listen((amp) {
          final level = ((amp.current + 50.0) / 50.0).clamp(0.12, 1.0);
          onAmplitude(level);
        });
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<RecordedVoiceResult?> stopRecording() async {
    await _ampSub?.cancel();
    _ampSub = null;
    try {
      final path = await _recorder.stop();
      if (path == null || path.isEmpty) return null;
      final file = File(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      return RecordedVoiceResult(
        bytes: bytes,
        mimeType: 'audio/mp4',
        extension: 'm4a',
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> cancelRecording() async {
    await _ampSub?.cancel();
    _ampSub = null;
    try {
      await _recorder.stop();
    } catch (_) {}
  }

  @override
  Future<void> play(
    String urlOrDataUri, {
    required void Function(Duration pos) onPosition,
    required void Function(Duration dur) onDuration,
    required void Function() onComplete,
    required void Function(String err) onError,
  }) async {
    await stopPlayback();
    await _posSub?.cancel();
    await _durSub?.cancel();
    await _doneSub?.cancel();

    _posSub = _player.onPositionChanged.listen(onPosition);
    _durSub = _player.onDurationChanged.listen(onDuration);
    _doneSub = _player.onPlayerComplete.listen((_) => onComplete());

    try {
      if (urlOrDataUri.startsWith('data:audio')) {
        final comma = urlOrDataUri.indexOf(',');
        final b64 = comma != -1 ? urlOrDataUri.substring(comma + 1) : urlOrDataUri;
        await _player.play(BytesSource(base64Decode(b64)));
      } else {
        await _player.play(UrlSource(urlOrDataUri));
      }
    } catch (e) {
      onError(e.toString());
    }
  }

  @override
  Future<void> stopPlayback() async {
    try {
      await _player.stop();
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    await _ampSub?.cancel();
    await _posSub?.cancel();
    await _durSub?.cancel();
    await _doneSub?.cancel();
    try {
      await _recorder.dispose();
    } catch (_) {}
    try {
      await _player.dispose();
    } catch (_) {}
  }
}

VoiceAudioEngine createVoiceAudioEngine() => _IoVoiceAudioEngine();
