// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';
import 'voice_audio_engine.dart';

class _WebVoiceAudioEngine implements VoiceAudioEngine {
  html.MediaStream? _stream;
  html.MediaRecorder? _recorder;
  final List<html.Blob> _chunks = [];
  String _mimeType = 'audio/webm';
  Timer? _ampTimer;
  html.AudioElement? _audioEl;

  @override
  Future<bool> startRecording({void Function(double normalizedLevel)? onAmplitude}) async {
    try {
      final mediaDevices = html.window.navigator.mediaDevices;
      if (mediaDevices == null) return false;
      _stream = await mediaDevices.getUserMedia({'audio': true});
      _chunks.clear();

      String selectedMime = 'audio/webm';
      try {
        if (html.MediaRecorder.isTypeSupported('audio/ogg;codecs=opus')) {
          selectedMime = 'audio/ogg';
        } else if (html.MediaRecorder.isTypeSupported('audio/webm;codecs=opus')) {
          selectedMime = 'audio/webm';
        }
      } catch (_) {}
      _mimeType = selectedMime;

      try {
        _recorder = html.MediaRecorder(_stream!, {'mimeType': selectedMime});
      } catch (_) {
        _recorder = html.MediaRecorder(_stream!);
      }

      _recorder!.addEventListener('dataavailable', (html.Event event) {
        try {
          final dynamic blob = (event as html.BlobEvent).data;
          if (blob is html.Blob && blob.size > 0) {
            _chunks.add(blob);
          }
        } catch (_) {}
      });

      _recorder!.start(150);

      // Gentle reactive metering pulse while recording
      if (onAmplitude != null) {
        int tick = 0;
        _ampTimer?.cancel();
        _ampTimer = Timer.periodic(const Duration(milliseconds: 120), (_) {
          tick++;
          final level = 0.25 + ((tick % 5) * 0.14);
          onAmplitude(level.clamp(0.15, 0.95));
        });
      }
      return true;
    } catch (_) {
      await cancelRecording();
      return false;
    }
  }

  void _stopTracks() {
    _ampTimer?.cancel();
    _ampTimer = null;
    try {
      for (final track in _stream?.getTracks() ?? <html.MediaStreamTrack>[]) {
        track.stop();
      }
    } catch (_) {}
    _stream = null;
  }

  @override
  Future<RecordedVoiceResult?> stopRecording() async {
    _ampTimer?.cancel();
    _ampTimer = null;
    final recorder = _recorder;
    if (recorder == null) {
      _stopTracks();
      return null;
    }

    final completer = Completer<RecordedVoiceResult?>();
    recorder.addEventListener('stop', (html.Event _) async {
      _stopTracks();
      try {
        if (_chunks.isEmpty) {
          if (!completer.isCompleted) completer.complete(null);
          return;
        }
        final fullBlob = html.Blob(_chunks, _mimeType);
        final reader = html.FileReader();
        reader.onLoadEnd.listen((_) {
          try {
            final res = reader.result;
            Uint8List? bytes;
            if (res is ByteBuffer) {
              bytes = res.asUint8List();
            } else if (res is Uint8List) {
              bytes = res;
            }
            if (bytes != null && bytes.isNotEmpty) {
              final ext = _mimeType.contains('ogg') ? 'ogg' : 'webm';
              if (!completer.isCompleted) {
                completer.complete(RecordedVoiceResult(
                  bytes: bytes,
                  mimeType: _mimeType,
                  extension: ext,
                ));
              }
            } else if (!completer.isCompleted) {
              completer.complete(null);
            }
          } catch (_) {
            if (!completer.isCompleted) completer.complete(null);
          }
        });
        reader.readAsArrayBuffer(fullBlob);
      } catch (_) {
        if (!completer.isCompleted) completer.complete(null);
      }
    });

    try {
      if (recorder.state == 'recording') {
        recorder.stop();
      } else {
        _stopTracks();
        if (!completer.isCompleted) completer.complete(null);
      }
    } catch (_) {
      _stopTracks();
      if (!completer.isCompleted) completer.complete(null);
    }

    _recorder = null;
    return completer.future.timeout(const Duration(seconds: 5), onTimeout: () => null);
  }

  @override
  Future<void> cancelRecording() async {
    _ampTimer?.cancel();
    _ampTimer = null;
    try {
      if (_recorder?.state == 'recording') {
        _recorder?.stop();
      }
    } catch (_) {}
    _recorder = null;
    _chunks.clear();
    _stopTracks();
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
    try {
      final audio = html.AudioElement(urlOrDataUri);
      audio.crossOrigin = 'anonymous';
      _audioEl = audio;

      audio.onLoadedMetadata.listen((_) {
        final durSec = audio.duration;
        if (!durSec.isNaN && durSec.isFinite && durSec > 0) {
          onDuration(Duration(milliseconds: (durSec * 1000).round()));
        }
      });
      audio.onTimeUpdate.listen((_) {
        final posSec = audio.currentTime;
        if (!posSec.isNaN && posSec.isFinite) {
          onPosition(Duration(milliseconds: (posSec * 1000).round()));
        }
      });
      audio.onEnded.listen((_) => onComplete());
      audio.onError.listen((_) => onError('تعذر تحميل أو تشغيل الملف الصوتي'));

      await audio.play();
    } catch (e) {
      onError(e.toString());
    }
  }

  @override
  Future<void> stopPlayback() async {
    try {
      _audioEl?.pause();
      _audioEl?.src = '';
    } catch (_) {}
    _audioEl = null;
  }

  @override
  Future<void> dispose() async {
    await cancelRecording();
    await stopPlayback();
  }
}

VoiceAudioEngine createVoiceAudioEngine() => _WebVoiceAudioEngine();
