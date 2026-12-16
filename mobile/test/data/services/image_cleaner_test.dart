import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/services/image_cleaner.dart';

void main() {
  group('ImageQuality', () {
    test('blurry: kontras cukup dan tidak tajam', () {
      expect(const ImageQuality(sharpness: 1.5, unevenness: 0, contrast: 40).blurry, isTrue);
    });
    test('tidak blurry bila tajam', () {
      expect(const ImageQuality(sharpness: 3.5, unevenness: 0, contrast: 40).blurry, isFalse);
    });
    test('tidak blurry bila kontras rendah', () {
      expect(const ImageQuality(sharpness: 1.0, unevenness: 0, contrast: 10).blurry, isFalse);
    });
    test('shadowed melewati ambang 0.18', () {
      expect(const ImageQuality(sharpness: 3, unevenness: 0.2, contrast: 50).shadowed, isTrue);
      expect(const ImageQuality(sharpness: 3, unevenness: 0.1, contrast: 50).shadowed, isFalse);
    });
  });

  group('ImageCleaner.measure', () {
    test('gambar terlalu kecil menghasilkan nol', () {
      final q = ImageCleaner.measure(Uint8List(100), 10, 10);
      expect((q.sharpness, q.unevenness, q.contrast), (0.0, 0.0, 0.0));
    });

    test('gambar rata: tanpa kontras, tanpa ketidakrataan', () {
      final g = Uint8List(64 * 64)..fillRange(0, 64 * 64, 120);
      final q = ImageCleaner.measure(g, 64, 64);
      expect(q.contrast, 0);
      expect(q.unevenness, 0);
      expect(q.blurry, isFalse);
      expect(q.shadowed, isFalse);
    });

    test('kiri gelap dan kanan terang menghasilkan kontras tinggi', () {
      const w = 64, h = 64;
      final g = Uint8List(w * h);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          g[y * w + x] = x < w ~/ 2 ? 20 : 220;
        }
      }
      final q = ImageCleaner.measure(g, w, h);
      expect(q.contrast, closeTo(200, 1));
      expect(q.unevenness, greaterThan(0.18));
    });
  });

  group('ImageCleaner.clean', () {
    test('ukuran keluaran sama dengan masukan', () {
      final g = Uint8List(40 * 30)..fillRange(0, 40 * 30, 100);
      expect(ImageCleaner.clean(g, 40, 30), hasLength(40 * 30));
    });

    test('nilai selalu dalam 0..255 dan kontras direntangkan', () {
      const w = 256, h = 4;
      final g = Uint8List(w * h);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          g[y * w + x] = 60 + x ~/ 2; // 60..187
        }
      }
      final out = ImageCleaner.clean(g, w, h, flatten: false);
      expect(out.reduce((a, b) => a < b ? a : b), 0);
      expect(out.reduce((a, b) => a > b ? a : b), 255);
      // Satu baris tetap naik secara monoton.
      for (var x = 1; x < w; x++) {
        expect(out[x], greaterThanOrEqualTo(out[x - 1]));
      }
    });

    test('pertajam tidak mengubah ukuran', () {
      final g = Uint8List(32 * 32);
      for (var i = 0; i < g.length; i++) {
        g[i] = (i * 7) % 256;
      }
      expect(ImageCleaner.clean(g, 32, 32, sharpen: 1.0), hasLength(g.length));
    });
  });

  group('ImageCleaner.sharpenFor', () {
    test('gambar tajam dibatasi minimum 0.2', () {
      expect(ImageCleaner.sharpenFor(const ImageQuality(sharpness: 3.4, unevenness: 0, contrast: 50)), 0.2);
    });
    test('sangat buram dibatasi maksimum 1.8', () {
      expect(ImageCleaner.sharpenFor(const ImageQuality(sharpness: 0, unevenness: 0, contrast: 50)), 1.8);
    });
    test('di antara keduanya proporsional', () {
      expect(
        ImageCleaner.sharpenFor(const ImageQuality(sharpness: 2.4, unevenness: 0, contrast: 50)),
        closeTo(0.8, 1e-9),
      );
    });
  });
}
