import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../data/services/language_detector.dart';
import '../../../data/services/tts_service.dart';

final ttsServiceProvider = Provider<TtsService>((ref) {
  final service = TtsService();
  ref.onDispose(service.dispose);
  return service;
});

class TtsPlaybackState {
  const TtsPlaybackState({this.isSpeaking = false, this.speechRate = 0.5});
  final bool isSpeaking;
  final double speechRate;

  TtsPlaybackState copyWith({bool? isSpeaking, double? speechRate}) {
    return TtsPlaybackState(
      isSpeaking: isSpeaking ?? this.isSpeaking,
      speechRate: speechRate ?? this.speechRate,
    );
  }
}

final ttsControllerProvider =
    StateNotifierProvider<TtsController, TtsPlaybackState>((ref) {
  return TtsController(ref.watch(ttsServiceProvider));
});

class TtsController extends StateNotifier<TtsPlaybackState> {
  TtsController(this._service) : super(const TtsPlaybackState()) {
    _service.onStart = () => _started = true;
    _service.onComplete = () => state = state.copyWith(isSpeaking: false);
    _service.setSpeechRate(state.speechRate);
  }

  /// Jeda antara stop dan speak saat restart. Tanpa jeda, sebagian mesin TTS
  /// Android mengabaikan speak yang datang tepat setelah stop (suara diam).
  static const _restartGap = Duration(milliseconds: 180);

  /// Batas tunggu sampai mesin benar-benar mulai bicara sebelum dicoba ulang.
  static const _startTimeout = Duration(milliseconds: 700);

  final TtsService _service;

  /// Bahasa pilihan pengguna dan bahasa yang sedang aktif pada mesin TTS.
  String? _baseLanguage;
  String? _activeLanguage;
  String _lastText = '';
  bool _started = false;

  int _gen = 0;

  Future<void> play(String text) async {
    _gen++;
    await _speak(text);
  }

  Future<void> _speak(String text) async {
    _lastText = text;
    _started = false;
    state = state.copyWith(isSpeaking: true);
    await _applyLanguageFor(text);
    await _service.speak(text.replaceAll(RegExp(r'[ \t]+'), ' '));
  }

  /// Suara mengikuti bahasa teks bila terdeteksi dengan yakin (Indonesia atau
  /// Inggris) bila tidak, dipakai bahasa pilihan pengguna.
  Future<void> _applyLanguageFor(String text) async {
    final target = LanguageDetector.detect(text) ?? _baseLanguage;
    if (target == null || target == _activeLanguage) return;
    await _service.setLanguage(target);
    _activeLanguage = target;
  }

  Future<void> stop() async {
    final gen = ++_gen;
    await _service.stop();
    if (gen == _gen) state = state.copyWith(isSpeaking: false);
  }

  /// Ulangi dari awal.
  Future<void> replay(String text) async {
    _lastText = text;
    await _restart(++_gen);
  }

  Future<void> setSpeechRate(double rate) async {
    await _service.setSpeechRate(rate);
    state = state.copyWith(speechRate: rate);
  }

  /// Dipanggil dari slider kecepatan di Hasil Suara. Kalau suara sedang jalan,
  /// suara diulang dari awal dengan kecepatan baru (mesin TTS tidak bisa ganti
  /// kecepatan di tengah kalimat).
  Future<void> setSpeechRateAndApply(double rate) async {
    final gen = ++_gen;
    final wasSpeaking = state.isSpeaking;
    await _service.setSpeechRate(rate);
    state = state.copyWith(speechRate: rate);
    if (gen != _gen) return; 
    if (wasSpeaking && _lastText.isNotEmpty) await _restart(gen);
  }

  /// Stop, jeda singkat, lalu bicara lagi. Kalau mesin belum mulai bicara
  /// setelah [_startTimeout], dicoba satu kali lagi.
  Future<void> _restart(int gen) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      await _service.stop();
      await Future<void>.delayed(_restartGap);
      if (gen != _gen) return;
      await _speak(_lastText);
      await Future<void>.delayed(_startTimeout);
      if (gen != _gen || _started) return;
    }
    if (gen == _gen && !_started) {
      state = state.copyWith(isSpeaking: false);
    }
  }

  /// [bahasa] = 'id' atau 'en' dari user_setting 
  Future<void> setLanguageFromBahasa(String bahasa) {
    final code = bahasa == 'en' ? 'en-US' : 'id-ID';
    _baseLanguage = code;
    _activeLanguage = code;
    return _service.setLanguage(code);
  }
}