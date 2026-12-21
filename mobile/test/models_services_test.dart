// Unit test tanpa UI: model data, parser konten tutorial, teks bilingual, deteksi bahasa,
// geometri gambar, model OCR, dan TtsController.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/localization/app_strings.dart';
import 'package:mobile/data/models/history_entry.dart';
import 'package:mobile/data/models/konten.dart';
import 'package:mobile/data/models/user_setting.dart';
import 'package:mobile/data/services/image_transform.dart';
import 'package:mobile/data/services/jpeg_meta.dart';
import 'package:mobile/data/services/language_detector.dart';
import 'package:mobile/data/services/ocr_models.dart';
import 'package:mobile/features/output/providers/tts_provider.dart';

import 'support/fakes.dart';

void main() {
  // ------------------------------------------------------------------ HistoryEntry
  group('HistoryEntry', () {
    test('HE01 fromJson membaca semua kolom', () {
      final e = HistoryEntry.fromJson({
        'id_history': 7,
        'id_user': 3,
        'waktu_scan': '2026-12-01T09:30:00.000000Z',
        'type': 'tts',
        'teks_hasil': 'halo',
        'gambar': 'QUJD',
      });

      expect(e.id, 7);
      expect(e.idUser, 3);
      expect(e.type, 'tts');
      expect(e.teksHasil, 'halo');
      expect(e.gambar, 'QUJD');
      expect(e.waktuScan.year, 2026);
    });

    test('HE02 id dan gambar boleh null', () {
      final e = HistoryEntry.fromJson({
        'id_user': 1,
        'waktu_scan': '2026-12-01 09:30:00',
        'type': 'zoom',
        'teks_hasil': 'x',
      });

      expect(e.id, isNull);
      expect(e.gambar, isNull);
    });

    test('HE03 tanggal tidak valid melempar FormatException', () {
      expect(
        () => HistoryEntry.fromJson({'id_user': 1, 'waktu_scan': 'kemarin', 'type': 'zoom', 'teks_hasil': 'x'}),
        throwsFormatException,
      );
    });
  });

  // ------------------------------------------------------------------ UserSetting
  group('UserSetting', () {
    test('US01 nilai default 0.5 dan bahasa id', () {
      expect(UserSetting.defaultValue.bahasa, 'id');
      expect(UserSetting.defaultValue.kecepatanSuara, 0.5);
    });

    test('US02 fromJson menerima angka maupun string', () {
      expect(UserSetting.fromJson({'bahasa': 'en', 'kecepatan_suara': 0.75}).kecepatanSuara, 0.75);
      expect(UserSetting.fromJson({'bahasa': 'en', 'kecepatan_suara': '0.25'}).kecepatanSuara, 0.25);
      expect(UserSetting.fromJson({'bahasa': 'en', 'kecepatan_suara': 1}).kecepatanSuara, 1.0);
    });

    test('US03 data kosong atau rusak jatuh ke nilai default', () {
      final s = UserSetting.fromJson({'kecepatan_suara': 'cepat'});

      expect(s.bahasa, 'id');
      expect(s.kecepatanSuara, 0.5);
    });

    test('US04 copyWith hanya mengubah field yang diberikan', () {
      final s = UserSetting.defaultValue.copyWith(bahasa: 'en');

      expect(s.bahasa, 'en');
      expect(s.kecepatanSuara, 0.5);
      expect(s.copyWith(kecepatanSuara: 1.0).bahasa, 'en');
    });
  });

  // ------------------------------------------------------------------ Konten
  group('Konten', () {
    Map<String, dynamic> json({String? judulEn, String? deskripsiEn}) => {
          'id_konten': 5,
          'judul': 'Cara memindai',
          'deskripsi': 'Arahkan kamera.',
          'video': 'https://youtu.be/abc',
          'judul_en': judulEn,
          'deskripsi_en': deskripsiEn,
          'diperbarui_oleh': 'admin',
          'updated_at': '2026-12-01T03:00:00.000000Z',
        };

    test('KT01 fromJson membaca kolom dan tanggal', () {
      final k = Konten.fromJson(json());

      expect(k.id, 5);
      expect(k.judul, 'Cara memindai');
      expect(k.video, 'https://youtu.be/abc');
      expect(k.diperbaruiOleh, 'admin');
      expect(k.updatedAt, isNotNull);
    });

    test('KT02 kolom null diganti string kosong', () {
      final k = Konten.fromJson({'id_konten': 1, 'judul': null, 'deskripsi': null, 'video': null});

      expect(k.judul, '');
      expect(k.deskripsi, '');
      expect(k.video, '');
      expect(k.updatedAt, isNull);
    });

    test('KT03 forLang("id") mengembalikan teks asli', () {
      final k = Konten.fromJson(json(judulEn: 'How to scan', deskripsiEn: 'Point the camera.'));

      expect(k.forLang('id').judul, 'Cara memindai');
    });

    test('KT04 forLang("en") memakai teks Inggris bila tersedia', () {
      final k = Konten.fromJson(json(judulEn: 'How to scan', deskripsiEn: 'Point the camera.')).forLang('en');

      expect(k.judul, 'How to scan');
      expect(k.deskripsi, 'Point the camera.');
    });

    test('KT05 forLang("en") jatuh ke teks Indonesia bila terjemahan kosong', () {
      final k = Konten.fromJson(json(judulEn: '  ', deskripsiEn: null)).forLang('en');

      expect(k.judul, 'Cara memindai');
      expect(k.deskripsi, 'Arahkan kamera.');
    });

    test('KT06 withText hanya mengganti judul dan deskripsi', () {
      final k = Konten.fromJson(json()).withText(judul: 'J', deskripsi: 'D');

      expect(k.judul, 'J');
      expect(k.deskripsi, 'D');
      expect(k.id, 5);
      expect(k.video, 'https://youtu.be/abc');
    });
  });

  group('KontenBody.parse', () {
    const raw = '''
tags: Dasar, Kamera ,
Pengantar singkat.
## Langkah-langkah
1. Buka aplikasi | Tekan ikon kamera
2) Arahkan kamera
## Tips
- Cahaya cukup
* Pegang stabil
''';

    test('KB01 memisahkan intro, tag, langkah, dan tips', () {
      final b = KontenBody.parse(raw);

      expect(b.intro, ['Pengantar singkat.']);
      expect(b.tags, ['Dasar', 'Kamera']);
      expect(b.steps.length, 2);
      expect(b.tips, ['Cahaya cukup', 'Pegang stabil']);
    });

    test('KB02 langkah berformat "judul | isi" dan "judul saja"', () {
      final b = KontenBody.parse(raw);

      expect(b.steps[0].title, 'Buka aplikasi');
      expect(b.steps[0].body, 'Tekan ikon kamera');
      expect(b.steps[1].title, 'Arahkan kamera');
      expect(b.steps[1].body, '');
    });

    test('KB03 judul bagian diambil dari heading sebelum langkah dan tips', () {
      final b = KontenBody.parse(raw);

      expect(b.stepsTitle, 'Langkah-langkah');
      expect(b.tipsTitle, 'Tips');
    });

    test('KB04 baris "tags:" tidak peka huruf besar-kecil', () {
      expect(KontenBody.parse('TAGS: A, B').tags, ['A', 'B']);
    });

    test('KB05 teks biasa menjadi intro', () {
      final b = KontenBody.parse('Baris satu\n\nBaris dua');

      expect(b.intro, ['Baris satu', 'Baris dua']);
      expect(b.steps, isEmpty);
      expect(b.tips, isEmpty);
    });

    test('KB06 menerima akhir baris Windows (CRLF)', () {
      final b = KontenBody.parse('Intro\r\n1. Satu | isi\r\n- tip');

      expect(b.intro, ['Intro']);
      expect(b.steps.single.title, 'Satu');
      expect(b.tips, ['tip']);
    });

    test('KB07 teks kosong menghasilkan semua daftar kosong', () {
      final b = KontenBody.parse('');

      expect(b.intro, isEmpty);
      expect(b.tags, isEmpty);
      expect(b.steps, isEmpty);
      expect(b.tips, isEmpty);
    });

    test('KB08 ringkasan memakai baris intro pertama, atau seluruh deskripsi bila tidak ada intro', () {
      expect(kontenUji(1, 'J', deskripsi: 'Intro A\n1. Langkah | isi').ringkasan, 'Intro A');
      expect(kontenUji(1, 'J', deskripsi: '1. Langkah | isi').ringkasan, '1. Langkah | isi');
    });

    test('KB09 titik dua tanda kurung juga dikenali sebagai penomoran', () {
      expect(KontenBody.parse('3) Ketiga | isi').steps.single.title, 'Ketiga');
    });
  });

  // ------------------------------------------------------------------ AppStrings
  group('AppStrings', () {
    const id = AppStrings('id');
    const en = AppStrings('en');

    test('AS01 label navigasi dua bahasa', () {
      expect([id.navHome, id.navHistory, id.navSettings], ['Beranda', 'Riwayat', 'Pengaturan']);
      expect([en.navHome, en.navHistory, en.navSettings], ['Home', 'History', 'Settings']);
    });

    test('AS02 bahasa selain "en" diperlakukan sebagai Indonesia', () {
      expect(const AppStrings('xx').navHome, 'Beranda');
    });

    test('AS03 pesan konfirmasi hapus memuat jumlah item', () {
      expect(id.deleteConfirmBody(3), 'Hapus 3 item terpilih? Tindakan ini tidak bisa dibatalkan.');
      expect(en.deleteConfirmBody(3), 'Delete 3 selected item(s)? This cannot be undone.');
    });

    test('AS04 tidak ada teks kosong dan terjemahan Inggris berbeda dari Indonesia (kecuali kata serapan)', () {
      final pasangan = <String, List<String>>{
        'tagline': [id.tagline, en.tagline],
        'loginWithGoogle': [id.loginWithGoogle, en.loginWithGoogle],
        'continueAsGuest': [id.continueAsGuest, en.continueAsGuest],
        'skip': [id.skip, en.skip],
        'next': [id.next, en.next],
        'start': [id.start, en.start],
        'homeHeadline': [id.homeHeadline, en.homeHeadline],
        'homeSubtitle': [id.homeSubtitle, en.homeSubtitle],
        'cameraDesc': [id.cameraDesc, en.cameraDesc],
        'suara': [id.suara, en.suara],
        'notLoggedIn': [id.notLoggedIn, en.notLoggedIn],
        'tutorialEmpty': [id.tutorialEmpty, en.tutorialEmpty],
        'historyEmpty': [id.historyEmpty, en.historyEmpty],
        'select': [id.select, en.select],
        'delete': [id.delete, en.delete],
        'cancel': [id.cancel, en.cancel],
        'language': [id.language, en.language],
        'speechSpeed': [id.speechSpeed, en.speechSpeed],
        'logout': [id.logout, en.logout],
        'logoutConfirmBody': [id.logoutConfirmBody, en.logoutConfirmBody],
      };

      pasangan.forEach((nama, v) {
        expect(v[0], isNotEmpty, reason: '$nama (id)');
        expect(v[1], isNotEmpty, reason: '$nama (en)');
        expect(v[0], isNot(v[1]), reason: '$nama sama di kedua bahasa');
      });
    });

    test('AS05 nama aplikasi sama di kedua bahasa', () {
      expect(id.appName, 'JELAS');
      expect(en.appName, 'JELAS');
    });
  });

  // ------------------------------------------------------------------ LanguageDetector
  group('LanguageDetector', () {
    test('LD01 kalimat Indonesia -> id-ID', () {
      expect(LanguageDetector.detect('Saya makan nasi goreng dengan teman yang baik'), 'id-ID');
    });

    test('LD02 kalimat Inggris -> en-US', () {
      expect(LanguageDetector.detect('The quick brown fox is in the garden with you'), 'en-US');
    });

    test('LD03 teks terlalu pendek -> null', () {
      expect(LanguageDetector.detect('halo'), isNull);
      expect(LanguageDetector.detect('ke di'), isNull);
    });

    test('LD04 teks tanpa huruf -> null', () {
      expect(LanguageDetector.detect('12345 67890 ###'), isNull);
    });

    test('LD05 teks campur yang seimbang -> null', () {
      expect(LanguageDetector.detect('the dan yang of'), isNull);
    });

    test('LD06 tidak peka huruf besar-kecil', () {
      expect(LanguageDetector.detect('SAYA MAKAN DENGAN TEMAN YANG BAIK'), 'id-ID');
    });

    test('LD07 kata fungsi sedikit tidak cukup meyakinkan -> null', () {
      expect(LanguageDetector.detect('buku meja kursi lemari yang'), isNull);
    });
  });

  // ------------------------------------------------------------------ ImageTransform
  group('ImageTransform', () {
    test('IM01 ukuran keluaran tanpa rotasi mengikuti skala', () {
      final r = ImageTransform.outputSize(100, 50, 0, 2);

      expect((r.w, r.h), (200, 100));
      expect(r.scale, 2);
    });

    test('IM02 rotasi 90 derajat menukar lebar dan tinggi', () {
      final r = ImageTransform.outputSize(100, 50, 90, 2);

      expect((r.w, r.h), (100, 200));
    });

    test('IM03 sisi terpanjang dibatasi maxSide dan skala ikut mengecil', () {
      final r = ImageTransform.outputSize(4000, 2000, 0, 1);

      expect(r.w, closeTo(3200, 1));
      expect(r.h, closeTo(1600, 1));
      expect(r.scale, closeTo(0.8, 0.001));
    });

    test('IM04 maxSide dapat diatur', () {
      final r = ImageTransform.outputSize(1000, 500, 0, 1, maxSide: 500);

      expect(r.w, 500);
      expect(r.scale, closeTo(0.5, 0.001));
    });

    test('IM05 toSource dan fromSource saling berkebalikan', () {
      const t = ImageTransform(rotationDeg: 30, scale: 2, cropCx: 100, cropCy: 50, outW: 400, outH: 300);
      const p = math.Point<double>(10, 20);

      final balik = t.fromSource(t.toSource(p));

      expect(balik.x, closeTo(p.x, 1e-9));
      expect(balik.y, closeTo(p.y, 1e-9));
    });

    test('IM06 titik pusat keluaran dipetakan ke pusat potongan', () {
      const t = ImageTransform(rotationDeg: 45, scale: 3, cropCx: 120, cropCy: 80, outW: 600, outH: 400);

      final p = t.toSource(const math.Point<double>(300, 200));

      expect(p.x, closeTo(120, 1e-9));
      expect(p.y, closeTo(80, 1e-9));
    });
  });

  // ------------------------------------------------------------------ JpegMeta
  group('JpegMeta', () {
    test('JM01 swapsAxes untuk orientasi 5-8 menukar lebar dan tinggi', () {
      const biasa = JpegMeta(rawWidth: 400, rawHeight: 300, orientation: 1);
      const putar = JpegMeta(rawWidth: 400, rawHeight: 300, orientation: 6);

      expect((biasa.width, biasa.height, biasa.swapsAxes), (400, 300, false));
      expect((putar.width, putar.height, putar.swapsAxes), (300, 400, true));
    });

    test('JM02 membaca dimensi dari header JPEG (tanpa decode piksel)', () async {
      final dir = await Directory.systemTemp.createTemp('jpegmeta');
      addTearDown(() => dir.delete(recursive: true));
      final f = File('${dir.path}/uji.jpg');
      // SOI + SOF0(tinggi 100, lebar 200, 3 komponen)
      await f.writeAsBytes([
        0xFF, 0xD8, 0xFF, 0xC0, 0x00, 0x11, 0x08, 0x00, 0x64, 0x00, 0xC8, 0x03,
        0x01, 0x22, 0x00, 0x02, 0x11, 0x01, 0x03, 0x11, 0x01,
      ]);

      final meta = await JpegMeta.read(f.path);

      expect(meta, isNotNull);
      expect((meta!.rawWidth, meta.rawHeight, meta.orientation), (200, 100, 1));
    });

    test('JM03 berkas yang bukan JPEG -> null', () async {
      final dir = await Directory.systemTemp.createTemp('jpegmeta');
      addTearDown(() => dir.delete(recursive: true));
      final f = File('${dir.path}/uji.png');
      await f.writeAsBytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);

      expect(await JpegMeta.read(f.path), isNull);
    });
  });

  // ------------------------------------------------------------------ Model OCR
  group('Model OCR', () {
    const kotak = [math.Point(0.0, 0.0), math.Point(100.0, 0.0), math.Point(100.0, 20.0), math.Point(0.0, 20.0)];

    test('OC01 OcrWord menghitung lebar, tinggi, dan titik tengah', () {
      const w = OcrWord(text: 'halo', corners: kotak);

      expect(w.width, closeTo(100, 1e-9));
      expect(w.height, closeTo(20, 1e-9));
      expect(w.center.x, closeTo(50, 1e-9));
      expect(w.center.y, closeTo(10, 1e-9));
    });

    test('OC02 copyWith mengganti teks dan mempertahankan kotak', () {
      const w = OcrWord(text: 'halo', corners: kotak, confidence: 0.9);

      final baru = w.copyWith(text: 'hai');

      expect(baru.text, 'hai');
      expect(baru.corners, kotak);
      expect(baru.confidence, 0.9);
    });

    test('OC03 ukuran baris = tinggi, atau lebar untuk tumpukan huruf vertikal', () {
      const biasa = OcrLine(text: 'abc', corners: kotak);
      const vertikal = OcrLine(text: 'a b c', corners: kotak, isVerticalStack: true);

      expect(biasa.size, closeTo(20, 1e-9));
      expect(vertikal.size, closeTo(100, 1e-9));
    });

    test('OC04 OcrLine.copyWith mempertahankan penanda tumpukan vertikal', () {
      const vertikal = OcrLine(text: 'a', corners: kotak, isVerticalStack: true);

      expect(vertikal.copyWith(text: 'b').isVerticalStack, isTrue);
    });
  });

  // ------------------------------------------------------------------ TtsController
  group('TtsController', () {
    test('TC01 play menyetel bahasa dari isi teks lalu membacakannya', () async {
      final tts = FakeTtsService();
      final c = TtsController(tts);

      await c.play('Saya makan nasi goreng dengan teman yang baik');

      expect(c.state.isSpeaking, isTrue);
      expect(tts.languages, ['id-ID']);
      expect(tts.spoken, ['Saya makan nasi goreng dengan teman yang baik']);
    });

    test('TC02 spasi berlebih dirapikan sebelum dibacakan', () async {
      final tts = FakeTtsService();
      final c = TtsController(tts);

      await c.play('a    b\t\tc');

      expect(tts.spoken.single, 'a b c');
    });

    test('TC03 bahasa tidak disetel ulang bila sama dengan bahasa aktif', () async {
      final tts = FakeTtsService();
      final c = TtsController(tts);

      await c.play('Saya makan nasi goreng dengan teman yang baik');
      await c.play('Kami akan pergi ke pasar untuk membeli sayur dan buah');

      expect(tts.languages, ['id-ID']);
      expect(tts.spoken.length, 2);
    });

    test('TC04 bahasa berganti mengikuti teks', () async {
      final tts = FakeTtsService();
      final c = TtsController(tts);

      await c.play('Saya makan nasi goreng dengan teman yang baik');
      await c.play('The quick brown fox is in the garden with you');

      expect(tts.languages, ['id-ID', 'en-US']);
    });

    test('TC05 teks ambigu memakai bahasa dasar dari pengaturan', () async {
      final tts = FakeTtsService();
      final c = TtsController(tts);
      await c.setLanguageFromBahasa('en');

      await c.play('xyz');

      expect(tts.languages, ['en-US']);
    });

    test('TC06 setLanguageFromBahasa memetakan en -> en-US dan lainnya -> id-ID', () async {
      final tts = FakeTtsService();
      final c = TtsController(tts);

      await c.setLanguageFromBahasa('en');
      await c.setLanguageFromBahasa('id');

      expect(tts.languages, ['en-US', 'id-ID']);
    });

    test('TC07 stop menghentikan mesin dan mengubah status', () async {
      final tts = FakeTtsService();
      final c = TtsController(tts);
      await c.play('Saya makan nasi goreng dengan teman yang baik');

      await c.stop();

      expect(c.state.isSpeaking, isFalse);
      expect(tts.stopCalls, greaterThanOrEqualTo(1));
    });

    test('TC08 status berhenti saat mesin melaporkan selesai', () async {
      final tts = FakeTtsService();
      final c = TtsController(tts);
      await c.play('Saya makan nasi goreng dengan teman yang baik');

      tts.onCompleteCb!();

      expect(c.state.isSpeaking, isFalse);
    });

    test('TC09 setSpeechRate meneruskan ke mesin dan menyimpan di state', () async {
      final tts = FakeTtsService();
      final c = TtsController(tts);

      await c.setSpeechRate(0.8);

      expect(c.state.speechRate, 0.8);
      expect(tts.rates.last, 0.8);
    });

    test('TC10 laju awal 0.5 diterapkan ke mesin saat dibuat', () {
      final tts = FakeTtsService();
      TtsController(tts);

      expect(tts.rates, [0.5]);
    });

    test('TC11 mengubah laju saat sedang bicara membacakan ulang dengan laju baru', () async {
      final tts = FakeTtsService();
      final c = TtsController(tts);
      await c.play('Saya makan nasi goreng dengan teman yang baik');

      await c.setSpeechRateAndApply(0.9);

      expect(c.state.speechRate, 0.9);
      expect(tts.spoken.length, 2); // dibacakan ulang dari awal
    });

    test('TC12 mengubah laju saat diam tidak memutar suara', () async {
      final tts = FakeTtsService();
      final c = TtsController(tts);

      await c.setSpeechRateAndApply(0.9);

      expect(tts.spoken, isEmpty);
    });

    test('TC13 kalimat campuran dibacakan per potongan dengan logat masing-masing', () async {
      final tts = FakeTtsService();
      final c = TtsController(tts);

      await c.play('Saya suka membaca buku The Great Gatsby yang sangat menarik.');

      expect(tts.languages, ['id-ID']);
      expect(tts.spoken, ['Saya suka membaca buku']);
      expect(c.state.isSpeaking, isTrue);

      tts.onCompleteCb!();
      await Future<void>.delayed(Duration.zero);
      expect(tts.languages, ['id-ID', 'en-US']);
      expect(tts.spoken, ['Saya suka membaca buku', 'The Great Gatsby']);
      expect(c.state.isSpeaking, isTrue);

      tts.onCompleteCb!();
      await Future<void>.delayed(Duration.zero);
      expect(tts.languages, ['id-ID', 'en-US', 'id-ID']);
      expect(tts.spoken.last, 'yang sangat menarik.');
      expect(c.state.isSpeaking, isTrue);

      tts.onCompleteCb!();
      expect(c.state.isSpeaking, isFalse);
    });

    test('TC14 stop di tengah antrean menghentikan potongan berikutnya', () async {
      final tts = FakeTtsService();
      final c = TtsController(tts);

      await c.play('Saya suka membaca buku The Great Gatsby.');
      await c.stop();
      tts.onCompleteCb!();
      await Future<void>.delayed(Duration.zero);

      expect(tts.spoken, ['Saya suka membaca buku']);
      expect(c.state.isSpeaking, isFalse);
    });
  });
}
