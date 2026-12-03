import 'dart:math' as math;
import 'dart:typed_data';

/// Kotak pembatas satu glyph (komponen terhubung) pada gambar keabuan.
class GlyphBox {
  const GlyphBox(this.x0, this.y0, this.x1, this.y1);

  final int x0, y0, x1, y1; // x1 dan y1 eksklusif

  int get width => x1 - x0;
  int get height => y1 - y0;
  double get cx => (x0 + x1) / 2;
  double get cy => (y0 + y1) / 2;
}

/// Sekumpulan glyph yang tersusun vertikal dari atas ke bawah, misalnya huruf
/// pada papan "D-O-R-O-N-G".
class GlyphStack {
  const GlyphStack(this.glyphs, {required this.lightOnDark});

  final List<GlyphBox> glyphs;

  /// True bila glyph lebih terang daripada latar sekitarnya.
  final bool lightOnDark;

  int get x0 => glyphs.map((g) => g.x0).reduce(math.min);
  int get y0 => glyphs.first.y0;
  int get x1 => glyphs.map((g) => g.x1).reduce(math.max);
  int get y1 => glyphs.last.y1;
  double get medianHeight {
    final h = glyphs.map((g) => g.height.toDouble()).toList()..sort();
    return h[h.length ~/ 2];
  }
}

class GlyphStackDetector {
  static List<GlyphStack> detect(Uint8List gray, int w, int h) {
    if (w < 32 || h < 32 || gray.length < w * h) return const [];

    final integral = _integral(gray, w, h);
    final win = math.max(15, math.min(w, h) ~/ 8) | 1;

    List<GlyphStack> best = const [];
    var bestScore = 0;
    for (final light in const [false, true]) {
      final mask = _threshold(gray, integral, w, h, win, light);
      final boxes = _components(mask, w, h);
      final stacks = _stacks(boxes, w, h, light);
      final score = stacks.fold<int>(0, (s, st) => s + st.glyphs.length);
      if (score > bestScore) {
        bestScore = score;
        best = stacks;
      }
    }
    return best;
  }

  static Int32List _integral(Uint8List g, int w, int h) {
    final iw = w + 1;
    final out = Int32List(iw * (h + 1));
    for (var y = 0; y < h; y++) {
      var row = 0;
      for (var x = 0; x < w; x++) {
        row += g[y * w + x];
        out[(y + 1) * iw + x + 1] = out[y * iw + x + 1] + row;
      }
    }
    return out;
  }

  static Uint8List _threshold(Uint8List g, Int32List integral, int w, int h, int win, bool light) {
    final iw = w + 1;
    final r = win ~/ 2;
    final mask = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      final y0 = math.max(0, y - r), y1 = math.min(h, y + r + 1);
      for (var x = 0; x < w; x++) {
        final x0 = math.max(0, x - r), x1 = math.min(w, x + r + 1);
        final sum = integral[y1 * iw + x1] - integral[y0 * iw + x1] - integral[y1 * iw + x0] + integral[y0 * iw + x0];
        final mean = sum / ((x1 - x0) * (y1 - y0));
        final v = g[y * w + x];
        final isInk = light ? (v > mean * 1.2 && v - mean > 18) : (v < mean * 0.8 && mean - v > 18);
        if (isInk) mask[y * w + x] = 1;
      }
    }
    return mask;
  }

  static List<GlyphBox> _components(Uint8List mask, int w, int h) {
    final seen = Uint8List(w * h);
    final stack = Int32List(w * h);
    final out = <GlyphBox>[];
    final minH = math.max(8, (0.03 * h).round());
    final maxH = (0.40 * h).round();

    for (var start = 0; start < w * h; start++) {
      if (mask[start] == 0 || seen[start] == 1) continue;
      var sp = 0;
      stack[sp++] = start;
      seen[start] = 1;
      var x0 = w, y0 = h, x1 = 0, y1 = 0, area = 0;
      while (sp > 0) {
        final p = stack[--sp];
        final px = p % w, py = p ~/ w;
        area++;
        if (px < x0) x0 = px;
        if (px > x1) x1 = px;
        if (py < y0) y0 = py;
        if (py > y1) y1 = py;
        if (px > 0 && mask[p - 1] == 1 && seen[p - 1] == 0) {
          seen[p - 1] = 1;
          stack[sp++] = p - 1;
        }
        if (px < w - 1 && mask[p + 1] == 1 && seen[p + 1] == 0) {
          seen[p + 1] = 1;
          stack[sp++] = p + 1;
        }
        if (py > 0 && mask[p - w] == 1 && seen[p - w] == 0) {
          seen[p - w] = 1;
          stack[sp++] = p - w;
        }
        if (py < h - 1 && mask[p + w] == 1 && seen[p + w] == 0) {
          seen[p + w] = 1;
          stack[sp++] = p + w;
        }
      }
      final bw = x1 - x0 + 1, bh = y1 - y0 + 1;
      if (bh < minH || bh > maxH) continue;
      final aspect = bw / bh;
      if (aspect < 0.12 || aspect > 1.8) continue;
      final fill = area / (bw * bh);
      if (fill < 0.12 || fill > 0.95) continue;
      if (x0 <= 1 || y0 <= 1 || x1 >= w - 2 || y1 >= h - 2) continue;
      out.add(GlyphBox(x0, y0, x1 + 1, y1 + 1));
      if (out.length > 1500) break;
    }
    return out;
  }

  static List<GlyphStack> _stacks(List<GlyphBox> boxes, int w, int h, bool light) {
    if (boxes.length < 3) return const [];
    final sorted = [...boxes]..sort((a, b) => a.cy.compareTo(b.cy));
    final used = List<bool>.filled(sorted.length, false);
    final result = <GlyphStack>[];

    for (var i = 0; i < sorted.length; i++) {
      if (used[i]) continue;
      final chain = <int>[i];
      var cur = sorted[i];
      while (true) {
        int? next;
        var bestGap = double.infinity;
        for (var j = 0; j < sorted.length; j++) {
          if (used[j] || chain.contains(j)) continue;
          final c = sorted[j];
          if (c.cy <= cur.cy) continue;
          final hMax = math.max(cur.height, c.height).toDouble();
          final hRatio = cur.height / c.height;
          if (hRatio < 0.6 || hRatio > 1.65) continue;
          if ((c.cx - cur.cx).abs() > 0.6 * hMax) continue;
          final gap = c.y0 - cur.y1;
          if (gap < -0.15 * hMax || gap > 1.2 * hMax) continue;
          if (gap < bestGap) {
            bestGap = gap.toDouble();
            next = j;
          }
        }
        if (next == null) break;
        chain.add(next);
        cur = sorted[next];
      }
      if (chain.length < 3) continue;
      final glyphs = chain.map((k) => sorted[k]).toList();
      if (!_consistent(glyphs)) continue;
      for (final k in chain) {
        used[k] = true;
      }
      result.add(GlyphStack(glyphs, lightOnDark: light));
    }
    return result;
  }

  static bool _consistent(List<GlyphBox> g) {
    final hs = g.map((e) => e.height.toDouble()).toList();
    final mean = hs.reduce((a, b) => a + b) / hs.length;
    final varH = hs.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) / hs.length;
    if (math.sqrt(varH) / mean > 0.35) return false;
    final cxs = g.map((e) => e.cx).toList();
    final mx = cxs.reduce((a, b) => a + b) / cxs.length;
    final varX = cxs.map((v) => (v - mx) * (v - mx)).reduce((a, b) => a + b) / cxs.length;
    return math.sqrt(varX) <= 0.4 * mean;
  }
}