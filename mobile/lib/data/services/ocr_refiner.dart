import 'dart:math' as math;

import 'ocr_models.dart';

/// Hasil satu percobaan OCR beserta dimensi gambar yang dipakai.
class PassLines {
  const PassLines(this.width, this.height, this.lines);

  final double width;
  final double height;
  final List<OcrLine> lines;
}

/// Menggabungkan beberapa percobaan OCR pada gambar yang sama.
class OcrVoting {
  static List<OcrLine> merge(
    PassLines primary,
    List<PassLines> others, {
    double lowConfidence = 0.85,
    double margin = 0.1,
  }) {
    if (others.isEmpty || primary.width <= 0 || primary.height <= 0) return primary.lines;

    final candidates = <PassLines, List<OcrWord>>{
      for (final o in others) o: [for (final l in o.lines) ...l.words],
    };

    final out = <OcrLine>[];
    for (final line in primary.lines) {
      if (line.words.isEmpty) {
        out.add(line);
        continue;
      }
      var changed = false;
      final newWords = <OcrWord>[];
      for (final w in line.words) {
        final conf = w.confidence;
        if (conf == null || conf >= lowConfidence || _alnum(w.text) < 2) {
          newWords.add(w);
          continue;
        }
        final replacement = _vote(w, conf, primary, candidates, margin);
        if (replacement != null) {
          newWords.add(w.copyWith(text: replacement));
          changed = true;
        } else {
          newWords.add(w);
        }
      }
      out.add(changed ? line.copyWith(text: newWords.map((e) => e.text).join(' '), words: newWords) : line);
    }
    return out;
  }

  static String? _vote(
    OcrWord w,
    double conf,
    PassLines primary,
    Map<PassLines, List<OcrWord>> candidates,
    double margin,
  ) {
    final c = w.center;
    final cx = c.x / primary.width, cy = c.y / primary.height;
    final rw = w.width / primary.width;

    final score = <String, double>{};
    score[w.text] = conf;
    candidates.forEach((pass, words) {
      OcrWord? best;
      var bestDist = double.infinity;
      for (final o in words) {
        final oc = o.center;
        // Jarak dihitung dalam piksel gambar utama agar tahan terhadap teks miring.
        final dx = (oc.x / pass.width - cx) * primary.width;
        final dy = (oc.y / pass.height - cy) * primary.height;
        final tol = 0.5 * math.max(w.width, w.height);
        if (dx * dx + dy * dy > tol * tol) continue;
        final ow = o.width / pass.width;
        if (ow > 1.8 * rw || ow < 0.45 * rw) continue;
        final d = dx * dx + dy * dy;
        if (d < bestDist) {
          bestDist = d;
          best = o;
        }
      }
      final oc = best?.confidence;
      if (best != null && oc != null) {
        score.update(best.text, (v) => v + oc, ifAbsent: () => oc);
      }
    });

    String? winner;
    var winnerScore = score[w.text]!;
    score.forEach((text, s) {
      if (text != w.text && s > winnerScore + margin) {
        winner = text;
        winnerScore = s;
      }
    });
    return winner;
  }

  static int _alnum(String s) => RegExp(r'[\p{L}\p{N}]', unicode: true).allMatches(s).length;
}