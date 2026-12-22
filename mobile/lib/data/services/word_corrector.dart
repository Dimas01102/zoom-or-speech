import 'dart:math' as math;

import 'ocr_models.dart';

/// Koreksi kata hasil OCR berbasis kamus dan peringkat frekuensi.
class WordCorrector {
  WordCorrector(this._roots, this._rank);

  /// [roots]: kata dasar (satu per baris). [ranked]: daftar kata terurut dari
  /// yang paling umum (satu per baris); peringkat = nomor baris.
  factory WordCorrector.fromData({required String roots, required List<String> ranked}) {
    final rootSet = <String>{};
    for (final line in roots.split('\n')) {
      final w = line.trim();
      if (w.isNotEmpty) rootSet.add(w);
    }
    final rank = <String, int>{};
    for (final list in ranked) {
      var i = 0;
      for (final line in list.split('\n')) {
        final w = line.trim();
        if (w.isEmpty) continue;
        i++;
        final prev = rank[w];
        if (prev == null || i < prev) rank[w] = i;
      }
    }
    return WordCorrector(rootSet, rank);
  }

  final Set<String> _roots;
  final Map<String, int> _rank;

  static const _rootRank = 30000; // kata dasar yang tidak ada di daftar frekuensi
  static const _ruleRank = 35000; // sah menurut aturan imbuhan, tidak tercatat
  static const _unknownRank = 1 << 30;
  static const _commonRank = 20000; // sampai di sini dianggap kata umum
  static const _alphabet = 'abcdefghijklmnopqrstuvwxyz';

  bool _attested(String w) => _rank.containsKey(w) || _roots.contains(w);

  int _attestedRank(String w) => _rank[w] ?? (_roots.contains(w) ? _rootRank : _unknownRank);

  int _rankOf(String w) {
    final r = _attestedRank(w);
    if (r < _unknownRank) return r;
    return _isAffixed(w, 0) ? _ruleRank : _unknownRank;
  }

  bool _isKnown(String w) => _rankOf(w) < _unknownRank;

  // ---- Biaya pertukaran huruf ------------------------------------------

  static const _strong = {'uv', 'ao', 'ae', 'li', 'lj', 'ij', 'nh', 'oc', 'ec'};
  static const _weak = {'vw', 'uw', 'hb', 'hk', 'nm', 'nr', 'oe', 'lt', 'gq', 'gy', 'pq', 'ft', 'bd', 'sz', 'ay', 'vy', 'uy'};

  static double _pairCost(String a, String b) {
    final k = a + b, r = b + a;
    if (_strong.contains(k) || _strong.contains(r)) return 0.2;
    if (_weak.contains(k) || _weak.contains(r)) return 0.4;
    return 1.0;
  }

  /// Pengganti yang mirip secara visual (huruf tunggal dan urutan dua huruf).
  static final Map<String, List<(String, double)>> _swaps = () {
    final map = <String, List<(String, double)>>{};
    void add(String a, String b, double c) {
      map.putIfAbsent(a, () => []).add((b, c));
      map.putIfAbsent(b, () => []).add((a, c));
    }

    for (final p in [..._strong, ..._weak]) {
      add(p[0], p[1], _pairCost(p[0], p[1]));
    }
    add('rn', 'm', 0.2);
    add('cl', 'd', 0.2);
    add('vv', 'w', 0.2);
    add('ii', 'u', 0.2);
    return map;
  }();

  // ---- Koreksi ----------------------------------------------------------

  OcrLine correctLine(OcrLine line, {double maxConfidence = 0.96}) {
    if (line.words.isEmpty) return line;
    var changed = false;
    final out = <OcrWord>[];
    for (final w in line.words) {
      // Tanpa skor keyakinan (iOS), hanya kata yang tidak dikenal yang diperiksa.
      final conf = w.confidence ?? 0.9;
      if (conf >= maxConfidence) {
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

  static const _digitToLetter = {'0': 'o', '1': 'l', '5': 's', '4': 'a', '8': 'b', '6': 'g'};

  // Hasil koreksi per kata; kata yang sama muncul lagi tiap percobaan OCR.
  final Map<String, String> _cache = {};

  String correctWord(OcrWord w) {
    final key = '${w.text}|${((w.confidence ?? 0.9) * 20).round()}|'
        '${w.symbolConfidences.map((c) => c == null ? '-' : (c * 10).round()).join()}';
    final hit = _cache[key];
    if (hit != null) return hit;
    final result = _correct(w);
    if (_cache.length > 3000) _cache.clear();
    return _cache[key] = result;
  }

  String _correct(OcrWord w) {
    final m = RegExp(r'^([^\p{L}\p{N}]*)(.*?)([^\p{L}\p{N}]*)$', unicode: true).firstMatch(w.text);
    if (m == null) return w.text;
    final lead = m.group(1)!, core = m.group(2)!, tail = m.group(3)!;
    if (core.length < 2 || core.length > 16) return w.text;
    final conf = w.confidence ?? 0.9;

    // Angka yang tercampur O, l, atau I ("2O26" -> "2026").
    if (RegExp(r'\d').hasMatch(core) && RegExp(r'^[\dOolI|]+$').hasMatch(core)) {
      final fixed = core.replaceAll(RegExp(r'[Oo]'), '0').replaceAll(RegExp(r'[lI|]'), '1');
      return '$lead$fixed$tail';
    }
    if (core.length < 4) return w.text;

    // Angka yang menyusup di antara huruf ("b4han" -> "bahan").
    if (RegExp(r'\d').hasMatch(core)) {
      final digits = RegExp(r'\d').allMatches(core).length;
      if (digits > core.length * 0.4) return w.text;
      final mapped = core.split('').map((c) => _digitToLetter[c] ?? c).join();
      if (RegExp(r'^[a-z]+$').hasMatch(mapped) && _isKnown(mapped)) return '$lead$mapped$tail';
      return w.text;
    }

    // Huruf kapital nyasar di tengah kata ("sEdang" -> "sedang").
    if (RegExp(r'^[a-z]+[A-Z]+[a-z]*$').hasMatch(core) && _rankOf(core.toLowerCase()) <= 8000) {
      return '$lead${core.toLowerCase()}$tail';
    }

    final capitalized = RegExp(r'^[A-Z][a-z]+$').hasMatch(core);
    if (!capitalized && !RegExp(r'^[a-z]+$').hasMatch(core)) return w.text; // singkatan, kata campuran

    final lower = core.toLowerCase();
    final tokRank = _rankOf(lower);
    if (tokRank <= _commonRank) return w.text; // kata umum: percaya hasil baca
    final rare = tokRank < _unknownRank; // sah tetapi jarang
    if (conf >= (rare ? 0.93 : 0.95)) return w.text;

    final best = _repair(
      lower,
      w.symbolConfidences,
      lead.length,
      maxCost: capitalized ? 0.3 : (rare ? 0.45 : 1.0),
      maxRank: capitalized ? 5000 : (rare ? 8000 : _unknownRank - 1),
      useSymbols: !capitalized,
    );
    if (best == null) return w.text;
    final cased = capitalized ? best[0].toUpperCase() + best.substring(1) : best;
    return '$lead$cased$tail';
  }

  /// Kata kamus terdekat dari [t] menurut biaya suntingan visual. Null bila
  /// tidak ada kandidat yang memenuhi batas atau hasilnya ambigu.
  String? _repair(
    String t,
    List<double?> sym,
    int leadLen, {
    required double maxCost,
    required int maxRank,
    bool useSymbols = true,
  }) {
    final scored = <(String, double)>[];
    _neighbors(t, useSymbols ? sym : const [], leadLen, maxCost).forEach((c, cost) {
      if (c.length < 4 || c == t) return;
      final r = _attestedRank(c);
      if (r >= _unknownRank || r > maxRank) return;
      final bonus = 0.05 * (math.log(60000 / (r + 1)) / math.ln10); // kata umum diutamakan
      scored.add((c, cost - bonus));
    });
    if (scored.isEmpty) return null;
    scored.sort((a, b) => a.$2.compareTo(b.$2));
    // Pertukaran huruf mirip cukup tegas; sisip/hapus/penggantian bebas
    // ambigu (terutama pada kata pendek), jadi butuh selisih bukti lebih besar.
    final cheap = scored.first.$2 <= 0.3;
    if (!cheap && t.length < 6) return null;
    final margin = cheap ? 0.1 : 0.3;
    if (scored.length > 1 && scored[1].$2 - scored[0].$2 < margin) return null;
    return scored.first.$1;
  }

  /// Seluruh variasi [t] dengan biaya <= [maxCost]: pertukaran huruf mirip
  /// (satu atau dua kali), penggantian bebas, penyisipan, penghapusan, dan
  /// pertukaran huruf bersebelahan. Skor keyakinan huruf menggeser biayanya.
  Map<String, double> _neighbors(String t, List<double?> sym, int leadLen, double maxCost) {
    final out = <String, double>{};
    void put(String c, double cost) {
      if (cost > maxCost) return;
      final p = out[c];
      if (p == null || cost < p) out[c] = cost;
    }

    double adj(int i, double cost) {
      final k = i + leadLen;
      final sc = (k >= 0 && k < sym.length) ? sym[k] : null;
      if (sc == null) return cost;
      if (sc < 0.7) return cost * 0.6;
      if (sc > 0.95) return cost + 0.3;
      return cost;
    }

    final n = t.length;
    final first = <(String, double)>[];
    for (var i = 0; i < n; i++) {
      for (final len in const [1, 2]) {
        if (i + len > n) continue;
        for (final (alt, c) in _swaps[t.substring(i, i + len)] ?? const <(String, double)>[]) {
          first.add((t.substring(0, i) + alt + t.substring(i + len), adj(i, c)));
        }
      }
      for (final ch in _alphabet.split('')) {
        if (ch == t[i]) continue;
        first.add((t.substring(0, i) + ch + t.substring(i + 1), adj(i, _pairCost(t[i], ch))));
      }
      first.add((t.substring(0, i) + t.substring(i + 1), adj(i, 0.7)));
      if (i + 1 < n) first.add((t.substring(0, i) + t[i + 1] + t[i] + t.substring(i + 2), 0.6));
    }
    for (var i = 0; i <= n; i++) {
      for (final ch in _alphabet.split('')) {
        first.add((t.substring(0, i) + ch + t.substring(i), adj(math.min(i, n - 1), 0.7)));
      }
    }
    for (final (c, cost) in first) {
      put(c, cost);
    }

    // Kesalahan kedua: hanya huruf mirip, dari variasi yang masih murah.
    for (final (c, cost) in first) {
      if (cost > 0.9) continue;
      for (var i = 0; i < c.length; i++) {
        for (final len in const [1, 2]) {
          if (i + len > c.length) continue;
          for (final (alt, sc) in _swaps[c.substring(i, i + len)] ?? const <(String, double)>[]) {
            put(c.substring(0, i) + alt + c.substring(i + len), cost + sc);
          }
        }
      }
    }
    return out;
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
        result = _repair(joined, const [], 0, maxCost: 0.9, maxRank: _ruleRank);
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


  static const _prefixes = <(String, List<String>)>[
    ('memper', ['']), ('diper', ['']), ('meng', ['', 'k']), ('meny', ['s']),
    ('men', ['', 't']), ('mem', ['', 'p']), ('me', ['']), ('peng', ['', 'k']),
    ('peny', ['s']), ('pen', ['', 't']), ('pem', ['', 'p']), ('pe', ['']),
    ('ber', ['']), ('bel', ['']), ('pel', ['']), ('ter', ['']), ('per', ['']), ('di', ['']),
    ('ke', ['']), ('se', ['']),
  ];
  static const _suffixes = ['', 'kan', 'an', 'i', 'nya', 'lah', 'kah', 'ku', 'mu', 'pun'];

  /// Memeriksa apakah kata merupakan bentuk berimbuhan dari kata dasar kamus.
  bool _isAffixed(String w, int depth) {
    for (final suf in _suffixes) {
      if (suf.isNotEmpty && !w.endsWith(suf)) continue;
      final stem = suf.isEmpty ? w : w.substring(0, w.length - suf.length);
      if (suf.isNotEmpty && stem.length >= 3 && _attested(stem)) return true;
      for (final (p, restores) in _prefixes) {
        if (!stem.startsWith(p)) continue;
        final rest = stem.substring(p.length);
        if (rest.length < 3) continue;
        for (final r in restores) {
          final root = r + rest;
          if (_attested(root)) return true;
          if (depth < 1 && _isAffixed(root, depth + 1)) return true;
        }
      }
    }
    return false;
  }

}