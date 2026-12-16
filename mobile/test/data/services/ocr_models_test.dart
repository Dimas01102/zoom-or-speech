import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/services/ocr_models.dart';

List<math.Point<double>> _rect(double x, double y, double w, double h) => [
      math.Point(x, y),
      math.Point(x + w, y),
      math.Point(x + w, y + h),
      math.Point(x, y + h),
    ];

void main() {
  test('centerOf menghitung rata-rata titik', () {
    final c = centerOf(_rect(0, 0, 10, 4));
    expect(c.x, 5);
    expect(c.y, 2);
  });

  group('OcrWord', () {
    final w = OcrWord(text: 'halo', corners: _rect(10, 20, 30, 8), confidence: 0.9);

    test('lebar dan tinggi dari sudut', () {
      expect(w.width, closeTo(30, 1e-9));
      expect(w.height, closeTo(8, 1e-9));
    });

    test('lebar mengikuti arah teks yang miring', () {
      final rotated = OcrWord(text: 'x', corners: [
        const math.Point(0.0, 0.0),
        const math.Point(3.0, 4.0),
        const math.Point(0.0, 4.0),
        const math.Point(-3.0, 0.0),
      ]);
      expect(rotated.width, closeTo(5, 1e-9));
    });

    test('center', () {
      expect(w.center.x, 25);
      expect(w.center.y, 24);
    });

    test('copyWith mengganti teks saja', () {
      final c = w.copyWith(text: 'baru');
      expect(c.text, 'baru');
      expect(c.confidence, 0.9);
      expect(c.corners, w.corners);
    });
  });

  group('OcrLine', () {
    final line = OcrLine(text: 'baris', corners: _rect(0, 0, 100, 12), confidence: 0.8);

    test('size memakai tinggi untuk baris biasa', () {
      expect(line.size, closeTo(12, 1e-9));
    });

    test('size memakai lebar untuk tumpukan vertikal', () {
      final v = OcrLine(text: 'v', corners: _rect(0, 0, 12, 100), isVerticalStack: true);
      expect(v.size, closeTo(12, 1e-9));
    });

    test('copyWith mempertahankan isVerticalStack dan field lain', () {
      final v = OcrLine(text: 'v', corners: _rect(0, 0, 12, 100), isVerticalStack: true, confidence: 0.5);
      final c = v.copyWith(text: 'w');
      expect(c.text, 'w');
      expect(c.isVerticalStack, isTrue);
      expect(c.confidence, 0.5);
      expect(c.corners, v.corners);
    });

    test('default words kosong', () {
      expect(line.words, isEmpty);
    });
  });
}
