import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/services/glyph_stack.dart';

/// Lima "cincin" gelap (kotak berlubang) tersusun vertikal di latar putih.
/// Hasil diverifikasi dengan port Python dari algoritma yang sama.
Uint8List _stackImage(int w, int h) {
  final g = Uint8List(w * h)..fillRange(0, w * h, 255);
  for (var i = 0; i < 5; i++) {
    final top = 20 + i * 35;
    for (var y = top; y < top + 20; y++) {
      for (var x = 90; x < 104; x++) {
        if (x < 92 || x >= 102 || y < top + 2 || y >= top + 18) g[y * w + x] = 0;
      }
    }
  }
  return g;
}

void main() {
  group('GlyphBox', () {
    const b = GlyphBox(10, 20, 30, 60);
    test('ukuran dan pusat', () {
      expect(b.width, 20);
      expect(b.height, 40);
      expect(b.cx, 20);
      expect(b.cy, 40);
    });
  });

  group('GlyphStack', () {
    const s = GlyphStack(
      [GlyphBox(10, 0, 20, 10), GlyphBox(12, 15, 30, 40), GlyphBox(11, 45, 21, 52)],
      lightOnDark: true,
    );
    test('kotak pembatas', () {
      expect(s.x0, 10);
      expect(s.x1, 30);
      expect(s.y0, 0);
      expect(s.y1, 52);
    });
    test('medianHeight', () {
      // tinggi: 10, 25, 7 -> terurut 7,10,25 -> median 10
      expect(s.medianHeight, 10);
    });
    test('lightOnDark disimpan', () => expect(s.lightOnDark, isTrue));
  });

  group('GlyphStackDetector.detect', () {
    test('gambar terlalu kecil menghasilkan kosong', () {
      expect(GlyphStackDetector.detect(Uint8List(16 * 16), 16, 16), isEmpty);
    });

    test('buffer lebih pendek dari w*h menghasilkan kosong', () {
      expect(GlyphStackDetector.detect(Uint8List(10), 100, 100), isEmpty);
    });

    test('gambar rata tidak menghasilkan tumpukan', () {
      final g = Uint8List(200 * 200)..fillRange(0, 200 * 200, 128);
      expect(GlyphStackDetector.detect(g, 200, 200), isEmpty);
    });

    test('lima huruf bertumpuk terdeteksi sebagai satu tumpukan', () {
      final stacks = GlyphStackDetector.detect(_stackImage(200, 200), 200, 200);
      expect(stacks, hasLength(1));
      final s = stacks.single;
      expect(s.glyphs, hasLength(5));
      expect(s.lightOnDark, isFalse);
      expect((s.x0, s.x1), (90, 104));
      expect((s.y0, s.y1), (20, 180));
    });
  });
}
