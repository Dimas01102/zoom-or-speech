import 'dart:math' as math;

class OcrWord {
  const OcrWord({
    required this.text,
    required this.corners,
    this.confidence,
    this.symbolConfidences = const [],
  });

  final String text;

  /// Empat titik sudut dalam piksel gambar, berurutan: kiri-atas, kanan-atas,
  /// kanan-bawah, kiri-bawah, mengikuti arah baca teks.
  final List<math.Point<double>> corners;
  final double? confidence;
  final List<double?> symbolConfidences;

  double get width => _dist(corners[0], corners[1]);
  double get height => _dist(corners[0], corners[3]);
  math.Point<double> get center => centerOf(corners);

  OcrWord copyWith({String? text}) => OcrWord(
        text: text ?? this.text,
        corners: corners,
        confidence: confidence,
        symbolConfidences: symbolConfidences,
      );
}

/// Satu baris hasil OCR mentah beserta kata-kata penyusunnya.
class OcrLine {
  const OcrLine({
    required this.text,
    required this.corners,
    this.confidence,
    this.words = const [],
    this.isVerticalStack = false,
  });

  final String text;
  final List<math.Point<double>> corners;
  final double? confidence;
  final List<OcrWord> words;

  /// True untuk teks hasil pembacaan huruf yang tersusun vertikal. Kotaknya
  /// mencakup seluruh tumpukan, sedangkan ukuran huruf mengikuti lebar kotak.
  final bool isVerticalStack;

  /// Ukuran huruf yang dipakai untuk membandingkan skala antar-baris.
  double get size => isVerticalStack ? width : height;

  double get width => _dist(corners[0], corners[1]);
  double get height => _dist(corners[0], corners[3]);
  math.Point<double> get center => centerOf(corners);

  OcrLine copyWith({
    String? text,
    List<math.Point<double>>? corners,
    List<OcrWord>? words,
    double? confidence,
  }) =>
      OcrLine(
        text: text ?? this.text,
        corners: corners ?? this.corners,
        confidence: confidence ?? this.confidence,
        words: words ?? this.words,
        isVerticalStack: isVerticalStack,
      );
}

math.Point<double> centerOf(List<math.Point<double>> c) {
  var x = 0.0, y = 0.0;
  for (final p in c) {
    x += p.x;
    y += p.y;
  }
  return math.Point(x / c.length, y / c.length);
}

double _dist(math.Point<double> a, math.Point<double> b) {
  final dx = a.x - b.x, dy = a.y - b.y;
  return math.sqrt(dx * dx + dy * dy);
}