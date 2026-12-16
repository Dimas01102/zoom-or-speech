import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/services/text_layout.dart';

List<math.Point<double>> _rect(double x, double y, double w, double h) => [
      math.Point(x, y),
      math.Point(x + w, y),
      math.Point(x + w, y + h),
      math.Point(x, y + h),
    ];

OcrLine _l(String t, double x, double y, {double w = 120, double h = 20, double? conf = 0.95}) =>
    OcrLine(text: t, corners: _rect(x, y, w, h), confidence: conf);

void main() {
  group('LayoutResult', () {
    test('empty', () {
      expect(LayoutResult.empty.isEmpty, isTrue);
      expect(LayoutResult.empty.isGood, isFalse);
    });

    test('isEmpty mengabaikan spasi', () {
      const r = LayoutResult(text: '  \n ', score: 0, avgConfidence: 0, chars: 0, alnumRatio: 0);
      expect(r.isEmpty, isTrue);
    });

    test('isGood memerlukan karakter, keyakinan dan rasio alfanumerik', () {
      LayoutResult r(int chars, double conf, double ratio) =>
          LayoutResult(text: 'x', score: 1, avgConfidence: conf, chars: chars, alnumRatio: ratio);
      expect(r(10, 0.9, 0.9).isGood, isTrue);
      expect(r(2, 0.9, 0.9).isGood, isFalse);
      expect(r(10, 0.5, 0.9).isGood, isFalse);
      expect(r(10, 0.9, 0.3).isGood, isFalse);
    });
  });

  group('dominantAngle', () {
    test('tanpa baris menghasilkan 0', () {
      expect(TextLayoutAnalyzer.dominantAngle(const []), 0);
    });

    test('teks tegak menghasilkan 0', () {
      expect(TextLayoutAnalyzer.dominantAngle([_l('halo dunia', 0, 0)]), closeTo(0, 1e-9));
    });

    test('teks miring ke bawah 45 derajat', () {
      final line = OcrLine(text: 'miring', corners: [
        const math.Point(0.0, 0.0),
        const math.Point(10.0, 10.0),
        const math.Point(5.0, 15.0),
        const math.Point(-5.0, 5.0),
      ]);
      expect(TextLayoutAnalyzer.dominantAngle([line]), closeTo(45, 1e-9));
    });

    test('tumpukan vertikal diabaikan', () {
      final stack = OcrLine(text: 'DORONG', corners: _rect(0, 0, 10, 100), isVerticalStack: true);
      expect(TextLayoutAnalyzer.dominantAngle([stack]), 0);
    });
  });

  group('analyze', () {
    test('daftar kosong menghasilkan empty', () {
      expect(TextLayoutAnalyzer.analyze(const []).isEmpty, isTrue);
    });

    test('baris kosong atau spasi saja dibuang', () {
      expect(TextLayoutAnalyzer.analyze([_l('   ', 0, 0)]).isEmpty, isTrue);
    });

    test('baris dengan jumlah sudut salah dibuang', () {
      final bad = OcrLine(text: 'x', corners: [const math.Point(0.0, 0.0)]);
      expect(TextLayoutAnalyzer.analyze([bad]).isEmpty, isTrue);
    });

    test('satu baris dipertahankan', () {
      final r = TextLayoutAnalyzer.analyze([_l('Halo dunia', 10, 10)], imageW: 400, imageH: 300);
      expect(r.text, 'Halo dunia');
      expect(r.isEmpty, isFalse);
      expect(r.chars, greaterThan(0));
    });

    test('spasi berlebih dirapikan', () {
      final r = TextLayoutAnalyzer.analyze([_l('Halo     dunia', 10, 10)], imageW: 400, imageH: 300);
      expect(r.text, 'Halo dunia');
    });

    test('baris diurutkan dari atas ke bawah walau masukan terbalik', () {
      final r = TextLayoutAnalyzer.analyze(
        [_l('Kedua', 10, 60), _l('Pertama', 10, 20)],
        imageW: 400,
        imageH: 300,
      );
      expect(r.text.indexOf('Pertama'), lessThan(r.text.indexOf('Kedua')));
      expect(r.text, contains('\n'));
    });

    test('dua potongan sejajar digabung dalam satu baris', () {
      final r = TextLayoutAnalyzer.analyze(
        [_l('nama:', 10, 20, w: 60), _l('dimas', 80, 20, w: 60)],
        imageW: 400,
        imageH: 300,
      );
      expect(r.text, contains('nama:'));
      expect(r.text, contains('dimas'));
      expect(r.text, isNot(contains('\n')));
    });

    test('simbol saja dianggap derau', () {
      expect(TextLayoutAnalyzer.analyze([_l('---', 10, 10)]).isEmpty, isTrue);
    });

    test('mode relaxed tetap mengembalikan teks', () {
      final r = TextLayoutAnalyzer.analyze([_l('Halo', 10, 10)], relaxed: true, imageW: 400, imageH: 300);
      expect(r.text, 'Halo');
    });

    test('keyakinan rata-rata dan rasio alfanumerik terisi', () {
      final r = TextLayoutAnalyzer.analyze([_l('Halo dunia', 10, 10, conf: 0.9)], imageW: 400, imageH: 300);
      expect(r.avgConfidence, closeTo(0.9, 0.2));
      expect(r.alnumRatio, greaterThan(0.6));
    });
  });
}
