import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:google_mlkit_translation/google_mlkit_translation.dart';

import '../models/konten.dart';

/// Menerjemahkan konten tutorial (Indonesia -> Inggris) langsung di perangkat.
///
/// 1. Tutorial bawaan dipakai dari kamus di bawah (cepat, berfungsi juga di web).
/// 2. Selain itu diterjemahkan lewat ML Kit On-Device Translation. Model bahasa
///    (sekitar 30 MB per bahasa) diunduh sekali, setelah itu bisa offline.
/// 3. Bila gagal (tanpa internet saat unduh pertama, atau di web), teks asli
///    tetap ditampilkan.
class TutorialTranslator {
  final _cache = <String, Konten>{};
  OnDeviceTranslator? _translator;
  Future<OnDeviceTranslator?>? _translatorFuture;

  static const _known = <String, _Known>{
    'Cara Memindai Teks': _Known(
      'Pelajari cara menangkap dokumen fisik, buku, kemasan obat, atau petunjuk ruangan dengan kamera HP Anda untuk langsung diubah menjadi suara atau tulisan berukuran besar.',
      'How to Scan Text',
      'Learn how to capture printed documents, books, medicine packaging, or room signs with your phone camera and instantly turn them into speech or large text.',
    ),
    'Menggunakan Mode Zoom': _Known(
      'Tampilkan hasil pindaian sebagai teks berukuran besar dengan kontras tinggi, sehingga mudah dibaca tanpa perlu memicingkan mata.',
      'Using Zoom Mode',
      'Show the scan result as large, high-contrast text that is easy to read without squinting.',
    ),
    'Menggunakan Mode Suara': _Known(
      'Dengarkan hasil pindaian dibacakan otomatis. Anda bisa mengulang, menjeda, atau memutar kembali kapan saja.',
      'Using Voice Mode',
      'Listen to the scan result read aloud automatically. You can repeat, pause, or replay it at any time.',
    ),
    'Mengatur Kecepatan Suara dan Bahasa': _Known(
      'Sesuaikan kecepatan bacaan dan pilih bahasa Indonesia atau Inggris lewat menu Pengaturan agar suara terdengar nyaman.',
      'Setting Voice Speed and Language',
      'Adjust the reading speed and choose Indonesian or English in the Settings menu so the voice sounds comfortable.',
    ),
    'Melihat dan Menghapus Riwayat': _Known(
      'Buka kembali hasil pindaian sebelumnya di menu Riwayat. Geser ke kiri untuk menghapus satu, atau pilih beberapa sekaligus.',
      'Viewing and Deleting History',
      'Reopen previous scan results in the History menu. Swipe left to delete one, or select several at once.',
    ),
  };

  Future<Konten> toEnglish(Konten k) async {
    final key = '${k.id}|${k.judul.hashCode}|${k.deskripsi.hashCode}';
    final hit = _cache[key];
    if (hit != null) return hit;
    Konten result;
    try {
      result = await _translate(k);
    } catch (e, st) {
      debugPrint('TutorialTranslator error: $e\n$st');
      return k;
    }
    _cache[key] = result;
    return result;
  }

  Future<Konten> _translate(Konten k) async {
    final known = _known[k.judul.trim()];
    String? judul = known?.judulEn;
    String? deskripsi = (known != null && k.deskripsi.trim() == known.deskripsiId) ? known.deskripsiEn : null;

    if (judul == null || deskripsi == null) {
      final mt = await _mlTranslator();
      if (mt != null) {
        judul ??= await _tr(mt, k.judul);
        deskripsi ??= await _translateBody(mt, k.deskripsi);
      }
    }
    return k.withText(judul: judul ?? k.judul, deskripsi: deskripsi ?? k.deskripsi);
  }

  Future<OnDeviceTranslator?> _mlTranslator() {
    if (kIsWeb) return Future.value(null); // ML Kit tidak tersedia di web.
    return _translatorFuture ??= _initTranslator();
  }

  Future<OnDeviceTranslator?> _initTranslator() async {
    try {
      final manager = OnDeviceTranslatorModelManager();
      for (final lang in [TranslateLanguage.indonesian, TranslateLanguage.english]) {
        if (!await manager.isModelDownloaded(lang.bcpCode)) {
          final ok = await manager.downloadModel(lang.bcpCode, isWifiRequired: false);
          if (!ok) {
            _translatorFuture = null; // coba lagi lain kali
            return null;
          }
        }
      }
      return _translator = OnDeviceTranslator(
        sourceLanguage: TranslateLanguage.indonesian,
        targetLanguage: TranslateLanguage.english,
      );
    } catch (e) {
      debugPrint('Penerjemah tidak tersedia: $e');
      _translatorFuture = null;
      return null;
    }
  }

  Future<String> _tr(OnDeviceTranslator mt, String text) async {
    final t = text.trim();
    if (t.isEmpty) return text;
    try {
      final out = await mt.translateText(t);
      return out.isEmpty ? text : out;
    } catch (_) {
      return text;
    }
  }

  static final _stepFull = RegExp(r'^(\d+[.)])\s*(.+?)\s*\|\s*(.+)$');
  static final _stepTitleOnly = RegExp(r'^(\d+[.)])\s*(.+)$');
  static final _bullet = RegExp(r'^([-*\u2022])\s+(.+)$');

  /// Menerjemahkan isi tutorial baris per baris dan mempertahankan sintaks
  /// terstruktur (tags:, #, "1. judul | isi", "- tips").
  Future<String> _translateBody(OnDeviceTranslator mt, String raw) async {
    final out = <String>[];
    for (final rawLine in raw.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        out.add('');
        continue;
      }
      if (line.toLowerCase().startsWith('tags:')) {
        final tags = line.substring(5).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty);
        final tr = [for (final t in tags) await _tr(mt, t)];
        out.add('tags: ${tr.join(', ')}');
        continue;
      }
      if (line.startsWith('#')) {
        final hashes = RegExp(r'^#+').firstMatch(line)!.group(0)!;
        out.add('$hashes ${await _tr(mt, line.substring(hashes.length).trim())}');
        continue;
      }
      final full = _stepFull.firstMatch(line);
      if (full != null) {
        out.add('${full.group(1)} ${await _tr(mt, full.group(2)!)} | ${await _tr(mt, full.group(3)!)}');
        continue;
      }
      final bullet = _bullet.firstMatch(line);
      if (bullet != null) {
        out.add('${bullet.group(1)} ${await _tr(mt, bullet.group(2)!)}');
        continue;
      }
      final titleOnly = _stepTitleOnly.firstMatch(line);
      if (titleOnly != null) {
        out.add('${titleOnly.group(1)} ${await _tr(mt, titleOnly.group(2)!)}');
        continue;
      }
      out.add(await _tr(mt, line));
    }
    return out.join('\n');
  }

  Future<void> dispose() async => _translator?.close();
}

class _Known {
  const _Known(this.deskripsiId, this.judulEn, this.deskripsiEn);
  final String deskripsiId;
  final String judulEn;
  final String deskripsiEn;
}