import 'dart:math' as math;

import 'ocr_models.dart';

export 'ocr_models.dart';

class LayoutResult {
  const LayoutResult({
    required this.text,
    required this.score,
    required this.avgConfidence,
    required this.chars,
    required this.alnumRatio,
  });

  static const empty = LayoutResult(
    text: '',
    score: 0,
    avgConfidence: 0,
    chars: 0,
    alnumRatio: 0,
  );

  final String text;

  /// Nilai pembanding antar-percobaan OCR. Semakin besar semakin baik.
  final double score;
  final double avgConfidence;
  final int chars;
  final double alnumRatio;

  bool get isEmpty => text.trim().isEmpty;

  /// Bernilai true bila hasil sudah memadai dan percobaan lanjutan tidak perlu.
  bool get isGood => chars >= 3 && avgConfidence >= 0.72 && alnumRatio >= 0.6;
}

class _Item {
  _Item({
    required this.text,
    required this.conf,
    required this.cx,
    required this.cy,
    required this.w,
    required this.h,
    required this.size,
    required this.clipped,
  });

  final String text;
  final double? conf;
  final double cx, cy, w, h; // koordinat setelah koreksi kemiringan
  final double size; // ukuran huruf untuk membandingkan skala
  final bool clipped;

  double get x0 => cx - w / 2;
  double get x1 => cx + w / 2;
  double get y0 => cy - h / 2;
  double get y1 => cy + h / 2;
  int get len => text.length;
}

final _alnum = RegExp(r'[\p{L}\p{N}]', unicode: true);

int _alnumCount(String s) => _alnum.allMatches(s).length;

double _median(List<double> v) {
  if (v.isEmpty) return 0;
  final s = [...v]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
}

/// Menyusun baris OCR mentah menjadi teks dengan urutan yang sesuai tampilan
/// pada foto.
///
/// Tahapan pemrosesan:
///  1. Membersihkan baris: menormalkan spasi, membuang ikon dan derau
///     (lingkaran, kurung, simbol), mengambil angka yang berada di dalam
///     lingkaran, serta merapatkan huruf yang ditulis berjarak ("P U S H").
///  2. Memfilter baris di luar area pratinjau yang terlihat pengguna.
///  3. Mengoreksi kemiringan berdasarkan sudut baca dominan.
///  4. Mengelompokkan baris yang berdekatan, lalu memilih kelompok utama
///     berdasarkan ukuran teks dan kedekatan dengan titik fokus.
///  5. Menggabungkan baris yang sejajar, misalnya "nama:" dan "dimas" menjadi
///     "nama: dimas", lalu mengurutkannya dari atas ke bawah.
///  6. Menggabungkan huruf yang tersusun vertikal menjadi satu kata.
///
/// Isi teks tidak dimodifikasi, kecuali pada pembersihan ikon dan huruf
/// berjarak pada tahap pertama.
class TextLayoutAnalyzer {
  static LayoutResult analyze(
    List<OcrLine> raw, {
    double? imageW,
    double? imageH,
    double? viewportAspect,
    double? focusX, // rentang 0..1, relatif terhadap area pratinjau
    double? focusY,
    bool relaxed = false,
  }) {
    return _run(raw, imageW, imageH, viewportAspect, focusX, focusY, relaxed);
  }

  /// Sudut baca dominan dalam derajat (-180..180]. Nol berarti teks tegak,
  /// positif berarti arah baca miring ke bawah (searah jarum jam).
  static double dominantAngle(List<OcrLine> lines) {
    double sx = 0, sy = 0;
    for (final l in lines) {
      if (l.corners.length != 4 || l.isVerticalStack) continue;
      final dx = l.corners[1].x - l.corners[0].x;
      final dy = l.corners[1].y - l.corners[0].y;
      final n = math.sqrt(dx * dx + dy * dy);
      if (n == 0) continue;
      sx += dx / n * l.text.length;
      sy += dy / n * l.text.length;
    }
    if (sx == 0 && sy == 0) return 0;
    return math.atan2(sy, sx) * 180 / math.pi;
  }


  static final _wrapped = RegExp(r'^[\(\[\{<]\s*([A-Za-z0-9]{1,2})\s*[\)\]\}>]$');
  static final _prefixed = RegExp(r'^[Oo0Q©®]\s?(\d{1,2})$');
  static final _suffixed = RegExp(r'^(\d{1,2})\s?[Oo0Q]$');
  static final _letterOnly = RegExp(r'^\p{L}$', unicode: true);
  static const _circleLetters = {'O', 'o', '0', 'Q'};

  static bool _squarish(double w, double h) {
    if (h <= 0) return false;
    final r = w / h;
    return r >= 0.55 && r <= 1.8;
  }

  /// Membersihkan baris mentah: menormalkan spasi, membuang ikon dan derau,
  /// serta merapikan huruf yang ditulis berjarak.
  static List<OcrLine> _clean(List<OcrLine> raw, {bool relaxed = false}) {
    final valid = raw.where((l) => l.corners.length == 4 && l.text.trim().isNotEmpty).toList();
    if (valid.isEmpty) return const [];
    if (relaxed) {
      return [for (final l in valid) l.copyWith(text: l.text.replaceAll(RegExp(r'\s+'), ' ').trim())];
    }
    final medH = _median(valid.map((l) => l.size).toList());

    final out = <OcrLine>[];
    for (var idx = 0; idx < valid.length; idx++) {
      final line = _cleanLine(valid[idx], medH, valid, idx);
      if (line != null) out.add(line);
    }
    return out;
  }

  static OcrLine? _cleanLine(OcrLine l, double medH, List<OcrLine> all, int selfIndex) {
    var text = l.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isEmpty) return null;
    var words = l.words;
    var corners = l.corners;

    // Ikon di awal atau akhir baris (lingkaran, kurung, simbol berukuran besar).
    if (words.length >= 2) {
      final ws = [...words];
      var changed = false;
      bool tall(OcrWord a, List<OcrWord> rest) =>
          a.height >= 1.2 * _median(rest.map((e) => e.height).toList());
      bool iconWord(OcrWord a, List<OcrWord> rest) {
        final t = a.text.trim();
        final shapeLike = _circleLetters.contains(t) || (_alnumCount(t) == 0 && t.isNotEmpty);
        return shapeLike && _squarish(a.width, a.height) && tall(a, rest);
      }

      String? inner(OcrWord a, List<OcrWord> rest) {
        if (!_squarish(a.width, a.height) || !tall(a, rest)) return null;
        final t = a.text.trim();
        return _wrapped.firstMatch(t)?.group(1) ?? _prefixed.firstMatch(t)?.group(1) ?? _suffixed.firstMatch(t)?.group(1);
      }

      for (var side = 0; side < 2; side++) {
        if (ws.length < 2) break;
        final isFirst = side == 0;
        final w = isFirst ? ws.first : ws.last;
        final rest = isFirst ? ws.sublist(1) : ws.sublist(0, ws.length - 1);
        if (iconWord(w, rest)) {
          isFirst ? ws.removeAt(0) : ws.removeLast();
          changed = true;
        } else {
          final extracted = inner(w, rest);
          if (extracted != null) {
            final replaced = w.copyWith(text: extracted);
            isFirst ? ws[0] = replaced : ws[ws.length - 1] = replaced;
            changed = true;
          }
        }
      }
      if (changed) {
        words = ws;
        text = ws.map((e) => e.text).join(' ');
        corners = _unionCorners(ws, l.corners);
      }
    }

    final lw = _lineDist(corners[0], corners[1]);
    final lh = _lineDist(corners[0], corners[3]);
    final squarish = _squarish(lw, lh);

    // Simbol atau tanda baca saja (garis, bingkai, tanda seru dalam ikon).
    if (_alnumCount(text) == 0 && text.length <= 4) return null;

    // Lingkaran tunggal yang terbaca sebagai huruf O atau angka 0.
    if (text.length == 1 && _circleLetters.contains(text) && squarish && !_inVerticalStack(corners, all, selfIndex)) {
      final tallLine = lh >= 1.2 * medH && all.length > 1;
      if (tallLine || _isolated(corners, all, selfIndex)) return null;
    }

    // Angka di dalam lingkaran atau kurung: ambil angkanya saja.
    if (squarish && text.length <= 5) {
      final m = _wrapped.firstMatch(text) ?? _prefixed.firstMatch(text) ?? _suffixed.firstMatch(text);
      if (m != null) {
        text = m.group(1)!;
        words = const [];
      }
    }

    // Keyakinan rendah pada teks yang sangat pendek umumnya derau atau ikon.
    final conf = l.confidence;
    if (text.length <= 2 &&
        conf != null &&
        conf < 0.35 &&
        !RegExp(r'^\d+$').hasMatch(text) &&
        !_inLetterGroup(corners, all, selfIndex)) {
      return null;
    }

    // Huruf yang ditulis berjarak ("P U S H") dirapatkan menjadi kata.
    text = _collapseSpaced(text, words);

    return l.copyWith(text: text, corners: corners, words: words);
  }

  static double _lineDist(math.Point<double> a, math.Point<double> b) {
    final dx = a.x - b.x, dy = a.y - b.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Bernilai true bila huruf ini bagian dari kelompok huruf tunggal, baik
  /// bertumpuk vertikal maupun berjajar pada satu baris ("P U S H").
  static bool _inLetterGroup(List<math.Point<double>> c, List<OcrLine> all, int selfIndex) {
    if (_inVerticalStack(c, all, selfIndex)) return true;
    final ctr = centerOf(c);
    final h = _lineDist(c[0], c[3]);
    for (var i = 0; i < all.length; i++) {
      if (i == selfIndex) continue;
      final o = all[i];
      if (o.text.trim().length != 1 || !_letterOnly.hasMatch(o.text.trim())) continue;
      final ratio = o.height / h;
      if (ratio < 0.6 || ratio > 1.65) continue;
      final oc = o.center;
      if ((oc.y - ctr.y).abs() <= 0.6 * h && (oc.x - ctr.x).abs() <= 3.0 * h) return true;
    }
    return false;
  }

  /// Bernilai true bila ada huruf tunggal lain berukuran serupa yang sejajar
  /// secara vertikal, yaitu bagian dari tulisan bertumpuk seperti D-O-R-O-N-G.
  static bool _inVerticalStack(List<math.Point<double>> c, List<OcrLine> all, int selfIndex) {
    final ctr = centerOf(c);
    final h = _lineDist(c[0], c[3]);
    for (var i = 0; i < all.length; i++) {
      if (i == selfIndex) continue;
      final o = all[i];
      if (o.text.trim().length != 1 || !_letterOnly.hasMatch(o.text.trim())) continue;
      final ratio = o.height / h;
      if (ratio < 0.6 || ratio > 1.65) continue;
      final oc = o.center;
      if ((oc.x - ctr.x).abs() <= 0.6 * h && (oc.y - ctr.y).abs() <= 2.6 * h) return true;
    }
    return false;
  }

  /// Bernilai true bila tidak ada baris lain pada baris visual yang sama.
  static bool _isolated(List<math.Point<double>> c, List<OcrLine> all, int selfIndex) {
    final cy = centerOf(c).y, cx = centerOf(c).x;
    final h = _lineDist(c[0], c[3]);
    for (var i = 0; i < all.length; i++) {
      if (i == selfIndex) continue;
      final o = all[i];
      final oc = o.center;
      if ((oc.y - cy).abs() <= 0.6 * math.max(h, o.height) && (oc.x - cx).abs() <= 2.5 * h + o.width / 2) {
        return false;
      }
    }
    return true;
  }

  /// Kotak pembatas baru (searah garis) dari sekumpulan kata.
  static List<math.Point<double>> _unionCorners(List<OcrWord> ws, List<math.Point<double>> lineCorners) {
    final dx = lineCorners[1].x - lineCorners[0].x;
    final dy = lineCorners[1].y - lineCorners[0].y;
    final n = math.sqrt(dx * dx + dy * dy);
    if (n == 0) return lineCorners;
    final ux = dx / n, uy = dy / n;
    final vx = -uy, vy = ux;
    var minS = double.infinity, maxS = -double.infinity;
    var minT = double.infinity, maxT = -double.infinity;
    for (final w in ws) {
      for (final p in w.corners) {
        final s = p.x * ux + p.y * uy;
        final t = p.x * vx + p.y * vy;
        minS = math.min(minS, s);
        maxS = math.max(maxS, s);
        minT = math.min(minT, t);
        maxT = math.max(maxT, t);
      }
    }
    math.Point<double> at(double s, double t) => math.Point(s * ux + t * vx, s * uy + t * vy);
    return [at(minS, minT), at(maxS, minT), at(maxS, maxT), at(minS, maxT)];
  }

  /// Menggabungkan huruf tunggal yang dipisahkan spasi. Batas kata ditentukan
  /// dari jarak antar-elemen bila tersedia.
  static String _collapseSpaced(String text, List<OcrWord> words) {
    final tokens = text.split(' ');
    if (tokens.length < 3 || !tokens.every(_letterOnly.hasMatch)) return text;
    if (words.length != tokens.length) return tokens.join();

    final gaps = <double>[];
    for (var i = 0; i + 1 < words.length; i++) {
      final a = words[i], b = words[i + 1];
      gaps.add(_lineDist(a.center, b.center) - (a.width + b.width) / 2);
    }
    final med = _median(gaps);
    final limit = math.max(med * 2.2, 0.35 * _median(words.map((e) => e.height).toList()));
    final buf = StringBuffer(words.first.text);
    for (var i = 0; i < gaps.length; i++) {
      if (gaps[i] > limit && gaps[i] > 1.2 * med) buf.write(' ');
      buf.write(words[i + 1].text);
    }
    return buf.toString();
  }

  static LayoutResult _run(
    List<OcrLine> rawIn,
    double? imageW,
    double? imageH,
    double? viewportAspect,
    double? focusX,
    double? focusY,
    bool relaxed,
  ) {
    var lines = _clean(rawIn, relaxed: relaxed);
    if (lines.isEmpty) return LayoutResult.empty;

    // Dimensi gambar. Jika tidak tersedia, digunakan batas terluar teks.
    double minX = double.infinity, minY = double.infinity;
    double maxX = -double.infinity, maxY = -double.infinity;
    for (final l in lines) {
      for (final p in l.corners) {
        minX = math.min(minX, p.x);
        minY = math.min(minY, p.y);
        maxX = math.max(maxX, p.x);
        maxY = math.max(maxY, p.y);
      }
    }
    final known = imageW != null && imageH != null && imageW > 0 && imageH > 0;
    final W = known ? imageW : maxX - minX;
    final H = known ? imageH : maxY - minY;
    final ox = known ? 0.0 : minX;
    final oy = known ? 0.0 : minY;

    // Area yang terlihat pengguna (pratinjau dipotong dengan BoxFit.cover).
    var vx0 = ox, vy0 = oy, vx1 = ox + W, vy1 = oy + H;
    if (!relaxed && known && viewportAspect != null && viewportAspect > 0) {
      final imgAspect = W / H;
      if (imgAspect > viewportAspect) {
        final visW = H * viewportAspect;
        vx0 = (W - visW) / 2;
        vx1 = vx0 + visW;
      } else {
        final visH = W / viewportAspect;
        vy0 = (H - visH) / 2;
        vy1 = vy0 + visH;
      }
      final mx = (vx1 - vx0) * 0.015, my = (vy1 - vy0) * 0.015;
      final inside = lines.where((l) {
        final c = _center(l);
        return c.x >= vx0 - mx && c.x <= vx1 + mx && c.y >= vy0 - my && c.y <= vy1 + my;
      }).toList();
      if (inside.isNotEmpty) lines = inside; // abaikan filter bila seluruh baris tersaring
    }
    final visW = vx1 - vx0, visH = vy1 - vy0;

    // Sudut baca dominan, dibobot menurut panjang teks.
    double sx = 0, sy = 0;
    for (final l in lines) {
      final dx = l.corners[1].x - l.corners[0].x;
      final dy = l.corners[1].y - l.corners[0].y;
      final n = math.sqrt(dx * dx + dy * dy);
      if (n == 0) continue;
      sx += dx / n * l.text.length;
      sy += dy / n * l.text.length;
    }
    var ang = math.atan2(sy, sx);
    if (ang.abs() < 2.5 * math.pi / 180) ang = 0;
    final ux = math.cos(ang), uy = math.sin(ang);
    final vxd = -math.sin(ang), vyd = math.cos(ang);

    final edge = 0.015 * math.min(visW, visH);
    final items = <_Item>[];
    for (final l in lines) {
      final c = _center(l);
      final w = _dist(l.corners[0], l.corners[1]);
      final h = _dist(l.corners[0], l.corners[3]);
      if (h <= 0 || w <= 0) continue;
      var bx0 = double.infinity, by0 = double.infinity;
      var bx1 = -double.infinity, by1 = -double.infinity;
      for (final p in l.corners) {
        bx0 = math.min(bx0, p.x);
        by0 = math.min(by0, p.y);
        bx1 = math.max(bx1, p.x);
        by1 = math.max(by1, p.y);
      }
      final clipped = bx0 <= vx0 + edge || by0 <= vy0 + edge || bx1 >= vx1 - edge || by1 >= vy1 - edge;
      items.add(_Item(
        text: l.text,
        conf: l.confidence,
        cx: c.x * ux + c.y * uy,
        cy: c.x * vxd + c.y * vyd,
        w: w,
        h: h,
        size: l.isVerticalStack ? w : h,
        clipped: known ? clipped : false,
      ));
    }
    if (items.isEmpty) return LayoutResult.empty;

    // Titik fokus: titik ketuk pengguna, atau pusat area yang terlihat.
    final fxImg = vx0 + (focusX ?? 0.5) * visW;
    final fyImg = vy0 + (focusY ?? 0.5) * visH;
    final fx = fxImg * ux + fyImg * uy;
    final fy = fxImg * vxd + fyImg * vyd;
    final diag = math.sqrt(visW * visW + visH * visH);

    // Pengelompokan baris yang berdekatan (paragraf atau blok teks).
    final n = items.length;
    final parent = List<int>.generate(n, (i) => i);
    int find(int i) {
      while (parent[i] != i) {
        parent[i] = parent[parent[i]];
        i = parent[i];
      }
      return i;
    }

    for (var i = 0; i < n; i++) {
      for (var j = i + 1; j < n; j++) {
        final a = items[i], b = items[j];
        final hmax = math.max(a.size, b.size), hmin = math.min(a.size, b.size);
        if (hmax / hmin > 2.4) continue;
        final vOverlap = math.min(a.y1, b.y1) - math.max(a.y0, b.y0);
        final hGap = math.max(a.x0, b.x0) - math.min(a.x1, b.x1);
        final vGap = math.max(a.y0, b.y0) - math.min(a.y1, b.y1);
        final sameRow = vOverlap >= 0.5 * hmin && hGap <= 3.0 * hmax;
        final stacked = hGap <= 0.5 * hmax && vGap <= 1.8 * hmax;
        if (sameRow || stacked) parent[find(i)] = find(j);
      }
    }
    final groups = <int, List<_Item>>{};
    for (var i = 0; i < n; i++) {
      groups.putIfAbsent(find(i), () => []).add(items[i]);
    }

    // Pemilihan kelompok utama berdasarkan luas teks dan jarak ke titik fokus.
    final infos = <_Cluster>[];
    for (final g in groups.values) {
      infos.add(_Cluster.of(g, fx, fy, diag));
    }
    infos.sort((a, b) => b.score.compareTo(a.score));
    final main = infos.first;

    final keptItems = <_Item>[];
    for (final c in infos) {
      if (identical(c, main)) {
        keptItems.addAll(c.items);
        continue;
      }
      final ratio = c.medH / main.medH;
      final stray = (ratio < 0.6 && c.prox < 0.6) ||
          (c.clippedFraction >= 0.5 && ratio < 0.9) ||
          (c.prox < 0.05 && ratio < 1.0);
      if (relaxed || !stray) keptItems.addAll(c.items);
    }
    // Baris berukuran kecil dengan tingkat keyakinan rendah dianggap derau latar.
    var finalItems = keptItems;
    if (keptItems.length >= 3) {
      finalItems = keptItems.where((it) {
        final r = it.size / main.medH;
        return !(r < 0.45 && it.conf != null && it.conf! < 0.6);
      }).toList();
      if (finalItems.isEmpty) finalItems = keptItems;
    }

    // Penyusunan baris: baris sejajar digabung, diurutkan dari atas ke bawah.
    finalItems.sort((a, b) => a.cy.compareTo(b.cy));
    final rows = <_Row>[];
    for (final it in finalItems) {
      _Row? target;
      for (var k = rows.length - 1; k >= 0 && k >= rows.length - 3; k--) {
        final r = rows[k];
        final ov = math.min(r.y1, it.y1) - math.max(r.y0, it.y0);
        if (ov >= 0.5 * math.min(r.h, it.h)) {
          target = r;
          break;
        }
      }
      if (target == null) {
        rows.add(_Row()..add(it));
      } else {
        target.add(it);
      }
    }

    // Huruf tersusun vertikal (contoh: D, O, R, O, N, G) digabung menjadi satu kata.
    final merged = <_Row>[];
    var ri = 0;
    while (ri < rows.length) {
      if (rows[ri].isSingleChar) {
        var j = ri + 1;
        while (j < rows.length &&
            rows[j].isSingleChar &&
            (rows[j].cx - rows[ri].cx).abs() <= 0.6 * math.max(rows[ri].h, rows[j].h) &&
            rows[j].y0 - rows[j - 1].y1 <= 1.5 * math.max(rows[j].h, rows[j - 1].h)) {
          j++;
        }
        if (j - ri >= 2) {
          final r = _Row();
          for (var k = ri; k < j; k++) {
            r.addText(rows[k].items.first.text, rows[k].items.first);
          }
          r.joinNoSpace = true;
          merged.add(r);
          ri = j;
          continue;
        }
      }
      merged.add(rows[ri]);
      ri++;
    }

    final text = merged.map((r) => r.text).join('\n').trim();
    if (text.isEmpty) return LayoutResult.empty;

    double wSum = 0, cSum = 0;
    var chars = 0, an = 0;
    for (final it in finalItems) {
      final c = _alnumCount(it.text);
      chars += c;
      an += c;
      final conf = it.conf ?? 0.7;
      wSum += it.len;
      cSum += conf * it.len;
    }
    final avgConf = wSum == 0 ? 0.0 : cSum / wSum;
    final totalLen = finalItems.fold<int>(0, (s, e) => s + e.len);
    return LayoutResult(
      text: text,
      score: chars * avgConf,
      avgConfidence: avgConf,
      chars: chars,
      alnumRatio: totalLen == 0 ? 0 : an / totalLen,
    );
  }

  /// Menggabungkan item satu baris. Huruf tunggal yang berjajar dengan jarak
  /// teratur (misalnya "P", "U", "S", "H") disatukan menjadi satu kata.
  static String _joinItems(List<_Item> items) {
    final out = StringBuffer();
    void emit(String t) {
      if (out.isNotEmpty) out.write(' ');
      out.write(t);
    }

    var i = 0;
    while (i < items.length) {
      var j = i;
      while (j < items.length && _letterOnly.hasMatch(items[j].text)) {
        if (j > i) {
          final gap = items[j].x0 - items[j - 1].x1;
          final h = math.max(items[j].h, items[j - 1].h);
          if (gap > 1.8 * h) break;
        }
        j++;
      }
      if (j - i >= 3) {
        final gaps = <double>[
          for (var k = i + 1; k < j; k++) items[k].x0 - items[k - 1].x1,
        ];
        final med = _median(gaps);
        final h = _median(items.sublist(i, j).map((e) => e.h).toList());
        final limit = math.max(med * 2.2, 0.35 * h);
        final buf = StringBuffer(items[i].text);
        for (var k = i + 1; k < j; k++) {
          final gap = items[k].x0 - items[k - 1].x1;
          if (gap > limit && gap > 1.2 * med) buf.write(' ');
          buf.write(items[k].text);
        }
        emit(buf.toString());
        i = j;
      } else {
        emit(items[i].text);
        i++;
      }
    }
    return out.toString();
  }

  static math.Point<double> _center(OcrLine l) {
    var x = 0.0, y = 0.0;
    for (final p in l.corners) {
      x += p.x;
      y += p.y;
    }
    return math.Point(x / 4, y / 4);
  }

  static double _dist(math.Point<double> a, math.Point<double> b) {
    final dx = a.x - b.x, dy = a.y - b.y;
    return math.sqrt(dx * dx + dy * dy);
  }
}

class _Cluster {
  _Cluster(this.items, this.medH, this.prox, this.score, this.clippedFraction);

  final List<_Item> items;
  final double medH, prox, score, clippedFraction;

  static _Cluster of(List<_Item> g, double fx, double fy, double diag) {
    var x0 = double.infinity, y0 = double.infinity;
    var x1 = -double.infinity, y1 = -double.infinity;
    var mass = 0.0;
    var clipped = 0;
    for (final it in g) {
      x0 = math.min(x0, it.x0);
      y0 = math.min(y0, it.y0);
      x1 = math.max(x1, it.x1);
      y1 = math.max(y1, it.y1);
      mass += it.w * it.h;
      if (it.clipped) clipped++;
    }
    final dx = math.max(0.0, math.max(x0 - fx, fx - x1));
    final dy = math.max(0.0, math.max(y0 - fy, fy - y1));
    final d = math.sqrt(dx * dx + dy * dy);
    final sigma = 0.25 * diag;
    final prox = math.exp(-(d * d) / (2 * sigma * sigma));
    return _Cluster(
      g,
      _median(g.map((e) => e.size).toList()),
      prox,
      mass * (0.25 + 0.75 * prox),
      clipped / g.length,
    );
  }
}

class _Row {
  final List<_Item> items = [];
  final List<String> _texts = [];
  bool joinNoSpace = false;
  double y0 = double.infinity, y1 = -double.infinity;
  double _cxSum = 0;

  void add(_Item it) {
    items.add(it);
    y0 = math.min(y0, it.y0);
    y1 = math.max(y1, it.y1);
    _cxSum += it.cx;
  }

  void addText(String t, _Item it) {
    _texts.add(t);
    y0 = math.min(y0, it.y0);
    y1 = math.max(y1, it.y1);
    _cxSum += it.cx;
    items.add(it);
  }

  double get h => y1 - y0;
  double get cx => items.isEmpty ? 0 : _cxSum / items.length;

  bool get isSingleChar => items.length == 1 && items.first.text.length == 1 && _alnumCount(items.first.text) == 1;

  String get text {
    if (_texts.isNotEmpty) return _texts.join(joinNoSpace ? '' : ' ');
    final s = [...items]..sort((a, b) => a.cx.compareTo(b.cx));
    return TextLayoutAnalyzer._joinItems(s);
  }
}