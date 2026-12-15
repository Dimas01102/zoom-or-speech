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
///
/// Untuk setiap kata berkeyakinan rendah pada percobaan utama, dicari kata
/// pada posisi yang sama di percobaan lain. Kata diganti hanya bila pembacaan
/// lain secara kolektif lebih meyakinkan, sehingga satu pembacaan yang buruk
/// tidak dapat merusak hasil yang sudah baik.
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
    'li', 'lt', 'ij', 'gq', 'gy', 'pq', 'ft', 'bd', 'cl', 'rn', 'sz', 'ay', 'uy', 'vw', 'uw',
  };

  static bool _isConfusable(String a, String b) => _confusable.contains(a + b) || _confusable.contains(b + a);

  static const _digitToLetter = {'0': 'o', '1': 'l', '5': 's', '4': 'a', '8': 'b', '6': 'g'};

  OcrLine correctLine(OcrLine line, {double maxConfidence = 0.9}) {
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
    if (core.length < 2 || core.length > 16) return w.text;
    final conf = w.confidence ?? 1.0;

    // Angka yang tercampur O, l, atau I ("2O26" -> "2026").
    if (RegExp(r'\d').hasMatch(core) && RegExp(r'^[\dOolI|]+$').hasMatch(core)) {
      final fixed = core.replaceAll(RegExp(r'[Oo]'), '0').replaceAll(RegExp(r'[lI|]'), '1');
      return '$lead$fixed$tail';
    }
    if (core.length < 4) return w.text;

    var token = core;

    // Angka yang menyusup di antara huruf ("b4han" -> "bahan").
    if (RegExp(r'\d').hasMatch(token)) {
      final digits = RegExp(r'\d').allMatches(token).length;
      if (digits > token.length * 0.4) return w.text;
      final mapped = token.split('').map((c) => _digitToLetter[c] ?? c).join();
      if (RegExp(r'^[a-z]+$').hasMatch(mapped) && _isKnown(mapped)) return '$lead$mapped$tail';
      return w.text;
    }

    // Huruf kapital nyasar di tengah kata ("sEdang" -> "sedang").
    if (RegExp(r'^[a-z]+[A-Z]+[a-z]*$').hasMatch(token) && _isKnown(token.toLowerCase())) {
      return '$lead${token.toLowerCase()}$tail';
    }

    if (!RegExp(r'^[a-z]+$').hasMatch(token)) return w.text; // hanya huruf kecil
    if (_isKnown(token)) return w.text;

    // Kata kurang yakin, satu suntingan, dibantu skor keyakinan per huruf.
    if (conf < 0.78) {
      final best = _bestCandidate(token, w.symbolConfidences, lead.length, minScore: 0.9);
      if (best != null) return '$lead$best$tail';
    }

    // Huruf yang mirip secara visual (u/v, rn/m, cl/d, ...): terima hanya bila
    // tepat satu kandidat kamus.
    final alt = _confusableFix(token);
    return alt == null ? w.text : '$lead$alt$tail';
  }

  /// Pasangan yang sangat mirip bernilai lebih tinggi.
  static const _strongPairs = {'uv', 'ao', 'ae', 'li', 'nh', 'rn:m', 'cl:d', 'vv:w', 'ii:u', 'oc'};

  static double _weight(String a, String b) {
    final k1 = '$a$b', k2 = '$b$a', k3 = '$a:$b', k4 = '$b:$a';
    return (_strongPairs.contains(k1) || _strongPairs.contains(k2) || _strongPairs.contains(k3) || _strongPairs.contains(k4))
        ? 1.0
        : 0.6;
  }

  /// Pengganti yang mirip secara visual, termasuk urutan dua huruf.
  static final Map<String, List<String>> _swaps = () {
    final map = <String, List<String>>{};
    void add(String a, String b) {
      map.putIfAbsent(a, () => []).add(b);
      map.putIfAbsent(b, () => []).add(a);
    }

    for (final p in _confusable) {
      add(p[0], p[1]);
    }
    add('rn', 'm');
    add('cl', 'd');
    add('vv', 'w');
    add('ii', 'u');
    return map;
  }();

  /// Menukar satu atau dua posisi dengan huruf mirip lalu mencari kata kamus.
  /// Null bila tidak ada kandidat atau hasilnya ambigu.
  String? _confusableFix(String token) {
    final scores = <String, double>{};

    List<(String, double)> single(String t) {
      final out = <(String, double)>[];
      for (var i = 0; i < t.length; i++) {
        for (final len in const [1, 2]) {
          if (i + len > t.length) continue;
          final seg = t.substring(i, i + len);
          for (final alt in _swaps[seg] ?? const <String>[]) {
            out.add((t.substring(0, i) + alt + t.substring(i + len), _weight(seg, alt)));
          }
        }
      }
      return out;
    }

    final first = single(token);
    for (final (c, wgt) in first) {
      if (c.length >= 4 && _words.contains(c)) {
        scores.update(c, (v) => math.max(v, wgt), ifAbsent: () => wgt);
      }
    }
    if (scores.isEmpty && token.length <= 12) {
      for (final (c, w1) in first) {
        for (final (d, w2) in single(c)) {
          if (d.length >= 4 && d != token && _words.contains(d)) {
            final sc = (w1 + w2) / 2 - 0.2;
            scores.update(d, (v) => math.max(v, sc), ifAbsent: () => sc);
          }
        }
      }
    }
    if (scores.isEmpty) return null;
    final ranked = scores.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    if (ranked.length > 1 && ranked[0].value - ranked[1].value < 0.15) return null;
    return ranked.first.key;
  }

  /// Mencari kandidat kamus berjarak satu suntingan dari [token]. Mengembalikan
  /// null bila tidak ada kandidat, skornya di bawah [minScore], atau ada
  /// kandidat lain yang skornya terlalu dekat (ambigu).
  String? _bestCandidate(String token, List<double?> sym, int leadLen, {required double minScore}) {
    double? symAt(int i) {
      final k = i + leadLen;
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

    if (scores.isEmpty) return null;
    final ranked = scores.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final best = ranked.first;
    if (best.value < minScore) return null;
    if (ranked.length > 1 && best.value - ranked[1].value < 0.3) return null;
    return best.key;
  }

  /// Kata fungsi yang berdiri sendiri; potongan seperti ini tidak boleh
  /// dilebur ke kata sebelah ("di kelas" tidak menjadi "dikelas").
  static const _functionWords = {
    'di', 'ke', 'dari', 'yang', 'dan', 'itu', 'ini', 'untuk', 'dengan', 'pada', 'atau', 'ada',
    'saya', 'aku', 'kamu', 'dia', 'kita', 'kami', 'akan', 'sudah', 'juga', 'tidak', 'bisa',
    'the', 'to', 'of', 'in', 'is', 'a', 'an', 'and', 'for', 'on', 'at', 'by', 'it', 'or', 'as',
    'be', 'are', 'was', 'we', 'he', 'she', 'you', 'i', 'my', 'me', 'no', 'so', 'if', 'do', 'up',
  };

  static final _lettersOnly = RegExp(r'^[A-Za-z]+$');
  static final _splitTail = RegExp(r'^([A-Za-z]+)([^A-Za-z0-9]*)$');

  /// Menyatukan kata yang terpotong akibat jarak antar-huruf pada tulisan
  /// tangan atau teks berjarak, misalnya "Sed ang" menjadi "Sedang" dan
  /// "d isable" menjadi "disable". Potongan digabung hanya bila hasilnya kata
  /// yang ada di kamus dan potongannya sendiri bukan kata yang utuh.
  OcrLine mergeFragments(OcrLine line) {
    final ws = line.words;
    if (ws.length < 2) return line;
    final lineH = _medianOf(ws.map((e) => e.height).toList());
    final out = <OcrWord>[];
    var changed = false;
    var i = 0;
    while (i < ws.length) {
      // Potongan awalan ganda, mis. "pr" di depan "Pr ak ikum".
      if (i + 1 < ws.length) {
        final a = ws[i].text, b = ws[i + 1].text;
        if (_lettersOnly.hasMatch(a) &&
            a.length <= 3 &&
            a.length <= b.length &&
            b.toLowerCase().startsWith(a.toLowerCase()) &&
            !_isKnown(a.toLowerCase()) &&
            _gap(ws[i], ws[i + 1]) <= 1.2 * lineH) {
          changed = true;
          i++;
          continue;
        }
      }

      OcrWord? merged;
      var used = 0;
      for (final k in const [4, 3, 2]) {
        if (i + k > ws.length) continue;
        final piece = ws.sublist(i, i + k);
        final r = _tryJoin(piece, lineH);
        if (r != null) {
          merged = r;
          used = k;
          break;
        }
      }
      if (merged != null) {
        out.add(merged);
        i += used;
        changed = true;
      } else {
        out.add(ws[i]);
        i++;
      }
    }
    return changed ? line.copyWith(text: out.map((e) => e.text).join(' '), words: out) : line;
  }

  OcrWord? _tryJoin(List<OcrWord> piece, double lineH) {
    // Semua potongan kecuali yang terakhir harus huruf murni; yang terakhir
    // boleh diikuti tanda baca.
    final tailMatch = _splitTail.firstMatch(piece.last.text);
    if (tailMatch == null) return null;
    for (var i = 0; i < piece.length - 1; i++) {
      if (!_lettersOnly.hasMatch(piece[i].text)) return null;
    }
    for (var i = 0; i + 1 < piece.length; i++) {
      if (_gap(piece[i], piece[i + 1]) > 1.2 * lineH) return null;
    }
    final parts = [
      for (var i = 0; i < piece.length - 1; i++) piece[i].text,
      tailMatch.group(1)!,
    ];
    final tail = tailMatch.group(2)!;
    final joined = parts.join().toLowerCase();
    if (joined.length < 4) return null;

    if (parts.any((p) => _functionWords.contains(p.toLowerCase()))) return null;
    final allKnown = parts.every((p) => p.length >= 2 && _isKnown(p.toLowerCase()));
    String? result;
    if (_isKnown(joined) && !allKnown) {
      result = joined;
    } else if (!_isKnown(joined) && piece.length >= 3 && joined.length >= 6 && !allKnown) {
      // Gabungan belum kata utuh karena ada huruf yang hilang pada tulisan
      // tangan: terima satu suntingan hanya bila semua potongan kurang yakin.
      if (piece.every((w) => w.confidence != null && w.confidence! < 0.85)) {
        result = _bestCandidate(joined, const [], 0, minScore: 0.5);
      }
    }
    if (result == null) return null;

    final first = parts.first;
    final cased = parts.every((p) => p == p.toUpperCase())
        ? result.toUpperCase()
        : (first[0] == first[0].toUpperCase() ? result[0].toUpperCase() + result.substring(1) : result);
    final confs = piece.map((e) => e.confidence).whereType<double>().toList();
    return OcrWord(
      text: '$cased$tail',
      corners: _unionBox(piece),
      confidence: confs.isEmpty ? null : confs.reduce(math.min),
    );
  }

  static double _gap(OcrWord a, OcrWord b) {
    final ca = a.center, cb = b.center;
    final dx = ca.x - cb.x, dy = ca.y - cb.y;
    return math.sqrt(dx * dx + dy * dy) - (a.width + b.width) / 2;
  }

  static double _medianOf(List<double> v) {
    if (v.isEmpty) return 0;
    final s = [...v]..sort();
    return s[s.length ~/ 2];
  }

  /// Kotak pembatas gabungan, searah dengan kata pertama.
  static List<math.Point<double>> _unionBox(List<OcrWord> ws) {
    final a = ws.first.corners;
    final dx = a[1].x - a[0].x, dy = a[1].y - a[0].y;
    final n = math.sqrt(dx * dx + dy * dy);
    if (n == 0) return a;
    final ux = dx / n, uy = dy / n, vx = -uy, vy = ux;
    var minS = double.infinity, maxS = -double.infinity;
    var minT = double.infinity, maxT = -double.infinity;
    for (final w in ws) {
      for (final p in w.corners) {
        final s = p.x * ux + p.y * uy, t = p.x * vx + p.y * vy;
        minS = math.min(minS, s);
        maxS = math.max(maxS, s);
        minT = math.min(minT, t);
        maxT = math.max(maxT, t);
      }
    }
    math.Point<double> at(double s, double t) => math.Point(s * ux + t * vx, s * uy + t * vy);
    return [at(minS, minT), at(maxS, minT), at(maxS, maxT), at(minS, maxT)];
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