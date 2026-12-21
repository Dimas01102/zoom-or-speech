import 'dart:async';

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
    _service.onComplete = _handleComplete;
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

  /// Potongan teks yang sedang dibacakan (bisa beda bahasa per potongan).
  List<TtsSegment> _segments = const [];
  int _segmentIndex = 0;

  int _gen = 0;

  Future<void> play(String text) async {
    _gen++;
    await _speak(text, _gen);
  }

  Future<void> _speak(String text, int gen) async {
    _lastText = text;
    _started = false;
    state = state.copyWith(isSpeaking: true);
    final normalized = text.replaceAll(RegExp(r'[ \t]+'), ' ');
    _segments = LanguageDetector.segment(
      normalized,
      defaultLanguage: _baseLanguage ?? 'id-ID',
    );
    _segmentIndex = 0;
    if (_segments.isEmpty) {
      state = state.copyWith(isSpeaking: false);
      return;
    }
    await _speakCurrentSegment(gen);
  }

  Future<void> _speakCurrentSegment(int gen) async {
    if (gen != _gen) return;
    if (_segmentIndex < 0 || _segmentIndex >= _segments.length) return;
    final segment = _segments[_segmentIndex];
    await _applyLanguage(segment.language);
    if (gen != _gen) return;
    await _service.speak(segment.text);
  }

  void _handleComplete() {
    if (!mounted || !state.isSpeaking) return;
    if (_segmentIndex + 1 < _segments.length) {
      _segmentIndex++;
      unawaited(_speakCurrentSegment(_gen));
      return;
    }
    state = state.copyWith(isSpeaking: false);
  }

  /// Diganti ke bahasa potongan saat ini bila berbeda dari bahasa mesin aktif.
  Future<void> _applyLanguage(String language) async {
    if (language == _activeLanguage) return;
    await _service.setLanguage(language);
    _activeLanguage = language;
  }

  Future<void> stop() async {
    final gen = ++_gen;
    _segments = const [];
    _segmentIndex = 0;
    await _service.stop();
    if (!mounted) return;
    if (gen == _gen) state = state.copyWith(isSpeaking: false);
  }

  /// Ulangi dari awal.
  Future<void> replay(String text) async {
    _lastText = text;
    await _restart(++_gen);
  }

  Future<void> setSpeechRate(double rate) async {
    await _service.setSpeechRate(rate);
    if (!mounted) return;
    state = state.copyWith(speechRate: rate);
  }

  /// Dipanggil dari slider kecepatan di Hasil Suara. Kalau suara sedang jalan,
  /// suara diulang dari awal dengan kecepatan baru (mesin TTS tidak bisa ganti
  /// kecepatan di tengah kalimat).
  Future<void> setSpeechRateAndApply(double rate) async {
    final gen = ++_gen;
    final wasSpeaking = state.isSpeaking;
    await _service.setSpeechRate(rate);
    if (!mounted) return;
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
      await _speak(_lastText, gen);
      await Future<void>.delayed(_startTimeout);
      if (gen != _gen || _started) return;
    }
    if (mounted && gen == _gen && !_started) {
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
