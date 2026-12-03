import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute, debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'glyph_stack.dart';
import 'image_enhancer.dart';
import 'jpeg_meta.dart';
import 'ocr_refiner.dart';
import 'text_layout.dart';

/// Hasil satu percobaan OCR.
class _Pass {
  _Pass(this.tag, this.data, this.layout, {required this.rotated, required this.votable});

  final String tag;
  final PassLines data;
  final LayoutResult layout;

  /// True bila gambar diputar, sehingga koordinatnya tidak sebanding dengan
  /// percobaan lain.
  final bool rotated;

  /// True bila dimensi gambar diketahui dan percobaan ini dapat ikut
  /// pemungutan suara kata.
  final bool votable;
}

class _Assembled {
  _Assembled(this.primary, this.lines, this.layout);
  final _Pass primary;
  final List<OcrLine> lines;
  final LayoutResult layout;
}

List<GlyphStack> _detectStacks(GrayImage g) => GlyphStackDetector.detect(g.pixels, g.width, g.height);

class OcrService {
  OcrService() {
    _corrector = _loadCorrector();
  }

  final _recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  late final Future<WordCorrector?> _corrector;

  static const _budget = Duration(milliseconds: 3500);
  static const _glyphBudget = Duration(milliseconds: 4500);

  Future<WordCorrector?> _loadCorrector() async {
    try {
      final id = await rootBundle.loadString('assets/dict/words_id.txt');
      final en = await rootBundle.loadString('assets/dict/words_en.txt');
      return WordCorrector.fromLists([id, en]);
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
    final meta = await JpegMeta.read(imagePath);
    final corrector = await _corrector;
    final passes = <_Pass>[];
    final temps = <String>[];
    EnhancerSession? session;

    Future<void> runPass(String tag, String path, double? w, double? h, {bool rotated = false}) async {
      try {
        final result = await _recognizer.processImage(InputImage.fromFilePath(path));
        final lines = _toLines(result);
        final known = w != null && h != null;
        final layout = TextLayoutAnalyzer.analyze(
          lines,
          imageW: w,
          imageH: h,
          viewportAspect: rotated ? null : viewportAspect,
          focusX: rotated ? null : focusX,
          focusY: rotated ? null : focusY,
        );
        passes.add(_Pass(
          tag,
          PassLines(w ?? 0, h ?? 0, lines),
          layout,
          rotated: rotated,
          votable: known && !rotated,
        ));
        debugPrint('OCR[$tag] ${sw.elapsedMilliseconds}ms chars=${layout.chars} '
            'conf=${layout.avgConfidence.toStringAsFixed(2)} score=${layout.score.toStringAsFixed(1)}');
      } catch (e) {
        debugPrint('OCR[$tag] gagal: $e');
      }
    }

    _Assembled? assemble() {
      if (passes.isEmpty) return null;
      var primary = passes.first;
      for (final p in passes) {
        if (p.layout.score > primary.layout.score * 1.15) primary = p;
      }
      var lines = primary.data.lines;
      if (primary.votable) {
        final others = [
          for (final p in passes)
            if (p.votable && !identical(p, primary)) p.data,
        ];
        lines = OcrVoting.merge(primary.data, others);
      }
      if (corrector != null) lines = [for (final l in lines) corrector.correctLine(l)];
      final known = primary.data.width > 0 && primary.data.height > 0;
      final layout = TextLayoutAnalyzer.analyze(
        lines,
        imageW: known ? primary.data.width : null,
        imageH: known ? primary.data.height : null,
        viewportAspect: primary.rotated ? null : viewportAspect,
        focusX: primary.rotated ? null : focusX,
        focusY: primary.rotated ? null : focusY,
      );
      return _Assembled(primary, lines, layout);
    }

    bool outOfTime() => sw.elapsed > _budget;

    try {
      // Tahap 1: foto asli.
      await runPass('asli', imagePath, meta?.width.toDouble(), meta?.height.toDouble());
      var cur = assemble();

      bool satisfied() => cur != null && cur.layout.isGood && !_hasLowConfidence(cur.lines);

      // Tahap 2-4: varian yang dioptimalkan, hanya dijalankan bila diperlukan.
      if (!satisfied()) {
        session = await EnhancerSession.open(imagePath, meta: meta);
        if (session != null) {
          final variants = <({String tag, bool invert, double contrast, int turns})>[
            (tag: 'jernih', invert: false, contrast: 1.0, turns: 0),
            (tag: 'tegas', invert: false, contrast: 2.4, turns: 0),
            (tag: 'invert', invert: true, contrast: 1.0, turns: 0),
            (tag: 'putar90', invert: false, contrast: 1.0, turns: 1),
          ];
          for (final v in variants) {
            if (outOfTime()) break;
            final poor = cur == null || !cur.layout.isGood;
            if ((v.invert || v.turns != 0) && !poor) continue;
            final img = await session.renderVariant(
              invert: v.invert,
              contrast: v.contrast,
              quarterTurns: v.turns,
              tag: v.tag,
            );
            if (img == null) continue;
            temps.add(img.path);
            await runPass(v.tag, img.path, img.width.toDouble(), img.height.toDouble(), rotated: v.turns != 0);
            cur = assemble();
            if (satisfied()) break;
          }
        }
      }

      // Teks pendek (papan, label): baca ulang huruf yang tersusun vertikal.
      final shortText = cur == null || cur.layout.chars < 25;
      if (shortText && sw.elapsed < _glyphBudget && !(cur?.primary.rotated ?? false)) {
        session ??= await EnhancerSession.open(imagePath, meta: meta);
        if (session != null) {
          final refW = (cur != null && cur.primary.data.width > 0) ? cur.primary.data.width : session.width.toDouble();
          final refH = (cur != null && cur.primary.data.height > 0) ? cur.primary.data.height : session.height.toDouble();
          final existing = cur?.lines ?? const <OcrLine>[];
          final extra = await _readGlyphStacks(session, refW, refH, existing, temps);
          if (extra.isNotEmpty) {
            final lines = [...existing, ...extra];
            final layout = TextLayoutAnalyzer.analyze(
              lines,
              imageW: refW,
              imageH: refH,
              viewportAspect: viewportAspect,
              focusX: focusX,
              focusY: focusY,
            );
            debugPrint('OCR[tumpukan] +${extra.length} susunan huruf, ${sw.elapsedMilliseconds}ms');
            return layout.text;
          }
        }
      }

      return cur?.layout.text ?? '';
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

  // ---------------------------------------------------------------------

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

  // Huruf tersusun vertikal 

  Future<List<OcrLine>> _readGlyphStacks(
    EnhancerSession session,
    double refW,
    double refH,
    List<OcrLine> existing,
    List<String> temps,
  ) async {
    final gray = await session.renderGray(512);
    if (gray == null) return const [];
    final stacks = await compute(_detectStacks, gray);
    if (stacks.isEmpty) return const [];

    final toRefX = refW / gray.width;
    final toRefY = refH / gray.height;
    final toSession = session.width / gray.width;
    final out = <OcrLine>[];

    for (final st in stacks) {
      // Lewati susunan yang sudah terbaca oleh OCR biasa.
      var covered = 0;
      for (final g in st.glyphs) {
        final gx = g.cx * toRefX, gy = g.cy * toRefY;
        final hit = existing.any((l) => _contains(l, gx, gy));
        if (hit) covered++;
      }
      if (covered * 2 >= st.glyphs.length) continue;

      final rects = [
        for (final g in st.glyphs)
          ui.Rect.fromLTRB(
            g.x0 * toSession,
            g.y0 * toSession,
            g.x1 * toSession,
            g.y1 * toSession,
          ),
      ];
      final read = await _readStrip(session, rects, st.lightOnDark, temps);
      if (read == null || read.isEmpty) continue;

      out.add(OcrLine(
        text: read,
        corners: [
          math.Point(st.x0 * toRefX, st.y0 * toRefY),
          math.Point(st.x1 * toRefX, st.y0 * toRefY),
          math.Point(st.x1 * toRefX, st.y1 * toRefY),
          math.Point(st.x0 * toRefX, st.y1 * toRefY),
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