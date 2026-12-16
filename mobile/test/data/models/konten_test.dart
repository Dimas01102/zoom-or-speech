import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/models/konten.dart';

Konten _k({
  String judul = 'Judul',
  String deskripsi = 'Deskripsi',
  String? judulEn,
  String? deskripsiEn,
}) =>
    Konten(
      id: 1,
      judul: judul,
      deskripsi: deskripsi,
      video: 'v',
      judulEn: judulEn,
      deskripsiEn: deskripsiEn,
    );

void main() {
  group('Konten.fromJson', () {
    test('memetakan semua kolom', () {
      final k = Konten.fromJson({
        'id_konten': 5,
        'judul': 'J',
        'deskripsi': 'D',
        'video': 'https://v',
        'judul_en': 'JE',
        'deskripsi_en': 'DE',
        'diperbarui_oleh': 'admin',
        'updated_at': '2025-01-02T03:04:05Z',
      });
      expect(k.id, 5);
      expect(k.judul, 'J');
      expect(k.deskripsi, 'D');
      expect(k.video, 'https://v');
      expect(k.judulEn, 'JE');
      expect(k.deskripsiEn, 'DE');
      expect(k.diperbaruiOleh, 'admin');
      expect(k.updatedAt!.toUtc(), DateTime.utc(2025, 1, 2, 3, 4, 5));
    });

    test('null dan field hilang menjadi default', () {
      final k = Konten.fromJson({'id_konten': 1, 'judul': null});
      expect(k.judul, '');
      expect(k.deskripsi, '');
      expect(k.video, '');
      expect(k.judulEn, isNull);
      expect(k.updatedAt, isNull);
    });

    test('updated_at tidak valid menjadi null', () {
      expect(Konten.fromJson({'id_konten': 1, 'updated_at': 'xx'}).updatedAt, isNull);
    });
  });

  group('forLang', () {
    test('id mengembalikan objek yang sama', () {
      final k = _k(judulEn: 'EN');
      expect(identical(k.forLang('id'), k), isTrue);
    });

    test('en memakai teks Inggris bila tersedia', () {
      final k = _k(judulEn: 'Title', deskripsiEn: 'Desc').forLang('en');
      expect(k.judul, 'Title');
      expect(k.deskripsi, 'Desc');
    });

    test('en dengan teks Inggris kosong/spasi kembali ke teks Indonesia', () {
      final k = _k(judulEn: '  ', deskripsiEn: null).forLang('en');
      expect(k.judul, 'Judul');
      expect(k.deskripsi, 'Deskripsi');
    });

    test('en bisa sebagian: judul Inggris, deskripsi Indonesia', () {
      final k = _k(judulEn: 'Title').forLang('en');
      expect(k.judul, 'Title');
      expect(k.deskripsi, 'Deskripsi');
    });
  });

  test('withText mengganti teks dan mempertahankan field lain', () {
    final k = _k(judulEn: 'EN').withText(judul: 'baru', deskripsi: 'isi');
    expect(k.id, 1);
    expect(k.judul, 'baru');
    expect(k.deskripsi, 'isi');
    expect(k.video, 'v');
    expect(k.judulEn, 'EN');
  });

  group('ringkasan', () {
    test('paragraf pertama dari intro', () {
      expect(_k(deskripsi: 'tags: a\n\nPengantar\nKedua\n1. Satu | isi').ringkasan, 'Pengantar');
    });

    test('tanpa intro memakai deskripsi utuh', () {
      const d = '1. Satu | isi';
      expect(_k(deskripsi: d).ringkasan, d);
    });
  });

  group('KontenBody.parse', () {
    test('teks biasa menjadi intro', () {
      final b = KontenBody.parse('Satu\n\nDua');
      expect(b.intro, ['Satu', 'Dua']);
      expect(b.tags, isEmpty);
      expect(b.steps, isEmpty);
      expect(b.tips, isEmpty);
    });

    test('string kosong', () {
      final b = KontenBody.parse('');
      expect(b.intro, isEmpty);
      expect(b.stepsTitle, isNull);
    });

    test('tags dipisah koma, huruf besar/kecil tidak berpengaruh, kosong dibuang', () {
      final b = KontenBody.parse('TAGS: Dasar, , Kamera ,');
      expect(b.tags, ['Dasar', 'Kamera']);
    });

    test('dokumen lengkap', () {
      const raw = '''
tags: A, B

Pengantar.

# Langkah-langkah
1. Buka | Buka aplikasi
2) Arahkan | Arahkan kamera

# Tips
- Cahaya cukup
* Tahan stabil
• Jarak dekat
''';
      final b = KontenBody.parse(raw);
      expect(b.tags, ['A', 'B']);
      expect(b.intro, ['Pengantar.']);
      expect(b.stepsTitle, 'Langkah-langkah');
      expect(b.steps.map((s) => s.title), ['Buka', 'Arahkan']);
      expect(b.steps.map((s) => s.body), ['Buka aplikasi', 'Arahkan kamera']);
      expect(b.tipsTitle, 'Tips');
      expect(b.tips, ['Cahaya cukup', 'Tahan stabil', 'Jarak dekat']);
    });

    test('langkah hanya judul memiliki body kosong', () {
      final b = KontenBody.parse('1. Hanya judul');
      expect(b.steps.single.title, 'Hanya judul');
      expect(b.steps.single.body, '');
    });

    test('baris CRLF ditangani', () {
      final b = KontenBody.parse('Satu\r\n- tip\r\n');
      expect(b.intro, ['Satu']);
      expect(b.tips, ['tip']);
    });

    test('bullet tanpa spasi setelah tanda bukan tips', () {
      final b = KontenBody.parse('-bukan tip');
      expect(b.tips, isEmpty);
      expect(b.intro, ['-bukan tip']);
    });

    test('heading tanpa isi sesudahnya diabaikan', () {
      final b = KontenBody.parse('# Sendiri');
      expect(b.stepsTitle, isNull);
      expect(b.tipsTitle, isNull);
      expect(b.intro, isEmpty);
    });
  });
}
