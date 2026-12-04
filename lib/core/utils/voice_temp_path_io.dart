import 'dart:io';

Future<String> getVoiceRecordingPathImpl(String extension) async {
  final dir = Directory.systemTemp;
  return '${dir.path}/wadiq_voice_${DateTime.now().millisecondsSinceEpoch}.$extension';
}
