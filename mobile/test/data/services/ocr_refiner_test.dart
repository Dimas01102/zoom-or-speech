import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/services/ocr_models.dart';
import 'package:mobile/data/services/ocr_refiner.dart';
import 'package:mobile/data/services/word_corrector.dart';

List<math.Point<double>> _rect(double x, double y, double w, double h) => [
      math.Point(x, y),
      math.Point(x + w, y),
      math.Point(x + w, y + h),
      math.Point(x, y + h),
    ];

OcrWord _w(String t, double conf, {double x = 10, double y = 10, double w = 30, double h = 10, List<double?> sym = const []}) =>
    OcrWord(text: t, corners: _rect(x, y, w, h), confidence: conf, symbolConfidences: sym);

OcrLine _line(List<OcrWord> ws) => OcrLine(
      text: ws.map((e) => e.text).join(' '),
      corners: _rect(ws.first.corners[0].x, ws.first.corners[0].y, 100, 10),
      words: ws,
    );

WordCorrector _buildCorrector(List<String> lists) =>
    WordCorrector.fromData(roots: '', ranked: lists);

void main() {
  group('OcrVoting.merge', () {
    final primaryLine = _line([_w('helo', 0.5)]);
    final primary = PassLines(100, 100, [primaryLine]);

    PassLines other(String text, double conf, {double x = 10, double w = 30}) =>
        PassLines(100, 100, [_line([_w(text, conf, x: x, w: w)])]);

    test('tanpa percobaan lain mengembalikan baris utama', () {
      expect(OcrVoting.merge(primary, const []), same(primary.lines));
    });

    test('dimensi tidak valid mengembalikan baris utama', () {
      final p = PassLines(0, 0, [primaryLine]);
      expect(OcrVoting.merge(p, [other('hello', 0.9)]), same(p.lines));
    });

    test('kata berkeyakinan rendah diganti bila pembacaan lain kolektif lebih yakin', () {
      final r = OcrVoting.merge(primary, [other('hello', 0.9), other('hello', 0.9)]);
      expect(r.single.text, 'hello');
      expect(r.single.words.single.text, 'hello');
    });

    test('satu pembacaan buruk tidak merusak hasil', () {
      final r = OcrVoting.merge(primary, [other('xxxx', 0.3)]);
      expect(r.single.text, 'helo');
    });

    test('kata berkeyakinan tinggi tidak diubah', () {
      final p = PassLines(100, 100, [_line([_w('helo', 0.95)])]);
      final r = OcrVoting.merge(p, [other('hello', 0.99), other('hello', 0.99)]);
      expect(r.single.text, 'helo');
    });

    test('kata dengan kurang dari 2 huruf/angka tidak diubah', () {
      final p = PassLines(100, 100, [_line([_w('a', 0.3)])]);
      final r = OcrVoting.merge(p, [other('hello', 0.99), other('hello', 0.99)]);
      expect(r.single.text, 'a');
    });

    test('kata jauh di posisi lain diabaikan', () {
      final r = OcrVoting.merge(primary, [other('hello', 0.9, x: 80), other('hello', 0.9, x: 80)]);
      expect(r.single.text, 'helo');
    });

    test('kata dengan lebar sangat berbeda diabaikan', () {
      final r = OcrVoting.merge(primary, [other('hello', 0.9, w: 90), other('hello', 0.9, w: 90)]);
      expect(r.single.text, 'helo');
    });

    test('baris tanpa kata dipertahankan', () {
      final bare = OcrLine(text: 'x', corners: _rect(0, 0, 10, 10));
      final p = PassLines(100, 100, [bare]);
      expect(OcrVoting.merge(p, [other('hello', 0.9)]).single, same(bare));
    });
  });

  group('WordCorrector', () {
    final corrector = _buildCorrector(['bahan\nsedang\n', 'kelas\n\n']);

    test('fromData mengabaikan baris kosong dan spasi', () {
      final c = _buildCorrector(['  bahan  \n\n']);
      expect(c.correctWord(_w('b4han', 0.5)), 'bahan');
    });

    test('angka yang tercampur O/l diperbaiki', () {
      expect(corrector.correctWord(_w('2O26', 0.5)), '2026');
      expect(corrector.correctWord(_w('l0', 0.5)), '10');
    });

    test('kata sangat pendek tidak disentuh', () {
      expect(corrector.correctWord(_w('a', 0.5)), 'a');
      expect(corrector.correctWord(_w('abc', 0.5)), 'abc');
    });

    test('angka menyusup di antara huruf', () {
      expect(corrector.correctWord(_w('b4han', 0.5)), 'bahan');
    });

    test('tanda baca di tepi dipertahankan', () {
      expect(corrector.correctWord(_w('"b4han",', 0.5)), '"bahan",');
    });

    test('huruf kapital nyasar diperbaiki bila kata dikenal', () {
      expect(corrector.correctWord(_w('sEdang', 0.5)), 'sedang');
    });

    test('kata yang sudah dikenal tidak diubah', () {
      expect(corrector.correctWord(_w('bahan', 0.5)), 'bahan');
    });

    test('satu suntingan dengan keyakinan rendah', () {
      expect(corrector.correctWord(_w('bahen', 0.5)), 'bahan');
    });

    test('kata tanpa kandidat tidak diubah', () {
      expect(corrector.correctWord(_w('zzzzz', 0.5)), 'zzzzz');
    });

    test('kata berhuruf kapital tidak diubah', () {
      expect(corrector.correctWord(_w('BAHEN', 0.5)), 'BAHEN');
    });

    test('kata terlalu panjang tidak diubah', () {
      const long = 'abcdefghijklmnopqrstuvwxyz';
      expect(corrector.correctWord(_w(long, 0.5)), long);
    });
  });

  group('WordCorrector.correctLine', () {
    final corrector = _buildCorrector(['bahan\nsedang\n']);

    test('hanya kata berkeyakinan rendah yang dikoreksi', () {
      final line = _line([_w('bahen', 0.5, x: 0), _w('sEdang', 0.97, x: 40)]);
      final r = corrector.correctLine(line);
      expect(r.words[0].text, 'bahan');
      expect(r.words[1].text, 'sEdang');
      expect(r.text, 'bahan sEdang');
    });

    test('tanpa perubahan mengembalikan objek yang sama', () {
      final line = _line([_w('bahan', 0.5)]);
      expect(corrector.correctLine(line), same(line));
    });

    test('baris tanpa kata dikembalikan apa adanya', () {
      final bare = OcrLine(text: 'x', corners: _rect(0, 0, 10, 10));
      expect(corrector.correctLine(bare), same(bare));
    });

    test('keyakinan null: kata tak dikenal tetap diperiksa', () {
      final w = OcrWord(text: 'bahen', corners: _rect(0, 0, 30, 10));
      expect(corrector.correctLine(_line([w])).text, 'bahan');
    });
  });

  group('WordCorrector.mergeFragments', () {
    final corrector = _buildCorrector(['sedang\nkelas\n']);

    test('potongan "Sed ang" digabung menjadi "Sedang"', () {
      final line = _line([_w('Sed', 0.9, x: 0), _w('ang', 0.9, x: 32)]);
      final r = corrector.mergeFragments(line);
      expect(r.text, 'Sedang');
      expect(r.words, hasLength(1));
    });

    test('potongan berjauhan tidak digabung', () {
      final line = _line([_w('Sed', 0.9, x: 0), _w('ang', 0.9, x: 400)]);
      expect(corrector.mergeFragments(line), same(line));
    });

    test('kata fungsi tidak dilebur ("di kelas")', () {
      final line = _line([_w('di', 0.9, x: 0, w: 15), _w('kelas', 0.9, x: 17)]);
      expect(corrector.mergeFragments(line), same(line));
    });

    test('satu kata saja dikembalikan apa adanya', () {
      final line = _line([_w('sedang', 0.9)]);
      expect(corrector.mergeFragments(line), same(line));
    });
  });
}