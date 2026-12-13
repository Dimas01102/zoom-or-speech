import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/tts_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../output/providers/tts_provider.dart';
import '../providers/settings_provider.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  static const _previewDelay = Duration(milliseconds: 350);
  static const _restartGap = Duration(milliseconds: 150);

  /// Pilihan kecepatan yang ditampilkan (kelipatan "x"). Nilai yang disimpan
  /// ke server dan dikirim ke mesin TTS adalah x / 2 (0.5 = normal = 1.0x).
  static const _steps = [0.25, 0.5, 1.0, 1.25, 1.5, 2.0];

  static int _indexFromRate(double rate) {
    final x = rate * 2;
    var best = 0;
    for (var i = 1; i < _steps.length; i++) {
      if ((_steps[i] - x).abs() < (_steps[best] - x).abs()) best = i;
    }
    return best;
  }

  static double _rateFromIndex(int i) => _steps[i] / 2;

  static String _label(double x) => '${x.toString().replaceAll(RegExp(r'\.0$'), '')}x';

  // Disimpan di initState supaya dispose() tidak memakai ref.
  late final TtsService _tts;
  late final ValueNotifier<double> _rate;
  Timer? _previewTimer;
  int _previewGen = 0;

  @override
  void initState() {
    super.initState();
    _tts = ref.read(ttsServiceProvider);
    _rate = ValueNotifier<double>(_indexFromRate(ref.read(settingsControllerProvider).kecepatanSuara).toDouble());
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    _previewGen++;
    _tts.stop(); // hentikan preview kalau halaman ditutup
    _rate.dispose();
    super.dispose();
  }

  // Slider digeser: pindah ke pilihan baru seketika, preview diputar setelah diam sebentar.
  void _onSliderChanged(double value) {
    final i = value.round();
    if (i.toDouble() == _rate.value) return;
    _rate.value = i.toDouble();
    _previewTimer?.cancel();
    _previewTimer = Timer(_previewDelay, () => _playPreview(_rateFromIndex(i)));
  }

  // Jari dilepas: simpan ke server sekali saja + putar preview.
  void _onSliderEnd(double value) {
    final rate = _rateFromIndex(value.round());
    _previewTimer?.cancel();
    ref.read(settingsControllerProvider.notifier).setKecepatanSuara(rate);
    _playPreview(rate);
  }

  /// Memutar kalimat contoh lewat mesin TTS bawaan perangkat ini, jadi hasilnya
  /// sesuai suara di masing-masing device.
  Future<void> _playPreview(double rate) async {
    final gen = ++_previewGen;
    debugPrint('Preview suara: rate=$rate');
    final bahasa = ref.read(settingsControllerProvider).bahasa;
    final text = ref.read(appStringsProvider).speechPreviewText;
    try {
      await _tts.stop();
      await Future<void>.delayed(_restartGap);
      if (!mounted || gen != _previewGen) return;
      await _tts.setLanguage(bahasa == 'en' ? 'en-US' : 'id-ID');
      await _tts.setSpeechRate(rate);
      if (!mounted || gen != _previewGen) return;
      await _tts.speak(text);
    } catch (e, st) {
      // Preview hanya pelengkap, kegagalan TTS tidak boleh mengganggu pengaturan.
      debugPrint('Preview suara gagal: $e\n$st');
    }
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final t = ref.read(appStringsProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.logout),
        content: Text(t.logoutConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(t.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(t.logout),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      // AuthGate otomatis balik ke LoginPage begitu authStateChanges = null.
      await ref.read(authServiceProvider).signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final setting = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final t = ref.watch(appStringsProvider);

    // Sinkronkan slider kalau setting baru selesai dimuat dari server.
    ref.listen<double>(
      settingsControllerProvider.select((s) => s.kecepatanSuara),
      (_, next) => _rate.value = _indexFromRate(next).toDouble(),
    );

    return Scaffold(
      appBar: AppBar(title: Text(t.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(t.language, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'id', label: Text(t.indonesian)),
              ButtonSegment(value: 'en', label: Text(t.english)),
            ],
            selected: {setting.bahasa},
            onSelectionChanged: (selection) => controller.setBahasa(selection.first),
          ),
          const SizedBox(height: 32),
          Text(t.speechSpeed, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 4),
          Text(t.speechSpeedDesc, style: Theme.of(context).textTheme.bodyMedium),
          ValueListenableBuilder<double>(
            valueListenable: _rate,
            builder: (context, index, _) => Column(
              children: [
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    _label(_steps[index.round()]),
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                ),
                Slider(
                  value: index,
                  min: 0,
                  max: (_steps.length - 1).toDouble(),
                  divisions: _steps.length - 1,
                  label: _label(_steps[index.round()]),
                  activeColor: AppColors.secondary,
                  onChanged: _onSliderChanged,
                  onChangeEnd: _onSliderEnd,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final x in _steps) Text(_label(x), style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.volume_up, size: 16),
              const SizedBox(width: 6),
              Expanded(child: Text(t.speechPreviewHint, style: Theme.of(context).textTheme.bodySmall)),
            ],
          ),
          const SizedBox(height: 48),
          OutlinedButton.icon(
            onPressed: () => _confirmLogout(context, ref),
            icon: const Icon(Icons.logout, color: Colors.red),
            label: Text(t.logout, style: const TextStyle(color: Colors.red)),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
              side: const BorderSide(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }
}