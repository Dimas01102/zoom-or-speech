import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute, debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'glyph_stack.dart';
import 'image_cleaner.dart';
import 'image_enhancer.dart';
import 'image_transform.dart';
import 'jpeg_meta.dart';
import 'ocr_refiner.dart';
import 'word_corrector.dart';
import 'text_layout.dart';

/// Hasil satu percobaan OCR, dengan koordinat sudah dipetakan ke bidang yang
/// sama sehingga dapat dibandingkan antar-percobaan.
class _Pass {
  _Pass(this.tag, this.data, this.layout, {required this.votable});

  final String tag;
  final PassLines data;
  final LayoutResult layout;

  /// True bila dimensi gambar diketahui sehingga ikut pemungutan suara kata.
  final bool votable;
}

class _Assembled {
  _Assembled(this.primary, this.lines, this.layout);
  final _Pass primary;
  final List<OcrLine> lines;
  final LayoutResult layout;
}

class _Variant {
  const _Variant(
    this.tag, {
    this.invert = false,
    this.contrast = 1.0,
    this.rotation = 0,
    this.onlyIfPoor = false,
    this.enlarge = false,
    this.onlyIfEmpty = false,
    this.clean = false,
  });

  final String tag;
  final bool invert;
  final double contrast;
  final double rotation;
  final bool onlyIfPoor;
  final bool enlarge;
  final bool onlyIfEmpty;

  /// Dijernihkan lewat [ImageCleaner].
  final bool clean;
}

List<GlyphStack> _detectStacks(GrayImage g) => GlyphStackDetector.detect(g.pixels, g.width, g.height);

/// OCR bertahap foto asli lebih dulu, varian lain (diluruskan, dijernihkan,
/// diperbesar, invert) hanya bila hasil belum memadai. Hasil digabung per kata,
/// dikoreksi dengan kamus, lalu disusun oleh [TextLayoutAnalyzer].
class OcrService {
  OcrService();

  // Lazy agar subclass palsu di test tidak memuat ML Kit maupun aset kamus.
  late final _recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  late final Future<WordCorrector?> _corrector = _loadCorrector();

  static const _budget = Duration(milliseconds: 3500);

  /// Petunjuk bila tidak ada teks terbaca, berdasarkan kualitas gambar terukur.
  String? lastHint;

  /// Memuat kamus lebih awal agar scan pertama tidak menunggu.
  Future<void> warmUp() => _corrector.then((_) {});

  Future<WordCorrector?> _loadCorrector() async {
    try {
      final roots = await Future.wait([
        rootBundle.loadString('assets/dict/words_id.txt'),
        rootBundle.loadString('assets/dict/words_en.txt'),
      ]);
      final ranked = await Future.wait([
        rootBundle.loadString('assets/dict/freq_id.txt'),
        rootBundle.loadString('assets/dict/freq_en.txt'),
      ]);
      return WordCorrector.fromData(roots: roots.join('\n'), ranked: ranked);
    } catch (e) {
      debugPrint('OCR kamus tidak dapat dimuat: $e');
      return null;
    }
  }

  /// [viewportAspect] adalah rasio lebar terhadap tinggi area pratinjau.
  /// [focusX] dan [focusY] adalah titik fokus yang diketuk pengguna, relatif
  /// terhadap area pratinjau (0..1). Bila null, titik tengah digunakan.
  Future<String> recognizeFromFile(
    String imagePath, {
    double? viewportAspect,
    double? focusX,
    double? focusY,
  }) async {
    final sw = Stopwatch()..start();
    lastHint = null;
    ImageQuality? quality;
    final meta = await JpegMeta.read(imagePath);
    final corrector = await _corrector;
    final passes = <_Pass>[];
    final temps = <String>[];
    // Susunan huruf vertikal hasil pembacaan khusus, dalam koordinat sesi.
    var extras = const <OcrLine>[];
    EnhancerSession? session;

    Future<void> runPass(
      String tag,
      String path,
      double? w,
      double? h, {
      ImageTransform? transform,
    }) async {
      try {
        final result = await _recognizer.processImage(InputImage.fromFilePath(path));
        var lines = _toLines(result);
        if (transform != null) lines = [for (final l in lines) _mapLine(l, transform)];
        final known = w != null && h != null;
        final layout = TextLayoutAnalyzer.analyze(
          lines,
          imageW: w,
          imageH: h,
          viewportAspect: viewportAspect,
          focusX: focusX,
          focusY: focusY,
        );
        passes.add(_Pass(tag, PassLines(w ?? 0, h ?? 0, lines), layout, votable: known));
        debugPrint('OCR[$tag] ${sw.elapsedMilliseconds}ms chars=${layout.chars} '
            'conf=${layout.avgConfidence.toStringAsFixed(2)} score=${layout.score.toStringAsFixed(1)}');
      } catch (e) {
        debugPrint('OCR[$tag] gagal: $e');
      }
    }

    _Assembled? assemble() {
      if (passes.isEmpty && extras.isEmpty) return null;
      var primary = passes.isEmpty ? null : passes.first;
      for (final p in passes) {
        if (p.layout.score > primary!.layout.score * 1.15) primary = p;
      }
      // Tanpa hasil OCR biasa, gunakan bidang koordinat sesi untuk susunan huruf.
      primary ??= _Pass(
        'tumpukan',
        PassLines(session?.width.toDouble() ?? 0, session?.height.toDouble() ?? 0, const []),
        LayoutResult.empty,
        votable: false,
      );

      var lines = primary.data.lines;
      if (primary.votable) {
        final others = [
          for (final p in passes)
            if (p.votable && !identical(p, primary)) p.data,
        ];
        lines = OcrVoting.merge(primary.data, others);
      }
      if (corrector != null) {
        lines = [for (final l in lines) corrector.correctLine(corrector.mergeFragments(l))];
      }
      final pw = primary.data.width, ph = primary.data.height;
      final known = pw > 0 && ph > 0;
      if (extras.isNotEmpty && session != null) {
        final sx = known ? pw / session.width : 1.0;
        final sy = known ? ph / session.height : 1.0;
        lines = [...lines, for (final e in extras) _scaleLine(e, sx, sy)];
      }
      var layout = TextLayoutAnalyzer.analyze(
        lines,
        imageW: known ? pw : null,
        imageH: known ? ph : null,
        viewportAspect: viewportAspect,
        focusX: focusX,
        focusY: focusY,
      );
      if (layout.isEmpty && lines.isNotEmpty) {
        layout = TextLayoutAnalyzer.analyze(lines, imageW: known ? pw : null, imageH: known ? ph : null, relaxed: true);
      }
      return _Assembled(primary, lines, layout);
    }

    bool outOfTime() => sw.elapsed > _budget;

    try {
      // foto asli.
      await runPass('asli', imagePath, meta?.width.toDouble(), meta?.height.toDouble());
      var cur = assemble();

      bool satisfied() =>
          cur != null && cur.layout.isGood && cur.primary.layout.chars >= 3 && !_hasLowConfidence(cur.lines);

      // teks pendek (papan, label) -> baca huruf yang tersusun vertikal.
      final shortText = cur == null || cur.layout.chars < 25;
      if (shortText) {
        session = await EnhancerSession.open(imagePath, meta: meta);
        if (session != null) {
          final first = passes.isEmpty ? null : passes.first;
          final refW = (first != null && first.data.width > 0) ? first.data.width : session.width.toDouble();
          final refH = (first != null && first.data.height > 0) ? first.data.height : session.height.toDouble();
          final found = await _readGlyphStacks(session, refW, refH, first?.data.lines ?? const [], temps);
          if (found.isNotEmpty) {
            final sx = session.width / refW, sy = session.height / refH;
            extras = [for (final e in found) _scaleLine(e, sx, sy)];
            debugPrint('OCR[tumpukan] ${extras.length} susunan huruf, ${sw.elapsedMilliseconds}ms');
            cur = assemble();
          }
        }
      }

      // varian gambar, hanya dijalankan bila diperlukan.
      if (!satisfied() && !outOfTime()) {
        session ??= await EnhancerSession.open(imagePath, meta: meta);
        final s = session;
        if (s != null) {
          // Teks miring atau terputar luruskan lebih dulu.
          var rot = 0.0;
          if (passes.isNotEmpty && passes.first.layout.chars >= 3) {
            final angle = TextLayoutAnalyzer.dominantAngle(passes.first.data.lines);
            if (angle.abs() >= 6) rot = -angle;
          }
          final plan = <_Variant>[
            if (rot != 0) _Variant('lurus', rotation: rot, clean: true) else const _Variant('bersih', clean: true),
            _Variant('tegas', contrast: 2.4, rotation: rot),
            if (rot == 0) const _Variant('perbesar', enlarge: true, clean: true),
            _Variant('invert', invert: true, rotation: rot, onlyIfPoor: true),
            if (rot == 0) const _Variant('putar90', rotation: 90, onlyIfEmpty: true),
            if (rot == 0) const _Variant('putar270', rotation: -90, onlyIfEmpty: true),
          ];

          for (final v in plan) {
            if (outOfTime() || satisfied()) break;
            final poor = cur == null || !cur.layout.isGood;
            final empty = cur == null || cur.primary.layout.chars < 3;
            if (v.onlyIfPoor && !poor) continue;
            if (v.onlyIfEmpty && !empty) continue;

            ui.Rect? region;
            var scale = 1.0;
            if (v.enlarge) {
              final target = _enlargeTarget(cur, s);
              if (target == null) continue;
              region = target.$1;
              scale = target.$2;
            } else if (v.clean && v.rotation == 0) {
              // Diagnosis kualitas hanya pada area teks.
              region = _textRegion(cur, s);
            }

            EnhancedImage? img;
            if (v.clean) {
              final cleaned = await s.renderCleaned(
                region: region,
                rotationDeg: v.rotation,
                scale: scale,
                maxSide: v.enlarge ? 2400 : 1600,
                tag: v.tag,
              );
              img = cleaned?.image;
              if (cleaned != null && region != null) quality = cleaned.quality;
              if (cleaned != null) {
                debugPrint('OCR[${v.tag}] ketajaman=${cleaned.quality.sharpness.toStringAsFixed(2)} '
                    'tak-merata=${cleaned.quality.unevenness.toStringAsFixed(2)}');
              }
            } else {
              img = await s.renderVariant(
                invert: v.invert,
                contrast: v.contrast,
                rotationDeg: v.rotation,
                scale: scale,
                region: region,
                tag: v.tag,
              );
            }
            if (img == null) continue;
            temps.add(img.path);
            await runPass(
              v.tag,
              img.path,
              s.width.toDouble(),
              s.height.toDouble(),
              transform: img.transform ?? ImageTransform(rotationDeg: 0, scale: 1, cropCx: s.width / 2, cropCy: s.height / 2, outW: s.width.toDouble(), outH: s.height.toDouble()),
            );
            cur = assemble();
          }
        }
      }

      final text = cur?.layout.text ?? '';
      if (text.trim().isEmpty) lastHint = _hintFor(quality);
      return text;
    } finally {
      debugPrint('OCR selesai ${sw.elapsedMilliseconds}ms');
      session?.dispose();
      for (final p in temps) {
        try {
          File(p).deleteSync();
        } catch (_) {}
      }
    }
  }

  /// Kotak pembatas seluruh teks (koordinat sesi); null bila belum ada teks.
  static ui.Rect? _textRegion(_Assembled? cur, EnhancerSession s) {
    if (cur == null || cur.lines.isEmpty) return null;
    final pw = cur.primary.data.width, ph = cur.primary.data.height;
    if (pw <= 0 || ph <= 0) return null;
    var x0 = double.infinity, y0 = double.infinity;
    var x1 = -double.infinity, y1 = -double.infinity;
    for (final l in cur.lines) {
      for (final p in l.corners) {
        x0 = math.min(x0, p.x * s.width / pw);
        x1 = math.max(x1, p.x * s.width / pw);
        y0 = math.min(y0, p.y * s.height / ph);
        y1 = math.max(y1, p.y * s.height / ph);
      }
    }
    final mx = (x1 - x0) * 0.08 + 8, my = (y1 - y0) * 0.08 + 8;
    final rect = ui.Rect.fromLTRB(
      math.max(0, x0 - mx),
      math.max(0, y0 - my),
      math.min(s.width.toDouble(), x1 + mx),
      math.min(s.height.toDouble(), y1 + my),
    );
    return (rect.width < 24 || rect.height < 24) ? null : rect;
  }

  /// Area teks dan skala pembesaran bila teks terlalu kecil (zoom jauh).
  static (ui.Rect, double)? _enlargeTarget(_Assembled? cur, EnhancerSession s) {
    final rect = _textRegion(cur, s);
    if (cur == null || rect == null) return null;
    final heights = [for (final l in cur.lines) l.height]..sort();
    final medH = heights[heights.length ~/ 2] * (s.width / cur.primary.data.width);
    if (medH >= 28) return null;
    return (rect, (40 / math.max(medH, 6)).clamp(1.5, 4.0).toDouble());
  }

  static String? _hintFor(ImageQuality? q) {
    if (q == null) return null;
    if (q.blurry) return 'Gambar kurang tajam. Tahan HP stabil sampai fokus terkunci, lalu coba lagi.';
    if (q.shadowed) return 'Cahaya tidak merata. Hindari bayangan atau nyalakan flash, lalu coba lagi.';
    return null;
  }

  static OcrLine _mapLine(OcrLine l, ImageTransform t) {
    math.Point<double> m(math.Point<double> p) => t.toSource(p);
    return OcrLine(
      text: l.text,
      corners: [for (final p in l.corners) m(p)],
      confidence: l.confidence,
      words: [
        for (final w in l.words)
          OcrWord(
            text: w.text,
            corners: [for (final p in w.corners) m(p)],
            confidence: w.confidence,
            symbolConfidences: w.symbolConfidences,
          ),
      ],
    );
  }

  static OcrLine _scaleLine(OcrLine l, double sx, double sy) {
    if (sx == 1 && sy == 1) return l;
    math.Point<double> m(math.Point<double> p) => math.Point(p.x * sx, p.y * sy);
    return OcrLine(
      text: l.text,
      corners: [for (final p in l.corners) m(p)],
      confidence: l.confidence,
      isVerticalStack: l.isVerticalStack,
      words: [
        for (final w in l.words)
          OcrWord(
            text: w.text,
            corners: [for (final p in w.corners) m(p)],
            confidence: w.confidence,
            symbolConfidences: w.symbolConfidences,
          ),
      ],
    );
  }

  List<OcrLine> _toLines(RecognizedText result) {
    final lines = <OcrLine>[];
    for (final block in result.blocks) {
      for (final line in block.lines) {
        lines.add(OcrLine(
          text: line.text,
          corners: _corners(line.cornerPoints, line.boundingBox),
          confidence: line.confidence,
          words: [
            for (final e in line.elements)
              OcrWord(
                text: e.text,
                corners: _corners(e.cornerPoints, e.boundingBox),
                confidence: e.confidence,
                symbolConfidences: [for (final s in e.symbols) s.confidence],
              ),
          ],
        ));
      }
    }
    return lines;
  }

  static List<math.Point<double>> _corners(List<math.Point<int>> pts, ui.Rect r) {
    if (pts.length == 4) {
      return pts.map((p) => math.Point<double>(p.x.toDouble(), p.y.toDouble())).toList();
    }
    return [
      math.Point(r.left, r.top),
      math.Point(r.right, r.top),
      math.Point(r.right, r.bottom),
      math.Point(r.left, r.bottom),
    ];
  }

  /// Ada kata bermakna dengan keyakinan rendah (ciri tulisan tangan atau foto
  /// kurang jelas) sehingga pembacaan tambahan layak dicoba.
  static bool _hasLowConfidence(List<OcrLine> lines) {
    for (final l in lines) {
      for (final w in l.words) {
        final c = w.confidence;
        if (c != null && c < 0.8 && RegExp(r'[\p{L}\p{N}]', unicode: true).allMatches(w.text).length >= 3) {
          return true;
        }
      }
    }
    return false;
  }

  /// Mengembalikan susunan huruf dalam koordinat sesi ([session]).
  Future<List<OcrLine>> _readGlyphStacks(
    EnhancerSession session,
    double refW,
    double refH,
    List<OcrLine> existing,
    List<String> temps,
  ) async {
    final gray = await session.renderGray(448);
    if (gray == null) return const [];
    final stacks = await compute(_detectStacks, gray);
    if (stacks.isEmpty) return const [];

    final toRefX = refW / gray.width;
    final toRefY = refH / gray.height;
    final toSession = session.width / gray.width;
    final toSessionY = session.height / gray.height;
    final out = <OcrLine>[];

    for (final st in stacks) {
      // Lewati susunan yang sudah terbaca oleh OCR biasa.
      var covered = 0;
      for (final g in st.glyphs) {
        final gx = g.cx * toRefX, gy = g.cy * toRefY;
        if (existing.any((l) => _contains(l, gx, gy))) covered++;
      }
      if (covered * 2 >= st.glyphs.length) continue;

      final rects = [
        for (final g in st.glyphs)
          ui.Rect.fromLTRB(g.x0 * toSession, g.y0 * toSessionY, g.x1 * toSession, g.y1 * toSessionY),
      ];
      final read = await _readStrip(session, rects, st.lightOnDark, temps);
      if (read == null || read.isEmpty) continue;

      out.add(OcrLine(
        text: read,
        corners: [
          math.Point(st.x0 * toSession, st.y0 * toSessionY),
          math.Point(st.x1 * toSession, st.y0 * toSessionY),
          math.Point(st.x1 * toSession, st.y1 * toSessionY),
          math.Point(st.x0 * toSession, st.y1 * toSessionY),
        ],
        confidence: 0.85,
        isVerticalStack: true,
      ));
    }
    return out;
  }

  static bool _contains(OcrLine l, double x, double y) {
    var x0 = double.infinity, y0 = double.infinity;
    var x1 = -double.infinity, y1 = -double.infinity;
    for (final p in l.corners) {
      x0 = math.min(x0, p.x);
      y0 = math.min(y0, p.y);
      x1 = math.max(x1, p.x);
      y1 = math.max(y1, p.y);
    }
    final mx = (x1 - x0) * 0.1, my = (y1 - y0) * 0.1;
    return x >= x0 - mx && x <= x1 + mx && y >= y0 - my && y <= y1 + my;
  }

  /// Membaca satu susunan huruf. Glyph disatukan menjadi satu baris horizontal
  /// agar dibaca sebagai kata; bila jumlah huruf tidak cocok, tiap glyph dibaca
  /// sendiri-sendiri.
  Future<String?> _readStrip(
    EnhancerSession session,
    List<ui.Rect> rects,
    bool invert,
    List<String> temps,
  ) async {
    final n = rects.length;
    final img = await session.renderGlyphStrip(rects, invert: invert);
    if (img == null) return null;
    temps.add(img.path);
    final whole = await _recognizeAlnum(img.path);
    if (whole.length >= n - 1 && whole.length <= n + 1 && whole.isNotEmpty) {
      return _fixAmbiguous(whole);
    }

    final buf = StringBuffer();
    var read = 0;
    for (final r in rects) {
      final single = await session.renderGlyphStrip([r], invert: invert);
      if (single == null) continue;
      temps.add(single.path);
      final t = await _recognizeAlnum(single.path);
      if (t.isNotEmpty) {
        buf.write(t[0]);
        read++;
      }
    }
    if (read < n - 1 || read == 0) return null;
    return _fixAmbiguous(buf.toString());
  }

  Future<String> _recognizeAlnum(String path) async {
    try {
      final res = await _recognizer.processImage(InputImage.fromFilePath(path));
      return res.text.replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
    } catch (_) {
      return '';
    }
  }

  /// Pada kata yang mayoritas huruf, angka yang mirip huruf diganti huruf
  /// (0 -> O, 1 -> I, 5 -> S, 8 -> B).
  static String _fixAmbiguous(String s) {
    final letters = RegExp(r'\p{L}', unicode: true).allMatches(s).length;
    if (letters < s.length * 0.6 || letters == s.length) return s;
    const map = {'0': 'O', '1': 'I', '5': 'S', '8': 'B'};
    return s.split('').map((c) => map[c] ?? c).join();
  }

  Future<void> dispose() => _recognizer.close();
}