import 'package:camera/camera.dart' show XFile;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/widgets.dart' show Offset;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../data/repositories/api_repository.dart';
import '../../../data/services/camera_service.dart';
import '../../../data/services/image_codec_service.dart';
import '../../../data/services/ocr_service.dart';
import '../../history/providers/history_provider.dart';
import '../../output/providers/output_mode_provider.dart';

final cameraServiceProvider = Provider<CameraService>((ref) {
  final service = CameraService();
  ref.onDispose(service.dispose);
  return service;
});

final ocrServiceProvider = Provider<OcrService>((ref) {
  final service = OcrService()..warmUp();
  ref.onDispose(service.dispose);
  return service;
});

final imageCodecServiceProvider = Provider<ImageCodecService>((ref) {
  return ImageCodecService();
});

class ScanState {
  const ScanState({
    this.isCameraReady = false,
    this.isTorchOn = false,
    this.isProcessing = false,
    this.zoomLevel = 1.0,
    this.minZoom = 1.0,
    this.maxZoom = 1.0,
    this.errorMessage,
    this.capturedImagePath,
    this.recognizedText,
  });

  final bool isCameraReady;
  final bool isTorchOn;
  final bool isProcessing;
  final double zoomLevel;
  final double minZoom;
  final double maxZoom;
  final String? errorMessage;
  final String? capturedImagePath;
  final String? recognizedText;

  ScanState copyWith({
    bool? isCameraReady,
    bool? isTorchOn,
    bool? isProcessing,
    double? zoomLevel,
    double? minZoom,
    double? maxZoom,
    String? errorMessage,
    String? capturedImagePath,
    String? recognizedText,
  }) {
    return ScanState(
      isCameraReady: isCameraReady ?? this.isCameraReady,
      isTorchOn: isTorchOn ?? this.isTorchOn,
      isProcessing: isProcessing ?? this.isProcessing,
      zoomLevel: zoomLevel ?? this.zoomLevel,
      minZoom: minZoom ?? this.minZoom,
      maxZoom: maxZoom ?? this.maxZoom,
      errorMessage: errorMessage,
      capturedImagePath: capturedImagePath ?? this.capturedImagePath,
      recognizedText: recognizedText ?? this.recognizedText,
    );
  }
}

final scanControllerProvider =
    StateNotifierProvider<ScanController, ScanState>((ref) {
  return ScanController(
    ref.watch(cameraServiceProvider),
    ref.watch(ocrServiceProvider),
    ref.watch(apiRepositoryProvider),
    ref.watch(imageCodecServiceProvider),
    () => ref.invalidate(historyListProvider),
  );
});

class ScanController extends StateNotifier<ScanState> {
  ScanController(this._camera, this._ocr, this._api, this._imageCodec, this._onHistorySaved)
      : super(const ScanState());

  final CameraService _camera;
  final OcrService _ocr;
  final ApiRepository _api;
  final ImageCodecService _imageCodec;
  final void Function() _onHistorySaved;

  Future<void> initCamera() async {
    try {
      await _camera.initialize();
      state = state.copyWith(
        isCameraReady: true,
        zoomLevel: _camera.zoomLevel,
        minZoom: _camera.minZoom,
        maxZoom: _camera.maxZoom,
      );
    } catch (e, st) {
      debugPrint('ScanController.initCamera error: $e\n$st');
      state = state.copyWith(
        errorMessage: 'Gagal mengakses kamera. Cek izin kamera di pengaturan.',
      );
    }
  }

  /// Flashlight manual, hanya berubah saat tombol ini ditekan pengguna.
  Future<void> toggleTorch() async {
    await _camera.toggleTorch();
    state = state.copyWith(isTorchOn: _camera.isTorchOn);
  }

  /// Atur zoom sebelum foto (tombol 1x/2x/5x/10x atau pinch).
  Future<void> setZoom(double level) async {
    await _camera.setZoom(level);
    if (_camera.zoomLevel != state.zoomLevel) {
      state = state.copyWith(zoomLevel: _camera.zoomLevel);
    }
  }

  /// [point] relatif 0.0-1.0, dipanggil pas user tap layar kamera utk
  /// fokus manual ke bagian teks tertentu.
  Future<void> focusAt(Offset point) {
    return _camera.focusAndExposeAt(point);
  }

  /// Foto + OCR saja. History disimpan belakangan lewat [saveHistory],
  /// setelah user memilih Zoom atau Suara.
  ///
  /// [viewportAspect] adalah rasio lebar terhadap tinggi area pratinjau,
  /// digunakan agar OCR hanya membaca bagian yang terlihat pengguna.
  Future<void> captureAndRecognize({double? viewportAspect}) async {
    if (!state.isCameraReady || state.isProcessing) return;
    state = state.copyWith(isProcessing: true, errorMessage: null);

    late final XFile file;
    late final String text;
    try {
      file = await _camera.takePicture();
      // Foto sudah diambil, flash tidak diperlukan lagi.
      if (_camera.isTorchOn) {
        await _camera.turnTorchOff();
        state = state.copyWith(isTorchOn: false);
      }
      final focus = _camera.recentFocusPoint;
      text = await _ocr.recognizeFromFile(
        file.path,
        viewportAspect: viewportAspect,
        focusX: focus?.dx,
        focusY: focus?.dy,
      );
    } catch (e, st) {
      debugPrint('ScanController.captureAndRecognize (capture/OCR) error: $e\n$st');
      state = state.copyWith(
        isProcessing: false,
        errorMessage: 'Gagal memindai teks, coba lagi.',
      );
      return;
    }

    // Bila tidak ada teks terbaca, pengguna tetap berada di kamera untuk
    // mencoba kembali, tanpa berpindah ke halaman hasil yang kosong.
    if (text.trim().isEmpty) {
      state = state.copyWith(
        isProcessing: false,
        errorMessage: _ocr.lastHint ?? 'Teks belum terbaca. Dekatkan kamera atau pakai zoom, lalu coba lagi.',
      );
      return;
    }

    state = state.copyWith(
      isProcessing: false,
      capturedImagePath: file.path,
      recognizedText: text,
    );
  }

  /// Dipanggil pas user milih Zoom / Suara. [mode] menentukan field type di
  /// history. Gagal simpan tidak mengganggu hasil yang sudah tampil.
  Future<void> saveHistory(OutputMode mode) async {
    final path = state.capturedImagePath;
    final text = state.recognizedText;
    if (path == null || text == null) return;
    try {
      final imageBase64 = await _imageCodec.compressToBase64(path);
      await _api.addHistory(
        type: mode == OutputMode.zoom ? 'zoom' : 'tts',
        teksHasil: text,
        gambar: imageBase64,
      );
      _onHistorySaved();
      await _api.logActivity('scan');
    } catch (e, st) {
      debugPrint('ScanController.saveHistory error: $e\n$st');
    }
  }

  /// Dipanggil saat ScanPage dibuka bersihkan sisa scan sebelumnya total
  /// (copyWith tidak bisa mengosongkan field jadi null).
  void reset() {
    state = const ScanState();
  }

  /// Ambil ulang foto 
  void retake() {
    state = ScanState(
      isCameraReady: state.isCameraReady,
      isTorchOn: state.isTorchOn,
      zoomLevel: state.zoomLevel,
      minZoom: state.minZoom,
      maxZoom: state.maxZoom,
    );
  }
}