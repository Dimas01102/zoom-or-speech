import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart' show Offset;

class CameraService {
  CameraController? _controller;
  bool _isTorchOn = false;
  DateTime? _lastManualFocusAt;

  /// Batas atas zoom aplikasi
  static const double _zoomCap = 10.0;
  double _minZoom = 1.0;
  double _maxZoom = 1.0;
  double _zoomLevel = 1.0;

  CameraController? get controller => _controller;
  bool get isTorchOn => _isTorchOn;
  bool get isInitialized => _controller?.value.isInitialized ?? false;
  double get minZoom => _minZoom;
  double get maxZoom => _maxZoom;
  double get zoomLevel => _zoomLevel;

  Future<void> initialize() async {
    final cameras = await availableCameras();
    final backCamera = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );

    _controller = CameraController(
      backCamera,
      ResolutionPreset.max,
      enableAudio: false,
    );
    await _controller!.initialize();
    try {
      await _controller!.setFocusMode(FocusMode.auto);
      await _controller!.setExposureMode(ExposureMode.auto);
    } catch (_) {}

    // Baca rentang zoom yang didukung kamera ini, lalu mulai dari 1x.
    try {
      final deviceMin = await _controller!.getMinZoomLevel();
      final deviceMax = await _controller!.getMaxZoomLevel();
      _minZoom = deviceMin;
      _maxZoom = math.max(deviceMin, math.min(deviceMax, _zoomCap));
      _zoomLevel = 1.0.clamp(_minZoom, _maxZoom).toDouble();
      await _controller!.setZoomLevel(_zoomLevel);
    } catch (_) {
      _minZoom = 1.0;
      _maxZoom = 1.0;
      _zoomLevel = 1.0;
    }
  }

  /// Atur zoom (dipakai tombol 1x/2x/5x/10x dan pinch). Nilai dibatasi ke
  /// rentang yang didukung kamera, maksimal 10x.
  Future<void> setZoom(double level) async {
    if (_controller == null || !isInitialized) return;
    final target = level.clamp(_minZoom, _maxZoom).toDouble();
    if ((target - _zoomLevel).abs() < 0.01) return;
    _zoomLevel = target;
    try {
      await _controller!.setZoomLevel(target);
    } catch (_) {}
  }

  Future<void> toggleTorch() async {
    if (_controller == null || !isInitialized) return;
    _isTorchOn = !_isTorchOn;
    await _controller!.setFlashMode(
      _isTorchOn ? FlashMode.torch : FlashMode.off,
    );
  }

  /// [point] relatif 0.0-1.0 terhadap area preview (bukan pixel layar).
  /// Dipanggil saat user tap layar utk fokus manual ke bagian teks tertentu.
  Future<void> focusAndExposeAt(Offset point) async {
    if (_controller == null || !isInitialized) return;
    try {
      await _controller!.setFocusPoint(point);
      await _controller!.setExposurePoint(point);
      _lastManualFocusAt = DateTime.now();
    } catch (_) {}
  }

  Future<XFile> takePicture() async {
    if (_controller == null || !isInitialized) {
      throw StateError('Kamera belum diinisialisasi.');
    }

    final lastFocus = _lastManualFocusAt;
    if (lastFocus != null) {
      final sinceFocus = DateTime.now().difference(lastFocus);
      if (sinceFocus < const Duration(milliseconds: 800)) {
        await Future.delayed(const Duration(milliseconds: 250) - sinceFocus);
      }
    }

    return _controller!.takePicture();
  }

  Future<void> dispose() async {
    await _controller?.dispose();
    _controller = null;
  }
}