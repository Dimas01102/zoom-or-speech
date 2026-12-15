import 'dart:math' as math;
import 'dart:typed_data';

/// Diagnosis kualitas gambar pada area teks.
class ImageQuality {
  const ImageQuality({required this.sharpness, required this.unevenness, required this.contrast});

  /// Gradien tepi dinormalkan kontras: ~3,5 tajam, ~1,6 buram, <1,2 sangat buram.
  final double sharpness;

  /// Selisih kecerahan latar antar-bagian (0 = rata).
  final double unevenness;

  /// Selisih terang-gelap (persentil 98 dikurangi 2).
  final double contrast;

  bool get blurry => contrast >= 25 && sharpness < 2.3;
  bool get shadowed => unevenness > 0.18;
}

/// Penjernih gambar keabuan: meratakan cahaya, mempertajam, merentangkan kontras.
class ImageCleaner {
  /// Hanya bermakna bila gambar sudah dipotong ke area teks.
  static ImageQuality measure(Uint8List g, int w, int h) {
    if (w < 16 || h < 16) return const ImageQuality(sharpness: 0, unevenness: 0, contrast: 0);

    final grad = Float32List(w * h);
    final hist = List<int>.filled(256, 0);
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        final gx = (g[i - w + 1] + 2 * g[i + 1] + g[i + w + 1]) - (g[i - w - 1] + 2 * g[i - 1] + g[i + w - 1]);
        final gy = (g[i + w - 1] + 2 * g[i + w] + g[i + w + 1]) - (g[i - w - 1] + 2 * g[i - w] + g[i - w + 1]);
        grad[i] = math.sqrt((gx * gx + gy * gy).toDouble());
      }
    }
    for (final v in g) {
      hist[v]++;
    }
    final contrast = (_percentile(hist, g.length, 0.98) - _percentile(hist, g.length, 0.02)).toDouble();

    // Persentil ke-97 gradien.
    final gh = List<int>.filled(1024, 0);
    var maxG = 1.0;
    for (final v in grad) {
      if (v > maxG) maxG = v;
    }
    final scale = 1023 / maxG;
    for (final v in grad) {
      gh[(v * scale).floor()]++;
    }
    final target = grad.length * 0.97;
    var acc = 0, bin = 0;
    for (; bin < 1024; bin++) {
      acc += gh[bin];
      if (acc >= target) break;
    }
    final top = bin / scale;
    final sharpness = top / math.max(contrast, 1.0);

    return ImageQuality(sharpness: sharpness, unevenness: _unevenness(g, w, h), contrast: contrast);
  }

  /// Selisih kecerahan latar (persentil 90) antar blok 6x6.
  static double _unevenness(Uint8List g, int w, int h) {
    const n = 6;
    final bw = w ~/ n, bh = h ~/ n;
    if (bw < 4 || bh < 4) return 0;
    final tops = <double>[];
    for (var by = 0; by < n; by++) {
      for (var bx = 0; bx < n; bx++) {
        final hist = List<int>.filled(256, 0);
        for (var y = by * bh; y < (by + 1) * bh; y++) {
          final row = y * w;
          for (var x = bx * bw; x < (bx + 1) * bw; x++) {
            hist[g[row + x]]++;
          }
        }
        tops.add(_percentile(hist, bw * bh, 0.9).toDouble());
      }
    }
    final mx = tops.reduce(math.max), mn = tops.reduce(math.min);
    return mx <= 0 ? 0 : (mx - mn) / mx;
  }

  /// Meratakan cahaya ([flatten]), mempertajam ([sharpen], 0 = tidak), lalu
  /// merentangkan kontras ke 0..255.
  static Uint8List clean(Uint8List g, int w, int h, {bool flatten = true, double sharpen = 0}) {
    var cur = Float32List(w * h);
    for (var i = 0; i < cur.length; i++) {
      cur[i] = g[i].toDouble();
    }

    if (flatten) {
      final k = math.max(15, (math.min(w, h) ~/ 10) | 1);
      final bg = _boxBlur(cur, w, h, k ~/ 2);
      for (var i = 0; i < cur.length; i++) {
        cur[i] = math.min(255.0, cur[i] / math.max(bg[i], 1.0) * 235.0);
      }
    }
    if (sharpen > 0) {
      final bl = _boxBlur(cur, w, h, 2);
      for (var i = 0; i < cur.length; i++) {
        cur[i] = (cur[i] + sharpen * (cur[i] - bl[i])).clamp(0.0, 255.0);
      }
    }

    // Rentangkan kontras (persentil 2 dan 98).
    final hist = List<int>.filled(256, 0);
    for (final v in cur) {
      hist[v.round().clamp(0, 255)]++;
    }
    final lo = _percentile(hist, cur.length, 0.02).toDouble();
    final hi = math.max(_percentile(hist, cur.length, 0.98).toDouble(), lo + 40);
    final out = Uint8List(w * h);
    final s = 255.0 / (hi - lo);
    for (var i = 0; i < out.length; i++) {
      out[i] = ((cur[i] - lo) * s).clamp(0.0, 255.0).round();
    }
    return out;
  }

  /// Makin buram, makin kuat pertajamnya.
  static double sharpenFor(ImageQuality q) => ((3.4 - q.sharpness) * 0.8).clamp(0.2, 1.8).toDouble();

  static int _percentile(List<int> hist, int total, double frac) {
    final target = total * frac;
    var acc = 0;
    for (var v = 0; v < 256; v++) {
      acc += hist[v];
      if (acc >= target) return v;
    }
    return 255;
  }

  /// Box blur memakai citra integral.
  static Float32List _boxBlur(Float32List a, int w, int h, int r) {
    final iw = w + 1;
    final integral = Float64List(iw * (h + 1));
    for (var y = 0; y < h; y++) {
      var row = 0.0;
      for (var x = 0; x < w; x++) {
        row += a[y * w + x];
        integral[(y + 1) * iw + x + 1] = integral[y * iw + x + 1] + row;
      }
    }
    final out = Float32List(w * h);
    for (var y = 0; y < h; y++) {
      final y0 = math.max(0, y - r), y1 = math.min(h, y + r + 1);
      for (var x = 0; x < w; x++) {
        final x0 = math.max(0, x - r), x1 = math.min(w, x + r + 1);
        final sum = integral[y1 * iw + x1] - integral[y0 * iw + x1] - integral[y1 * iw + x0] + integral[y0 * iw + x0];
        out[y * w + x] = sum / ((x1 - x0) * (y1 - y0));
      }
    }
    return out;
  }
}