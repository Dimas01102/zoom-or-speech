import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart' show Offset;

class CameraService {
  CameraController? _controller;
  bool _isTorchOn = false;
  DateTime? _lastManualFocusAt;
  Timer? _refocusTimer;

  /// Titik fokus terakhir yang diketuk pengguna, relatif terhadap area pratinjau (0..1).
  Offset? _userFocusPoint;
  DateTime? _userFocusAt;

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

  /// Titik fokus pilihan pengguna bila diketuk dalam 15 detik terakhir, selain
  /// itu bernilai null. Digunakan OCR untuk menentukan teks yang dituju.
  Offset? get recentFocusPoint {
    final at = _userFocusAt;
    if (_userFocusPoint == null || at == null) return null;
    return DateTime.now().difference(at) <= const Duration(seconds: 15) ? _userFocusPoint : null;
  }

  Future<void> initialize() async {
    final cameras = await availableCameras();
    final backCamera = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );

    _controller = CameraController(
      backCamera,
      // ultraHigh (sekitar 8 MP) sudah memadai untuk OCR. Preset max dapat
      // menghasilkan 50-108 MP pada sebagian perangkat sehingga memperlambat
      // pemrosesan dan menambah penggunaan memori tanpa menambah detail teks.
      ResolutionPreset.ultraHigh,
      enableAudio: false,
    );
    await _controller!.initialize();
    try {
      await _controller!.setFocusMode(FocusMode.auto);
      await _controller!.setExposureMode(ExposureMode.auto);
      await _controller!.setFlashMode(FlashMode.off);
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
    _scheduleRefocus();
  }

  /// Memfokuskan ulang setelah perubahan zoom berhenti, agar fokus mengikuti
  /// jarak objek yang baru.
  void _scheduleRefocus() {
    _refocusTimer?.cancel();
    _refocusTimer = Timer(const Duration(milliseconds: 450), () {
      final p = recentFocusPoint ?? const Offset(0.5, 0.5);
      _applyFocus(p);
    });
  }

  Future<void> _applyFocus(Offset point) async {
    if (_controller == null || !isInitialized) return;
    try {
      await _controller!.setFocusPoint(point);
      await _controller!.setExposurePoint(point);
      _lastManualFocusAt = DateTime.now();
    } catch (_) {}
  }

  Future<void> toggleTorch() async {
    if (_controller == null || !isInitialized) return;
    _isTorchOn = !_isTorchOn;
    await _controller!.setFlashMode(
      _isTorchOn ? FlashMode.torch : FlashMode.off,
    );
  }

  /// Mematikan torch bila sedang menyala, misalnya setelah foto diambil.
  Future<void> turnTorchOff() async {
    if (!_isTorchOn) return;
    _isTorchOn = false;
    try {
      await _controller?.setFlashMode(FlashMode.off);
    } catch (_) {}
  }

  /// [point] relatif 0.0-1.0 terhadap area preview (bukan pixel layar).
  /// Dipanggil saat user tap layar utk fokus manual ke bagian teks tertentu.
  Future<void> focusAndExposeAt(Offset point) async {
    _refocusTimer?.cancel();
    _userFocusPoint = point;
    _userFocusAt = DateTime.now();
    await _applyFocus(point);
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
    _refocusTimer?.cancel();
    await _controller?.dispose();
    _controller = null;
  }
}