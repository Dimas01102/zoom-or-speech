import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../settings/providers/settings_provider.dart';
import '../../../data/repositories/api_repository.dart';
import '../providers/tts_provider.dart';
import '../widgets/result_body.dart';
import 'zoom_result_page.dart';

/// Mode suara Foto + teks
/// play/stop, dan kecepatan suara (flutter_tts).
class TtsResultPage extends ConsumerStatefulWidget {
  const TtsResultPage({
    super.key,
    required this.recognizedText,
    this.capturedImagePath,
    this.imageBase64,
  });

  final String recognizedText;
  final String? capturedImagePath;
  final String? imageBase64;

  @override
  ConsumerState<TtsResultPage> createState() => _TtsResultPageState();
}

class _TtsResultPageState extends ConsumerState<TtsResultPage> with WidgetsBindingObserver {
  // Disimpan sekali di initState supaya dispose() tidak perlu memakai ref.
  late final TtsController _tts;

  @override
  void initState() {
    super.initState();
    _tts = ref.read(ttsControllerProvider.notifier);
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() async {
      final setting = ref.read(settingsControllerProvider);
      final controller = _tts;
      await controller.setLanguageFromBahasa(setting.bahasa);
      await controller.setSpeechRate(setting.kecepatanSuara);
      if (!mounted) return;
      await controller.play(widget.recognizedText);

      // Catat aktivitas 'tts' supaya admin bisa menilai status flutter_tts.
      // Kegagalan logging tidak boleh mengganggu pemutaran suara.
      if (!mounted) return;
      try {
        await ref.read(apiRepositoryProvider).logActivity('tts');
      } catch (_) {}
    });
  }

  void _switchToZoom() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ZoomResultPage(
          recognizedText: widget.recognizedText,
          capturedImagePath: widget.capturedImagePath,
          imageBase64: widget.imageBase64,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Hanya pantau isSpeaking supaya halaman tidak rebuild tiap kecepatan berubah.
    final isSpeaking = ref.watch(ttsControllerProvider.select((s) => s.isSpeaking));
    final t = ref.watch(appStringsProvider);
    final controller = ref.read(ttsControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Hasil Suara')),
      body: Column(
        children: [
          Expanded(
            child: ResultBody(
              recognizedText: widget.recognizedText,
              capturedImagePath: widget.capturedImagePath,
              imageBase64: widget.imageBase64,
              imageFlex: 2,
              textFlex: 3,
            ),
          ),
          ResultControlBar(
            children: [
              ResultIconButton(
                icon: Icons.zoom_in,
                tooltip: 'Pindah ke Zoom',
                label: t.zoom,
                size: 56,
                onPressed: _switchToZoom,
              ),
              ResultIconButton(
                icon: isSpeaking ? Icons.stop : Icons.play_arrow,
                tooltip: isSpeaking ? 'Berhenti' : 'Putar',
                label: isSpeaking ? t.stopLabel : t.playLabel,
                size: 72,
                filled: true,
                onPressed: () => isSpeaking
                    ? controller.stop()
                    : controller.play(widget.recognizedText),
              ),
              ResultIconButton(
                icon: Icons.speed,
                tooltip: 'Kecepatan suara',
                label: t.speedLabel,
                size: 56,
                onPressed: () => _showSpeedPicker(context, controller),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Aplikasi ditinggalkan (Home, pindah app, layar mati) suara dihentikan.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _tts.stop();
    }
  }

  /// Keluar dari halaman hasil suara suara otomatis berhenti.
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tts.stop();
    super.dispose();
  }

  void _showSpeedPicker(BuildContext context, TtsController controller) {
    final current = ref.read(ttsControllerProvider).speechRate;
    showModalBottomSheet(
      context: context,
      builder: (_) => _SpeedSheet(
        initialRate: current,
        onApply: controller.setSpeechRateAndApply,
      ),
    );
  }
}

/// Lembar pengatur kecepatan suara. Posisi slider disimpan di ValueNotifier
/// sehingga saat digeser hanya slider dan angkanya yang digambar ulang (halus,
/// tidak ada rebuild halaman maupun panggilan ke mesin suara di tiap geseran).
/// Kecepatan baru diterapkan setelah slider diam sebentar atau jari dilepas.
class _SpeedSheet extends StatefulWidget {
  const _SpeedSheet({required this.initialRate, required this.onApply});

  final double initialRate;
  final ValueChanged<double> onApply;

  @override
  State<_SpeedSheet> createState() => _SpeedSheetState();
}

class _SpeedSheetState extends State<_SpeedSheet> {
  static const _min = 0.25;
  static const _max = 1.0;
  static const _applyDelay = Duration(milliseconds: 250);

  late final ValueNotifier<double> _rate;
  late double _lastApplied;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    final start = widget.initialRate.clamp(_min, _max).toDouble();
    _rate = ValueNotifier<double>(start);
    _lastApplied = start;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _rate.dispose();
    super.dispose();
  }

  void _onChanged(double value) {
    _rate.value = value;
    _debounce?.cancel();
    _debounce = Timer(_applyDelay, () => _apply(value));
  }

  void _onChangeEnd(double value) {
    _debounce?.cancel();
    _apply(value);
  }

  void _apply(double value) {
    if (value == _lastApplied) return;
    _lastApplied = value;
    widget.onApply(value);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Kecepatan Suara', style: TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            ValueListenableBuilder<double>(
              valueListenable: _rate,
              builder: (context, rate, child) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 0.5 = kecepatan normal mesin suara Android, jadi dikali 2.
                    Text(
                      '${(rate * 2).toStringAsFixed(1)}x',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                    ),
                    Slider(
                      value: rate,
                      min: _min,
                      max: _max,
                      onChanged: _onChanged,
                      onChangeEnd: _onChangeEnd,
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}