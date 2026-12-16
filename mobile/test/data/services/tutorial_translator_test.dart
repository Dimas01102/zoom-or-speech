import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/data/models/konten.dart';
import 'package:mobile/data/services/tutorial_translator.dart';

Konten _k(int id, String judul, String deskripsi) =>
    Konten(id: id, judul: judul, deskripsi: deskripsi, video: '');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const zoomDesc =
      'Tampilkan hasil pindaian sebagai teks berukuran besar dengan kontras tinggi, sehingga mudah dibaca tanpa perlu memicingkan mata.';

  test('tutorial bawaan diterjemahkan dari kamus tanpa ML Kit', () async {
    final t = TutorialTranslator();
    final r = await t.toEnglish(_k(1, 'Menggunakan Mode Zoom', zoomDesc));
    expect(r.judul, 'Using Zoom Mode');
    expect(r.deskripsi, 'Show the scan result as large, high-contrast text that is easy to read without squinting.');
    expect(r.id, 1);
  });

  test('hasil di-cache untuk konten yang sama', () async {
    final t = TutorialTranslator();
    final k = _k(1, 'Menggunakan Mode Zoom', zoomDesc);
    final a = await t.toEnglish(k);
    final b = await t.toEnglish(k);
    expect(identical(a, b), isTrue);
  });

  test('judul dikenal dengan spasi di tepi tetap cocok', () async {
    final r = await TutorialTranslator().toEnglish(_k(2, '  Menggunakan Mode Zoom  ', zoomDesc));
    expect(r.judul, 'Using Zoom Mode');
  });

  test('bila penerjemah tidak tersedia, teks asli dikembalikan', () async {
    // Deskripsi berbeda dari kamus -> perlu ML Kit, yang tidak ada di test.
    final k = _k(3, 'Judul Lain', 'Isi yang tidak ada di kamus');
    final r = await TutorialTranslator().toEnglish(k);
    expect(r.judul, 'Judul Lain');
    expect(r.deskripsi, 'Isi yang tidak ada di kamus');
  });

  test('dispose tanpa penerjemah tidak melempar', () async {
    await expectLater(TutorialTranslator().dispose(), completes);
  });
}
