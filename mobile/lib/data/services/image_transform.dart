import 'dart:math' as math;

class ImageTransform {
  const ImageTransform({
    required this.rotationDeg,
    required this.scale,
    required this.cropCx,
    required this.cropCy,
    required this.outW,
    required this.outH,
  });

  static const identityFor = ImageTransform(rotationDeg: 0, scale: 1, cropCx: 0, cropCy: 0, outW: 0, outH: 0);

  final double rotationDeg;
  final double scale;
  final double cropCx;
  final double cropCy;
  final double outW;
  final double outH;

  /// Ukuran gambar hasil render untuk potongan [cropW] x [cropH].
  static ({int w, int h, double scale}) outputSize(
    double cropW,
    double cropH,
    double rotationDeg,
    double scale, {
    double maxSide = 3200,
  }) {
    final a = rotationDeg * math.pi / 180;
    final c = math.cos(a).abs(), s = math.sin(a).abs();
    var w = scale * (cropW * c + cropH * s);
    var h = scale * (cropW * s + cropH * c);
    var sc = scale;
    final longest = math.max(w, h);
    if (longest > maxSide) {
      final f = maxSide / longest;
      sc *= f;
      w *= f;
      h *= f;
    }
    return (w: w.ceil(), h: h.ceil(), scale: sc);
  }

  math.Point<double> toSource(math.Point<double> p) {
    final a = rotationDeg * math.pi / 180;
    final c = math.cos(a), s = math.sin(a);
    final dx = p.x - outW / 2, dy = p.y - outH / 2;
    return math.Point(
      (dx * c + dy * s) / scale + cropCx,
      (-dx * s + dy * c) / scale + cropCy,
    );
  }

  math.Point<double> fromSource(math.Point<double> p) {
    final a = rotationDeg * math.pi / 180;
    final c = math.cos(a), s = math.sin(a);
    final dx = (p.x - cropCx) * scale, dy = (p.y - cropCy) * scale;
    return math.Point(outW / 2 + dx * c - dy * s, outH / 2 + dx * s + dy * c);
  }
}