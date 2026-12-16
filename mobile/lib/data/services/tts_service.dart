import 'package:flutter_tts/flutter_tts.dart';

/// (mode Suara) pakai Android TTS Engine native, on-device.
class TtsService {
  TtsService({FlutterTts? tts}) : _tts = tts ?? FlutterTts() {
    _tts.setCompletionHandler(() => _onComplete?.call());
    _tts.setStartHandler(() => _onStart?.call());
  }

  final FlutterTts _tts;
  void Function()? _onComplete;
  void Function()? _onStart;

  set onComplete(void Function() callback) => _onComplete = callback;

  /// Dipanggil saat mesin suara benar benar mulai bicara.
  set onStart(void Function() callback) => _onStart = callback;

  Future<void> setLanguage(String languageCode) => _tts.setLanguage(languageCode);

  /// [rate] 0.0 - 1.0, sinkron dengan kecepatan_suara di user_setting
  Future<void> setSpeechRate(double rate) => _tts.setSpeechRate(rate);

  Future<void> speak(String text) => _tts.speak(text);

  Future<void> pause() => _tts.pause();

  Future<void> stop() => _tts.stop();

  Future<void> dispose() => _tts.stop();
}