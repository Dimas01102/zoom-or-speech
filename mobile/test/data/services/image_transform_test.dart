import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/services/image_transform.dart';

void main() {
  group('ImageTransform.outputSize', () {
    test('tanpa rotasi dan skala 1', () {
      final r = ImageTransform.outputSize(100, 50, 0, 1);
      expect((r.w, r.h), (100, 50));
      expect(r.scale, 1);
    });

    test('rotasi 90 derajat menukar sumbu', () {
      final r = ImageTransform.outputSize(100, 50, 90, 1);
      // Toleransi 1 piksel karena cos(90°) bukan nol persis dan hasil dibulatkan ke atas.
      expect(r.w, inInclusiveRange(50, 51));
      expect(r.h, inInclusiveRange(100, 101));
    });

    test('skala mengalikan ukuran', () {
      final r = ImageTransform.outputSize(100, 50, 0, 2);
      expect((r.w, r.h), (200, 100));
    });

    test('dibatasi maxSide dengan menjaga rasio', () {
      final r = ImageTransform.outputSize(4000, 2000, 0, 1, maxSide: 2000);
      expect(r.w, 2000);
      expect(r.h, 1000);
      expect(r.scale, closeTo(0.5, 1e-9));
    });

    test('hasil dibulatkan ke atas', () {
      final r = ImageTransform.outputSize(10, 10, 0, 1.01);
      expect(r.w, 11);
    });
  });

  group('toSource / fromSource', () {
    const t = ImageTransform(rotationDeg: 30, scale: 1.5, cropCx: 200, cropCy: 100, outW: 300, outH: 150);

    test('fromSource lalu toSource kembali ke titik asal', () {
      const p = math.Point<double>(250, 130);
      final back = t.toSource(t.fromSource(p));
      expect(back.x, closeTo(p.x, 1e-9));
      expect(back.y, closeTo(p.y, 1e-9));
    });

    test('pusat potongan dipetakan ke pusat keluaran', () {
      final o = t.fromSource(const math.Point(200, 100));
      expect(o.x, closeTo(150, 1e-9));
      expect(o.y, closeTo(75, 1e-9));
    });

    test('tanpa rotasi hanya skala dan geser', () {
      const s = ImageTransform(rotationDeg: 0, scale: 2, cropCx: 10, cropCy: 10, outW: 100, outH: 100);
      final o = s.fromSource(const math.Point(15, 20));
      expect(o.x, closeTo(60, 1e-9));
      expect(o.y, closeTo(70, 1e-9));
    });

    test('rotasi 90 derajat memutar titik', () {
      const s = ImageTransform(rotationDeg: 90, scale: 1, cropCx: 0, cropCy: 0, outW: 0, outH: 0);
      final o = s.fromSource(const math.Point(1, 0));
      expect(o.x, closeTo(0, 1e-9));
      expect(o.y, closeTo(1, 1e-9));
    });
  });
}
