import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/repositories/api_repository.dart';
import 'package:mobile/data/services/api_client.dart';
import 'package:mobile/features/output/providers/output_mode_provider.dart';
import 'package:mobile/features/scan/providers/scan_provider.dart';

import '../../support/fake_api_client.dart';
import '../../support/fakes.dart';

void main() {
  late FakeCameraService camera;
  late FakeOcrService ocr;
  late FakeApiClient client;
  late FakeImageCodecService codec;
  late int historySaved;
  late ScanController controller;

  setUp(() {
    camera = FakeCameraService();
    ocr = FakeOcrService();
    client = FakeApiClient();
    codec = FakeImageCodecService();
    historySaved = 0;
    controller = ScanController(
      camera,
      ocr,
      ApiRepository(client: client),
      codec,
      () => historySaved++,
    );
  });

  test('ScanState awal', () {
    const s = ScanState();
    expect(s.isCameraReady, isFalse);
    expect(s.zoomLevel, 1.0);
    expect(s.recognizedText, isNull);
  });

  group('initCamera', () {
    test('sukses menyalin zoom dari kamera', () async {
      await controller.initCamera();
      expect(controller.state.isCameraReady, isTrue);
      expect((controller.state.minZoom, controller.state.maxZoom), (0.5, 8.0));
      expect(controller.state.errorMessage, isNull);
    });

    test('gagal memberi pesan error', () async {
      camera.initFails = true;
      await controller.initCamera();
      expect(controller.state.isCameraReady, isFalse);
      expect(controller.state.errorMessage, contains('kamera'));
    });
  });

  test('toggleTorch mengikuti kamera', () async {
    await controller.toggleTorch();
    expect(controller.state.isTorchOn, isTrue);
    await controller.toggleTorch();
    expect(controller.state.isTorchOn, isFalse);
  });

  test('setZoom dibatasi kamera dan memperbarui state', () async {
    await controller.setZoom(100);
    expect(controller.state.zoomLevel, 8.0);
  });

  test('focusAt diteruskan ke kamera', () async {
    await controller.focusAt(const Offset(0.2, 0.7));
    expect(camera.focus, const Offset(0.2, 0.7));
  });

  group('captureAndRecognize', () {
    setUp(() async => controller.initCamera());

    test('tidak melakukan apa-apa bila kamera belum siap', () async {
      final c = ScanController(camera, ocr, ApiRepository(client: client), codec, () {});
      await c.captureAndRecognize();
      expect(camera.calls.where((e) => e == 'take'), isEmpty);
    });

    test('sukses menyimpan path dan teks', () async {
      await controller.captureAndRecognize(viewportAspect: 0.75);
      expect(controller.state.isProcessing, isFalse);
      expect(controller.state.capturedImagePath, '/tmp/foto.jpg');
      expect(controller.state.recognizedText, 'hasil ocr');
      expect(controller.state.errorMessage, isNull);
      expect(ocr.received.single['aspect'], 0.75);
      expect(ocr.received.single['path'], '/tmp/foto.jpg');
    });

    test('titik fokus terakhir diteruskan ke OCR', () async {
      camera.focus = const Offset(0.3, 0.4);
      await controller.captureAndRecognize();
      expect(ocr.received.single['fx'], 0.3);
      expect(ocr.received.single['fy'], 0.4);
    });

    test('torch dimatikan setelah foto', () async {
      await controller.toggleTorch();
      await controller.captureAndRecognize();
      expect(camera.calls, contains('torchOff'));
      expect(controller.state.isTorchOn, isFalse);
    });

    test('teks kosong: tetap di kamera dengan petunjuk', () async {
      ocr.text = '   ';
      ocr.lastHint = 'Terlalu gelap';
      await controller.captureAndRecognize();
      expect(controller.state.errorMessage, 'Terlalu gelap');
      expect(controller.state.recognizedText, isNull);
      expect(controller.state.capturedImagePath, isNull);
      expect(controller.state.isProcessing, isFalse);
    });

    test('teks kosong tanpa petunjuk memakai pesan bawaan', () async {
      ocr.text = '';
      await controller.captureAndRecognize();
      expect(controller.state.errorMessage, contains('belum terbaca'));
    });

    test('kesalahan OCR menghasilkan pesan gagal memindai', () async {
      ocr.error = StateError('x');
      await controller.captureAndRecognize();
      expect(controller.state.errorMessage, 'Gagal memindai teks, coba lagi.');
      expect(controller.state.isProcessing, isFalse);
    });

    test('kesalahan kamera menghasilkan pesan gagal memindai', () async {
      camera.pictureError = StateError('x');
      await controller.captureAndRecognize();
      expect(controller.state.errorMessage, 'Gagal memindai teks, coba lagi.');
    });
  });

  group('saveHistory', () {
    Future<void> scanned() async {
      await controller.initCamera();
      await controller.captureAndRecognize();
    }

    test('tanpa hasil scan tidak mengirim apa pun', () async {
      await controller.saveHistory(OutputMode.zoom);
      expect(client.calls, isEmpty);
      expect(historySaved, 0);
    });

    test('mode zoom menyimpan type zoom lalu mencatat aktivitas scan', () async {
      await scanned();
      await controller.saveHistory(OutputMode.zoom);
      expect(client.calls.map((c) => c.path), ['history', 'usage-log']);
      expect(client.calls[0].body, {'type': 'zoom', 'teks_hasil': 'hasil ocr', 'gambar': 'b64:/tmp/foto.jpg'});
      expect(client.calls[1].body, {'jenis_aktivitas': 'scan'});
      expect(historySaved, 1);
    });

    test('mode suara menyimpan type tts', () async {
      await scanned();
      await controller.saveHistory(OutputMode.speech);
      expect(client.calls.first.body!['type'], 'tts');
    });

    test('gagal kompres tidak melempar dan tidak mengirim', () async {
      await scanned();
      codec.error = StateError('x');
      await controller.saveHistory(OutputMode.zoom);
      expect(client.calls, isEmpty);
      expect(historySaved, 0);
    });

    test('gagal API tidak melempar', () async {
      await scanned();
      client.error = ApiException(500, 'x');
      await controller.saveHistory(OutputMode.zoom);
      expect(historySaved, 0);
    });
  });

  test('reset mengosongkan semuanya', () async {
    await controller.initCamera();
    await controller.captureAndRecognize();
    controller.reset();
    expect(controller.state.isCameraReady, isFalse);
    expect(controller.state.recognizedText, isNull);
  });

  test('retake menghapus hasil tetapi mempertahankan setelan kamera', () async {
    await controller.initCamera();
    await controller.toggleTorch();
    await controller.captureAndRecognize();
    controller.retake();
    expect(controller.state.recognizedText, isNull);
    expect(controller.state.capturedImagePath, isNull);
    expect(controller.state.isCameraReady, isTrue);
    expect(controller.state.isTorchOn, isFalse); // torch dimatikan saat capture
    expect(controller.state.maxZoom, 8.0);
  });
}
