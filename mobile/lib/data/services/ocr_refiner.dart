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
    final rw = w.width / primary.width, rh = w.height / primary.height;

    final score = <String, double>{};
    score[w.text] = conf;
    candidates.forEach((pass, words) {
      OcrWord? best;
      var bestDist = double.infinity;
      for (final o in words) {
        final oc = o.center;
        final dx = (oc.x / pass.width - cx).abs();
        final dy = (oc.y / pass.height - cy).abs();
        if (dx > 0.6 * rw || dy > 0.6 * rh) continue;
        final ow = o.width / pass.width;
        if (ow > 1.8 * rw || ow < 0.45 * rw) continue;
        final d = dx + dy;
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

class WordCorrector {
  WordCorrector(this._words);

  /// Membuat korektor dari beberapa daftar kata (satu kata per baris).
  factory WordCorrector.fromLists(Iterable<String> contents) {
    final set = <String>{};
    for (final c in contents) {
      for (final line in c.split('\n')) {
        final w = line.trim();
        if (w.isNotEmpty) set.add(w);
      }
    }
    return WordCorrector(set);
  }

  final Set<String> _words;

  static const _alphabet = 'abcdefghijklmnopqrstuvwxyz';

  /// Pasangan huruf yang sering tertukar pada tulisan tangan.
  static const _confusable = {
    'ae', 'ao', 'au', 'ec', 'oc', 'oe', 'uv', 'vy', 'nm', 'nh', 'nr', 'hb', 'hk',
    'li', 'lt', 'ij', 'gq', 'gy', 'pq', 'ft', 'bd', 'cl', 'rn', 'sz', 'ay', 'uy',
  };

  static bool _isConfusable(String a, String b) => _confusable.contains(a + b) || _confusable.contains(b + a);

  static const _digitToLetter = {'0': 'o', '1': 'l', '5': 's', '4': 'a', '8': 'b', '6': 'g'};

  OcrLine correctLine(OcrLine line, {double maxConfidence = 0.78}) {
    if (line.words.isEmpty) return line;
    var changed = false;
    final out = <OcrWord>[];
    for (final w in line.words) {
      final conf = w.confidence;
      if (conf == null || conf >= maxConfidence) {
        out.add(w);
        continue;
      }
      final fixed = correctWord(w);
      if (fixed != w.text) {
        out.add(w.copyWith(text: fixed));
        changed = true;
      } else {
        out.add(w);
      }
    }
    return changed ? line.copyWith(text: out.map((e) => e.text).join(' '), words: out) : line;
  }

  String correctWord(OcrWord w) {
    final m = RegExp(r'^([^\p{L}\p{N}]*)(.*?)([^\p{L}\p{N}]*)$', unicode: true).firstMatch(w.text);
    if (m == null) return w.text;
    final lead = m.group(1)!, core = m.group(2)!, tail = m.group(3)!;
    if (core.length < 4 || core.length > 16) return w.text;

    var token = core;
    var offset = 0; // selisih indeks simbol terhadap token (tidak berubah: panjang sama)

    // Angka yang menyusup di antara huruf ("b4han") dipetakan ke huruf mirip.
    if (RegExp(r'\d').hasMatch(token)) {
      final digits = RegExp(r'\d').allMatches(token).length;
      if (digits > token.length * 0.4) return w.text;
      final mapped = token.split('').map((c) => _digitToLetter[c] ?? c).join();
      if (RegExp(r'^[a-z]+$').hasMatch(mapped) && _isKnown(mapped)) return '$lead$mapped$tail';
      return w.text;
    }

    if (!RegExp(r'^[a-z]+$').hasMatch(token)) return w.text; // hanya huruf kecil
    if (_isKnown(token)) return w.text;

    final sym = w.symbolConfidences;
    final leadLen = lead.length;
    double? symAt(int i) {
      final k = i + offset + leadLen;
      return (k >= 0 && k < sym.length) ? sym[k] : null;
    }

    final lowest = _lowestIndex(sym, leadLen, token.length);
    final scores = <String, double>{};

    void add(String cand, double s) {
      if (cand.length < 4 || !_words.contains(cand)) return;
      final prev = scores[cand];
      if (prev == null || s > prev) scores[cand] = s;
    }

    // Substitusi
    for (var i = 0; i < token.length; i++) {
      for (final ch in _alphabet.split('')) {
        if (ch == token[i]) continue;
        final cand = token.substring(0, i) + ch + token.substring(i + 1);
        if (!_words.contains(cand)) continue;
        var s = _isConfusable(token[i], ch) ? 1.0 : 0.45;
        final sc = symAt(i);
        if (sc != null) {
          if (lowest == i) s += 0.35;
          if (sc < 0.7) s += 0.15;
        }
        add(cand, s);
      }
    }
    // Penghapusan
    for (var i = 0; i < token.length; i++) {
      add(token.substring(0, i) + token.substring(i + 1), 0.5);
    }
    // Penyisipan
    for (var i = 0; i <= token.length; i++) {
      for (final ch in _alphabet.split('')) {
        add(token.substring(0, i) + ch + token.substring(i), 0.5);
      }
    }
    // Pertukaran huruf bersebelahan
    for (var i = 0; i + 1 < token.length; i++) {
      add(token.substring(0, i) + token[i + 1] + token[i] + token.substring(i + 2), 0.5);
    }

    if (scores.isEmpty) return w.text;
    final ranked = scores.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final best = ranked.first;
    if (best.value < 0.9) return w.text;
    if (ranked.length > 1 && best.value - ranked[1].value < 0.3) return w.text;
    return '$lead${best.key}$tail';
  }

  static int? _lowestIndex(List<double?> sym, int leadLen, int len) {
    int? idx;
    double? low;
    for (var i = 0; i < len; i++) {
      final k = i + leadLen;
      if (k >= sym.length) break;
      final v = sym[k];
      if (v == null) continue;
      if (low == null || v < low) {
        low = v;
        idx = i;
      }
    }
    return idx;
  }

  bool _isKnown(String w) => _words.contains(w) || _isAffixed(w, 0);

  static const _prefixes = <(String, List<String>)>[
    ('memper', ['']), ('diper', ['']), ('meng', ['', 'k']), ('meny', ['s']),
    ('men', ['', 't']), ('mem', ['', 'p']), ('me', ['']), ('peng', ['', 'k']),
    ('peny', ['s']), ('pen', ['', 't']), ('pem', ['', 'p']), ('pe', ['']),
    ('ber', ['']), ('bel', ['']), ('ter', ['']), ('per', ['']), ('di', ['']),
    ('ke', ['']), ('se', ['']),
  ];
  static const _suffixes = ['', 'kan', 'an', 'i', 'nya', 'lah', 'kah', 'ku', 'mu', 'pun'];

  /// Memeriksa apakah kata merupakan bentuk berimbuhan dari kata dasar kamus.
  bool _isAffixed(String w, int depth) {
    for (final suf in _suffixes) {
      if (suf.isNotEmpty && !w.endsWith(suf)) continue;
      final stem = suf.isEmpty ? w : w.substring(0, w.length - suf.length);
      if (suf.isNotEmpty && stem.length >= 3 && _words.contains(stem)) return true;
      for (final (p, restores) in _prefixes) {
        if (!stem.startsWith(p)) continue;
        final rest = stem.substring(p.length);
        if (rest.length < 3) continue;
        for (final r in restores) {
          final root = r + rest;
          if (_words.contains(root)) return true;
          if (depth < 1 && _isAffixed(root, depth + 1)) return true;
        }
      }
    }
    return false;
  }
}