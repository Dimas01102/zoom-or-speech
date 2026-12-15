import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:path_provider/path_provider.dart';

import 'image_cleaner.dart';
import 'image_transform.dart';
import 'jpeg_meta.dart';

class EnhancedImage {
  const EnhancedImage(this.path, this.width, this.height, {this.transform});
  final String path;
  final int width;
  final int height;

  /// Pemetaan koordinat gambar ini ke koordinat sesi null
  final ImageTransform? transform;
}

class CleanedImage {
  const CleanedImage(this.image, this.quality);
  final EnhancedImage image;
  final ImageQuality quality;
}

class _CleanJob {
  const _CleanJob(this.rgba, this.width, this.height, this.flatten);
  final Uint8List rgba;
  final int width;
  final int height;
  final bool flatten;
}

class _CleanOut {
  const _CleanOut(this.rgba, this.quality);
  final Uint8List rgba;
  final ImageQuality quality;
}

/// Dijalankan di isolate.
_CleanOut _cleanTask(_CleanJob job) {
  final n = job.width * job.height;
  final gray = Uint8List(n);
  for (var i = 0; i < n; i++) {
    gray[i] = job.rgba[i * 4];
  }
  final q = ImageCleaner.measure(gray, job.width, job.height);
  final cleaned = ImageCleaner.clean(
    gray,
    job.width,
    job.height,
    flatten: job.flatten || q.shadowed,
    sharpen: ImageCleaner.sharpenFor(q),
  );
  final out = Uint8List(n * 4);
  for (var i = 0; i < n; i++) {
    final v = cleaned[i];
    out[i * 4] = v;
    out[i * 4 + 1] = v;
    out[i * 4 + 2] = v;
    out[i * 4 + 3] = 255;
  }
  return _CleanOut(out, q);
}

/// Citra keabuan mentah, satu byte per piksel.
class GrayImage {
  const GrayImage(this.pixels, this.width, this.height);
  final Uint8List pixels;
  final int width;
  final int height;
}

/// Sesi pemrosesan gambar untuk OCR.
class EnhancerSession {
  EnhancerSession._(this._image, this._lo, this._hi, this._dir);

  static const int _maxSide = 2048;

  final ui.Image _image;
  final int _lo;
  final int _hi;
  final String _dir;

  int get width => _image.width;
  int get height => _image.height;

  static Future<EnhancerSession?> open(String path, {JpegMeta? meta}) async {
    ui.Image? decoded;
    try {
      final bytes = await File(path).readAsBytes();

      int? tw, th;
      if (meta != null) {
        final longest = math.max(meta.rawWidth, meta.rawHeight);
        if (longest > _maxSide) {
          if (meta.rawWidth >= meta.rawHeight) {
            tw = _maxSide;
          } else {
            th = _maxSide;
          }
        }
      }
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: tw, targetHeight: th);
      final frame = await codec.getNextFrame();
      codec.dispose();
      decoded = frame.image;

      // Jika engine tidak menerapkan orientasi EXIF saat decode (dimensi hasil
      // decode tidak sesuai dimensi yang diharapkan), rotasi dilakukan manual.
      var turns = 0;
      if (meta != null && meta.swapsAxes) {
        final decodedLandscape = decoded.width > decoded.height;
        final expectedLandscape = meta.width > meta.height;
        if (decodedLandscape != expectedLandscape) {
          if (meta.orientation == 6) turns = 1;
          if (meta.orientation == 8) turns = 3;
        }
      }
      var upright = decoded;
      if (turns != 0) {
        upright = await _render(decoded, turns, null);
        decoded.dispose();
      }
      decoded = null;

      final range = await _luminanceRange(bytes);
      final dir = (await getTemporaryDirectory()).path;
      return EnhancerSession._(upright, range.$1, range.$2, dir);
    } catch (_) {
      decoded?.dispose();
      return null;
    }
  }

  void dispose() => _image.dispose();

  /// Varian untuk OCR: grayscale dan auto-levels. [contrast] > 1 mempertegas
  /// goresan tipis (tulisan tangan), [invert] membalik teks terang pada latar
  /// gelap. [rotationDeg] memutar searah jarum jam (untuk meluruskan teks),
  /// [scale] memperbesar, dan [region] membatasi pada bagian gambar tertentu
  /// (koordinat sesi), misalnya hanya area teks kecil yang diperbesar.
  Future<EnhancedImage?> renderVariant({
    bool invert = false,
    double contrast = 1.0,
    double rotationDeg = 0,
    double scale = 1.0,
    ui.Rect? region,
    String tag = 'v',
  }) async {
    ui.Image? out;
    try {
      final crop = region ?? ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
      final size = ImageTransform.outputSize(crop.width, crop.height, rotationDeg, scale);
      final cx = crop.left + crop.width / 2, cy = crop.top + crop.height / 2;

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, size.w.toDouble(), size.h.toDouble()),
        ui.Paint()..color = const ui.Color(0xFFFFFFFF),
      );
      canvas.translate(size.w / 2, size.h / 2);
      canvas.rotate(rotationDeg * math.pi / 180);
      canvas.scale(size.scale);
      canvas.translate(-cx, -cy);
      final paint = ui.Paint()
        ..colorFilter = ui.ColorFilter.matrix(_levelsMatrix(invert: invert, contrast: contrast))
        ..filterQuality = size.scale > 1 ? ui.FilterQuality.high : ui.FilterQuality.medium;
      canvas.drawImage(_image, ui.Offset.zero, paint);
      final picture = recorder.endRecording();
      out = await picture.toImage(size.w, size.h);
      picture.dispose();

      final png = await _writePng(out, tag);
      if (png == null) return null;
      final identity = rotationDeg == 0 && size.scale == 1.0 && region == null;
      return EnhancedImage(
        png.path,
        png.width,
        png.height,
        transform: identity
            ? null
            : ImageTransform(
                rotationDeg: rotationDeg,
                scale: size.scale,
                cropCx: cx,
                cropCy: cy,
                outW: size.w.toDouble(),
                outH: size.h.toDouble(),
              ),
      );
    } catch (_) {
      return null;
    } finally {
      out?.dispose();
    }
  }

  /// Varian yang dijernihkan (lihat [ImageCleaner]). Berikan [region] berisi
  /// teks agar diagnosis kualitasnya bermakna.
  Future<CleanedImage?> renderCleaned({
    ui.Rect? region,
    double rotationDeg = 0,
    double scale = 1.0,
    int maxSide = 1600,
    String tag = 'bersih',
  }) async {
    ui.Image? raw;
    ui.Image? cleaned;
    try {
      final crop = region ?? ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
      final size = ImageTransform.outputSize(crop.width, crop.height, rotationDeg, scale, maxSide: maxSide.toDouble());
      final cx = crop.left + crop.width / 2, cy = crop.top + crop.height / 2;

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, size.w.toDouble(), size.h.toDouble()),
        ui.Paint()..color = const ui.Color(0xFFFFFFFF),
      );
      canvas.translate(size.w / 2, size.h / 2);
      canvas.rotate(rotationDeg * math.pi / 180);
      canvas.scale(size.scale);
      canvas.translate(-cx, -cy);
      final paint = ui.Paint()
        ..colorFilter = ui.ColorFilter.matrix(_grayMatrix)
        ..filterQuality = size.scale > 1 ? ui.FilterQuality.high : ui.FilterQuality.medium;
      canvas.drawImage(_image, ui.Offset.zero, paint);
      final picture = recorder.endRecording();
      raw = await picture.toImage(size.w, size.h);
      picture.dispose();

      final data = await raw.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) return null;
      final result = await compute(
        _cleanTask,
        _CleanJob(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), size.w, size.h, true),
      );

      final done = Completer<ui.Image>();
      ui.decodeImageFromPixels(result.rgba, size.w, size.h, ui.PixelFormat.rgba8888, done.complete);
      cleaned = await done.future;
      final png = await _writePng(cleaned, tag);
      if (png == null) return null;
      return CleanedImage(
        EnhancedImage(
          png.path,
          png.width,
          png.height,
          transform: ImageTransform(
            rotationDeg: rotationDeg,
            scale: size.scale,
            cropCx: cx,
            cropCy: cy,
            outW: size.w.toDouble(),
            outH: size.h.toDouble(),
          ),
        ),
        result.quality,
      );
    } catch (_) {
      return null;
    } finally {
      raw?.dispose();
      cleaned?.dispose();
    }
  }

  /// Citra keabuan beresolusi rendah untuk analisis bentuk (mis. mendeteksi
  /// huruf yang tersusun vertikal).
  Future<GrayImage?> renderGray(int maxSide) async {
    ui.Image? out;
    try {
      final scale = math.min(1.0, maxSide / math.max(width, height));
      final tw = math.max(1, (width * scale).round());
      final th = math.max(1, (height * scale).round());
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final paint = ui.Paint()
        ..colorFilter = ui.ColorFilter.matrix(_grayMatrix)
        ..filterQuality = ui.FilterQuality.medium;
      canvas.drawImageRect(
        _image,
        ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        ui.Rect.fromLTWH(0, 0, tw.toDouble(), th.toDouble()),
        paint,
      );
      final picture = recorder.endRecording();
      out = await picture.toImage(tw, th);
      picture.dispose();
      final data = await out.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) return null;
      final gray = Uint8List(tw * th);
      for (var i = 0; i < gray.length; i++) {
        gray[i] = data.getUint8(i * 4);
      }
      return GrayImage(gray, tw, th);
    } catch (_) {
      return null;
    } finally {
      out?.dispose();
    }
  }

  /// Menyusun potongan-potongan glyph (koordinat piksel sesi) secara horizontal
  /// pada satu gambar berlatar putih, sehingga huruf yang semula bertumpuk
  /// vertikal dapat dibaca sebagai satu kata.
  Future<EnhancedImage?> renderGlyphStrip(List<ui.Rect> rects, {required bool invert}) async {
    if (rects.isEmpty) return null;
    ui.Image? out;
    try {
      const glyphH = 96.0, margin = 28.0, gap = 20.0;
      final pieces = <(ui.Rect src, double w, double h)>[];
      var totalW = margin * 2 + gap * (rects.length - 1);
      var maxH = 0.0;
      for (final r in rects) {
        final pad = 0.18 * r.height;
        final src = ui.Rect.fromLTRB(
          math.max(0, r.left - pad),
          math.max(0, r.top - pad),
          math.min(width.toDouble(), r.right + pad),
          math.min(height.toDouble(), r.bottom + pad),
        );
        final scale = glyphH / r.height;
        final w = src.width * scale, h = src.height * scale;
        pieces.add((src, w, h));
        totalW += w;
        maxH = math.max(maxH, h);
      }
      if (totalW > 4096) return null;
      final outW = totalW.round(), outH = (maxH + margin * 2).round();

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
        ui.Paint()..color = const ui.Color(0xFFFFFFFF),
      );
      final paint = ui.Paint()
        ..colorFilter = ui.ColorFilter.matrix(_levelsMatrix(invert: invert, contrast: 1.0))
        ..filterQuality = ui.FilterQuality.medium;
      var x = margin;
      for (final p in pieces) {
        final dy = (outH - p.$3) / 2;
        canvas.drawImageRect(_image, p.$1, ui.Rect.fromLTWH(x, dy, p.$2, p.$3), paint);
        x += p.$2 + gap;
      }
      final picture = recorder.endRecording();
      out = await picture.toImage(outW, outH);
      picture.dispose();
      return await _writePng(out, 'strip');
    } catch (_) {
      return null;
    } finally {
      out?.dispose();
    }
  }

  static const List<double> _grayMatrix = [
    0.299, 0.587, 0.114, 0, 0, //
    0.299, 0.587, 0.114, 0, 0,
    0.299, 0.587, 0.114, 0, 0,
    0, 0, 0, 1, 0,
  ];

  List<double> _levelsMatrix({required bool invert, required double contrast}) {
    final lo = _lo.toDouble();
    final hi = math.max(_hi.toDouble(), lo + 40);
    final mid = (lo + hi) / 2;
    final s = 255.0 / (hi - lo) * contrast;
    final o = 127.5 - s * mid;
    final k = invert ? -s : s;
    final off = invert ? 255 - o : o;
    const r = 0.299, g = 0.587, b = 0.114;
    return [
      k * r, k * g, k * b, 0, off, //
      k * r, k * g, k * b, 0, off,
      k * r, k * g, k * b, 0, off,
      0, 0, 0, 1, 0,
    ];
  }

  /// Menggambar [src] dengan rotasi [turns] x 90 derajat dan filter warna opsional.
  static Future<ui.Image> _render(ui.Image src, int turns, List<double>? matrix) async {
    final odd = turns.isOdd;
    final outW = odd ? src.height : src.width;
    final outH = odd ? src.width : src.height;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    switch (turns) {
      case 1:
        canvas.translate(outW.toDouble(), 0);
        canvas.rotate(math.pi / 2);
      case 2:
        canvas.translate(outW.toDouble(), outH.toDouble());
        canvas.rotate(math.pi);
      case 3:
        canvas.translate(0, outH.toDouble());
        canvas.rotate(-math.pi / 2);
    }
    final paint = ui.Paint()..filterQuality = ui.FilterQuality.medium;
    if (matrix != null) paint.colorFilter = ui.ColorFilter.matrix(matrix);
    canvas.drawImage(src, ui.Offset.zero, paint);
    final picture = recorder.endRecording();
    final out = await picture.toImage(outW, outH);
    picture.dispose();
    return out;
  }

  Future<EnhancedImage?> _writePng(ui.Image img, String tag) async {
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return null;
    final path = '$_dir/ocr_${DateTime.now().microsecondsSinceEpoch}_$tag.png';
    await File(path).writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    return EnhancedImage(path, img.width, img.height);
  }

  /// Persentil ke-2 dan ke-98 luminansi dari thumbnail selebar 96 px.
  static Future<(int, int)> _luminanceRange(Uint8List bytes) async {
    ui.Image? thumb;
    try {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 96);
      final frame = await codec.getNextFrame();
      codec.dispose();
      thumb = frame.image;
      final data = await thumb.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) return (0, 255);
      final hist = List<int>.filled(256, 0);
      var total = 0;
      for (var i = 0; i + 3 < data.lengthInBytes; i += 4) {
        final lum = (data.getUint8(i) * 77 + data.getUint8(i + 1) * 150 + data.getUint8(i + 2) * 29) >> 8;
        hist[lum]++;
        total++;
      }
      if (total == 0) return (0, 255);
      int pick(double frac) {
        final target = total * frac;
        var acc = 0;
        for (var v = 0; v < 256; v++) {
          acc += hist[v];
          if (acc >= target) return v;
        }
        return 255;
      }

      return (pick(0.02), pick(0.98));
    } catch (_) {
      return (0, 255);
    } finally {
      thumb?.dispose();
    }
  }
}